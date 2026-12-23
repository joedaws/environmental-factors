// Keeps the latest state from the server and draws the screen that fits it.
import { loadContent } from './content.js';
import { connect } from './connection.js';
import { createExplorer } from './explore.js';
import { createView } from './dungeon/view.js';
import { mount } from './mount.js';
import { notify } from './notices.js';
import { createScreen } from './screens/create.js';
import { worldScreen } from './screens/world.js';
import { matchScreen } from './screens/match.js';

const CLOCK_INTERVAL_MS = 1000;
// The world hears about a finished match just before the players do. Waiting
// this long before leaving the match screen lets the result arrive.
const MATCH_GRACE_MS = 1500;
const STRIDE_KEYS = {
    ArrowUp: 'forward', ArrowDown: 'back', ArrowLeft: 'turn-left', ArrowRight: 'turn-right',
    w: 'forward', s: 'back', a: 'left', d: 'right', q: 'turn-left', e: 'turn-right',
};

const state = {
    world: null, match: null, previousEnv: null, turnEndsAt: 0,
    page: null, selectedCard: null, openSections: new Set(), graceTimer: null,
};
const view = createView();
const explorer = createExplorer(view);
let connection = null;

const clearSelection = () => { state.selectedCard = null; };

const worldActions = {
    onStride: (stride) => {
        const heading = explorer.stride(stride, state.world);
        if (heading) connection.send('move', { heading });
        else draw();
    },
    onOpenPage: (page) => {
        state.page = page;
        draw({ isFresh: true });
    },
    onMeet: ({ id, kind }, mode) => connection.send(kind === 'player' ? 'invite' : 'approach', { id, mode }),
    onAnswerEncounter: (answer) => connection.send('answer_encounter', { answer }),
    onAnswerInvite: (id, answer) => connection.send('answer_invite', { id, answer }),
};

const matchActions = {
    isSelected: (index) => state.selectedCard?.index === index,
    onSelectCard: (id, index) => {
        const isSame = state.selectedCard?.index === index;
        Object.assign(state, { selectedCard: isSame ? null : { id, index }, previousEnv: null });
        draw();
    },
    onPlay: (card, direction) => {
        clearSelection();
        connection.send('play', { card, direction });
    },
    onSwap: (card) => {
        clearSelection();
        connection.send('swap', { card });
    },
    onConcede: () => {
        if (window.confirm('Concede this match? The other side wins.')) connection.send('concede');
    },
    onLeave: () => {
        Object.assign(state, { match: null, previousEnv: null });
        clearSelection();
        draw();
    },
};

// Redrawing between a press and its release would swallow the tap, so updates
// that arrive in between wait until the pointer is up.
const pointer = { isDown: false, isDrawPending: false };

const releasePointer = () => setTimeout(() => {
    pointer.isDown = false;
    if (pointer.isDrawPending) draw();
});

const drawMatch = () => {
    mount(matchScreen(state.match, { selected: state.selectedCard?.id ?? null, previousEnv: state.previousEnv,
        openSections: state.openSections, view }, matchActions), 'match', state.openSections);
    drawClock();
};

const drawWorld = (isFresh) => mount(worldScreen(state.world, { facing: explorer.facing(), page: state.page,
    openSections: state.openSections, view }, worldActions), 'world', state.openSections, isFresh);

const draw = ({ isFresh = false } = {}) => {
    pointer.isDrawPending = pointer.isDown;
    if (pointer.isDown || !state.world) return;
    explorer.look(state.world, state.match);
    if (state.match) drawMatch();
    else drawWorld(isFresh);
};

const drawClock = () => {
    const clock = document.querySelector('[data-clock]');
    if (clock) clock.textContent = `${Math.max(0, Math.ceil((state.turnEndsAt - Date.now()) / 1000))}s`;
};

const leaveLostMatch = () => {
    if (state.match && !state.match.outcome && !state.world.me.is_in_match) matchActions.onLeave();
};

const receiveWorld = (world) => {
    const isFirst = state.world === null;
    state.world = world;
    clearTimeout(state.graceTimer);
    if (state.match && !world.me.is_in_match) state.graceTimer = setTimeout(leaveLostMatch, MATCH_GRACE_MS);
    if (!state.match || isFirst) draw();
};

const receiveMatch = (match) => {
    const isSameMatch = state.match?.id === match.id;
    const isTurnOver = !match.turn.is_mine;
    if (!isSameMatch && state.world) explorer.faceRival(state.world, match);
    Object.assign(state, { previousEnv: isSameMatch ? state.match.env : null, match, turnEndsAt: Date.now() + match.turn.remaining_ms });
    if (!isSameMatch || isTurnOver || match.hand[state.selectedCard?.index] !== state.selectedCard?.id) clearSelection();
    draw();
};

const receiveError = ({ message }) => {
    notify(message, 'is-error');
    draw();
};

const showCreate = () => mount(createScreen({ onCreate: (choices) => connection.send('create', choices) }), 'create', state.openSections);

const handlers = { world: receiveWorld, match: receiveMatch, error: receiveError, need_character: showCreate };

const onStatus = (status) => {
    document.body.classList.toggle('is-disconnected', status === 'lost');
};

const walkWithKeys = (event) => {
    const stride = STRIDE_KEYS[event.key];
    const isTyping = event.target.closest?.('input, select, textarea') || event.ctrlKey || event.metaKey || event.altKey;
    if (!stride || isTyping || state.match || !state.world || state.world.encounter) return;
    event.preventDefault();
    worldActions.onStride(stride);
};

const start = async () => {
    try {
        // Name tags are drawn on a canvas, which does not wait for fonts.
        await Promise.all([loadContent(), document.fonts.load("44px 'Patrick Hand'")]);
    } catch (error) {
        console.error('Could not load game content:', error);
        document.querySelector('.loading').textContent = 'The game server is not answering. Reload the page to try again.';
        return;
    }
    document.addEventListener('keydown', walkWithKeys);
    document.addEventListener('pointerdown', () => { pointer.isDown = true; });
    document.addEventListener('pointerup', releasePointer);
    document.addEventListener('pointercancel', releasePointer);
    setInterval(drawClock, CLOCK_INTERVAL_MS);
    connection = connect({ onMessage: (message) => handlers[message.type]?.(message), onStatus });
};

start();
