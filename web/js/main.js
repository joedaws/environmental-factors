// Takes messages from the server and draws the screen that fits.
import { pointOut } from './coach.js';
import { loadContent } from './content.js';
import { connect } from './connection.js';
import { createExplorer } from './explore.js';
import { createView } from './dungeon/view.js';
import { createFront } from './front/front.js';
import { createPressGuard, listenForWalking } from './input.js';
import { mount } from './mount.js';
import { notify } from './notices.js';
import { createScreen } from './screens/create.js';
import { worldScreen } from './screens/world.js';
import { matchScreen } from './screens/match.js';
import { clearSelection, endLesson, isAwaitedPick, leaveMatch, newSession, takeLesson, takeMatch, toggleCard } from './session.js';

const CLOCK_INTERVAL_MS = 1000;
// The world hears about a finished match just before the players do. Waiting
// this long before leaving the match screen lets the result arrive.
const MATCH_GRACE_MS = 1500;

const session = newSession();
const view = createView();
const explorer = createExplorer(view);
let connection = null;
let graceTimer = null;
let notedStep = null;

const lessonActions = {
    onStartLesson: () => connection.send('start_lesson'),
    onDeclineLesson: () => connection.send('decline_lesson'),
    onNext: () => connection.send('lesson_next'),
    onHint: () => connection.send('lesson_hint'),
    onLeave: () => connection.send('lesson_leave'),
};

const worldActions = {
    ...lessonActions,
    onStride: (stride) => {
        const heading = explorer.stride(stride, session.world);
        if (heading) connection.send('move', { heading });
        else draw();
    },
    onOpenPage: (page) => {
        session.page = page;
        draw({ isFresh: true });
    },
    onMeet: ({ id, kind }, mode) => connection.send(kind === 'player' ? 'invite' : 'approach', { id, mode }),
    onAnswerEncounter: (answer) => connection.send('answer_encounter', { answer }),
    onAnswerInvite: (id, answer) => connection.send('answer_invite', { id, answer }),
};

const useCard = (type, fields) => {
    clearSelection(session);
    connection.send(type, fields);
};

const matchActions = {
    ...lessonActions,
    isSelected: (index) => session.selectedCard?.index === index,
    onSelectCard: (id, index) => {
        toggleCard(session, id, index);
        draw();
        if (isAwaitedPick(session)) lessonActions.onNext();
    },
    onPlay: (card, direction) => useCard('play', { card, direction }),
    onSwap: (card) => useCard('swap', { card }),
    onConcede: () => {
        if (window.confirm('Concede this match? The other side wins.')) connection.send('concede');
    },
    onLeaveMatch: () => {
        leaveMatch(session);
        draw();
    },
};

const showScreen = (node, name, isFresh = false) => mount(node, name, session.openSections, isFresh);

const drawMatch = () => {
    const { match, previousEnv, openSections, coach, selectedCard } = session;
    showScreen(matchScreen(match, { selected: selectedCard?.id ?? null, previousEnv, openSections, view, coach }, matchActions), 'match');
    drawClock();
};

const drawWorld = (isFresh) => {
    const { world, page, openSections, coach } = session;
    showScreen(worldScreen(world, { facing: explorer.facing(), page, openSections, view, coach }, worldActions), 'world', isFresh);
};

const followCoach = () => {
    const step = JSON.stringify([session.coach.step, session.coach.await.kind]);
    pointOut(session.coach, { facing: explorer.facing(), selected: session.selectedCard?.id ?? null }, step !== notedStep);
    notedStep = step;
};

const draw = ({ isFresh = false } = {}) => {
    if (presses.mustWait() || front.isOpen() || !session.world) return;
    explorer.look(session.world, session.match);
    if (session.match) drawMatch();
    else drawWorld(isFresh);
    if (session.coach) followCoach();
    else notedStep = null;
};

const showCreate = () => showScreen(createScreen({ onCreate: (choices) => connection.send('create', choices) }), 'create');

const presses = createPressGuard(draw);
const front = createFront(view, { show: showScreen, onDone: () => (session.world ? draw({ isFresh: true }) : showCreate()) });

const drawClock = () => {
    const clock = document.querySelector('[data-clock]');
    if (clock) clock.textContent = `${Math.max(0, Math.ceil((session.turnEndsAt - Date.now()) / 1000))}s`;
};

const leaveLostMatch = () => {
    const { match, world, coach } = session;
    if (!coach && match && !match.outcome && !world.me.is_in_match) matchActions.onLeaveMatch();
};

const isCreating = () => document.body.dataset.screen === 'create';

const receiveWorld = (world) => {
    if (session.coach) {
        session.outside = world;
        return;
    }
    const isFirst = session.world === null;
    session.world = world;
    clearTimeout(graceTimer);
    if (session.match && !world.me.is_in_match) graceTimer = setTimeout(leaveLostMatch, MATCH_GRACE_MS);
    // Somebody who left in the middle of a match goes straight back to it.
    if (isFirst && !world.me.is_in_match && !isCreating()) front.open(world.me.name);
    if (!session.match || isFirst) draw();
};

const receiveMatch = (match) => {
    const isNew = takeMatch(session, match, Date.now());
    if (isNew && session.world) explorer.faceRival(session.world, match);
    draw();
};

const receiveLesson = (lesson) => {
    front.close();
    if (takeLesson(session, lesson)) explorer.lookAfresh();
    if (lesson.match) {
        receiveMatch(lesson.match);
        return;
    }
    leaveMatch(session);
    draw();
};

const receiveLessonOver = () => {
    if (!endLesson(session)) return;
    explorer.lookAfresh();
    draw({ isFresh: true });
};

const receiveError = ({ message }) => {
    notify(message, 'is-error');
    draw();
};

// The connection asks again whenever it comes back. Whoever is already making
// a character, or on their way to it, keeps going.
const receiveNeedCharacter = () => {
    if (!isCreating() && !front.isOpen()) front.open(null);
};

const handlers = {
    world: receiveWorld, match: receiveMatch, lesson: receiveLesson, lesson_over: receiveLessonOver,
    error: receiveError, need_character: receiveNeedCharacter,
};

const onStatus = (status) => {
    document.body.classList.toggle('is-disconnected', status === 'lost');
};

const canWalk = () => session.world !== null && !session.match && !front.isOpen() && !document.querySelector('[role="dialog"]');

const start = async () => {
    try {
        // Name tags are drawn on a canvas, which does not wait for fonts.
        await Promise.all([loadContent(), document.fonts.load("44px 'Patrick Hand'")]);
    } catch (error) {
        console.error('Could not load game content:', error);
        document.querySelector('.loading').textContent = 'The game server is not answering. Reload the page to try again.';
        return;
    }
    listenForWalking(canWalk, worldActions.onStride);
    setInterval(drawClock, CLOCK_INTERVAL_MS);
    connection = connect({ onMessage: (message) => handlers[message.type]?.(message), onStatus });
};

start();
