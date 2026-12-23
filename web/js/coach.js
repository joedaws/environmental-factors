// The notes of the practice rooms: what they say, and what they point at.
import { el } from './dom.js';
import { card as findCard, dimension } from './content.js';
import { HEADINGS } from './dungeon/headings.js';

// Where to find what a step in lesson.config calls by name. "way" and "card"
// depend on what the player has done so far.
export const LOOKS = {
    forward: '.pad-forward', map: '.mini', needs: '.need-strip', contest: '.meet .button-rival',
    mine: '.side.is-mine', rival: '.side.is-rival', my_meters: '.my-meters', table: '.table-panel',
    latest: '.latest', round: '.turn', hand: '.cards', way: null, card: null, none: null,
};

const TURN_RIGHT = '.pad-turn-right';
// The corridor through the practice rooms runs this way.
const WAY_ON = HEADINGS.indexOf('east');
const MARGIN = 12;

const wayToPress = ({ kind, direction }) => (kind === 'swap' ? 'swap' : direction ?? null);

/** The selector for whatever the player should look at or press next. */
export const placeOf = ({ look, await: wanted }, { facing, selected }) => {
    if (look === 'way') return facing === WAY_ON ? LOOKS.forward : TURN_RIGHT;
    if (look !== 'card') return LOOKS[look] ?? null;
    const way = selected === wanted.card ? wayToPress(wanted) : null;
    return way ? `.hand-actions [data-way="${way}"]` : `.card[data-card="${wanted.card}"]`;
};

const buttonFor = ({ kind, card, direction }) => {
    if (kind === 'swap') return 'Swap it for another';
    const { dimension: id, move } = findCard(card);
    if (direction === 'none') return 'Play this card';
    const { positive, negative } = dimension(id);
    return `${direction === 'up' ? positive : negative} +${move.amount}`;
};

/** One short line saying what to press, for steps that wait for a card. */
export const promptFor = (wanted, selected) => {
    if (!wanted.card) return null;
    if (selected !== wanted.card) return `Tap ${findCard(wanted.card).name}.`;
    return wanted.kind === 'select' ? null : `Now press “${buttonFor(wanted)}”.`;
};

const noteText = ({ text, hint, await: wanted }, selected) => {
    const prompt = promptFor(wanted, selected);
    return [el('p', {}, text), hint && el('p', { class: 'coach-hint' }, hint), prompt && el('p', { class: 'coach-prompt' }, prompt)];
};

export const coachNote = (coach, selected, { onNext, onHint, onLeave }) => el('section', { class: 'coach', 'aria-label': 'Practice note' },
    el('p', { class: 'kicker' }, `Practice room ${coach.room} of ${coach.rooms}`),
    el('button', { type: 'button', class: 'button button-quiet coach-leave', onclick: onLeave }, 'Leave practice'),
    el('div', { class: 'coach-text' }, el('h2', {}, coach.title), noteText(coach, selected)),
    coach.await.kind === 'next' && el('button', { type: 'button', class: 'button button-main', onclick: onNext }, 'Next'),
    coach.await.kind === 'free' && el('button', { type: 'button', class: 'button', onclick: onHint }, 'Give me a hint'));

/** Takes the place of the usual result at the end of a practice match. */
export const lessonOutcome = (coach, { onNext }) => el('div', { class: 'veil' },
    el('div', { class: 'dialog', role: 'dialog', 'aria-modal': 'true', 'aria-labelledby': 'outcome-title' },
        el('h2', { id: 'outcome-title' }, coach.title), el('p', {}, coach.text),
        el('div', { class: 'dialog-actions' }, el('button', { type: 'button', class: 'button button-main', onclick: onNext },
            coach.room === coach.rooms ? 'To the real dungeon' : 'Walk on'))));

/** Shown once to every character, and never again after either answer. */
export const lessonOffer = ({ onStartLesson, onDeclineLesson }) => el('div', { class: 'veil' },
    el('div', { class: 'dialog', role: 'dialog', 'aria-modal': 'true', 'aria-labelledby': 'offer-title' },
        el('h2', { id: 'offer-title' }, 'Shall we practice first?'),
        el('p', {}, 'Four small rooms show you how to plan a match: what to look at, which card to play when, and when to swap instead. It takes a few minutes, and nothing in there counts.'),
        el('p', { class: 'hint' }, 'You can also do this later, from your page in the notebook.'),
        el('div', { class: 'dialog-actions' },
            el('button', { type: 'button', class: 'button button-main', onclick: onStartLesson }, 'Show me how to play'),
            el('button', { type: 'button', class: 'button button-quiet', onclick: onDeclineLesson }, 'Not now'))));

// The part of a match between the note at the top and the hand at the bottom.
const openBand = () => ({
    top: (document.querySelector('.coach')?.getBoundingClientRect().bottom ?? 0) + MARGIN,
    bottom: (document.querySelector('.hand')?.getBoundingClientRect().top ?? window.innerHeight) - MARGIN,
});

const bringIntoView = (node) => {
    const scroller = node.closest('.cards');
    if (scroller) {
        const [box, frame] = [node.getBoundingClientRect(), scroller.getBoundingClientRect()];
        scroller.scrollLeft += box.left + box.width / 2 - (frame.left + frame.width / 2);
    }
    if (node.closest('.stage')) return;
    // A card is chosen by looking at the needs, so those come into view.
    scrollTo(node.closest('.hand') ? document.querySelector('.my-meters') : node);
};

const scrollTo = (node) => {
    const { top, bottom } = openBand();
    const box = node.getBoundingClientRect();
    const isInside = box.top >= top && box.bottom <= bottom;
    if (!isInside) window.scrollBy(0, box.top - top);
};

/** Rings what the note is about, and scrolls to it when the note is new. */
export const pointOut = (coach, context, isNew) => {
    const place = placeOf(coach, context);
    const node = place && document.querySelector(place);
    if (isNew) document.getElementById('spoken').textContent = `${coach.title}. ${coach.text}`;
    if (!node) return;
    node.classList.add('is-pointed');
    if (isNew) bringIntoView(node);
};
