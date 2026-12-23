// The opening scene: a handful of beats that play by themselves. A tap goes on
// to the next, and it can be skipped at any time.
import { drawCard } from '../card.js';
import { el } from '../dom.js';
import { film } from './stage.js';
import { BEATS } from './places.js';

const beatScreen = (view, { caption, isSamePlace = false }, { onNext, onSkip }) => el('div', { class: 'front is-film', onclick: onNext },
    el('div', { class: 'eyes' }, view.canvas), !isSamePlace && el('div', { class: 'curtain' }),
    el('div', { class: 'beat-cards', 'aria-hidden': 'true', inert: true }),
    el('p', { class: 'caption', role: 'status' }, caption),
    el('button', { type: 'button', class: 'button button-quiet film-skip', onclick: (event) => {
        event.stopPropagation();
        onSkip();
    } }, 'Skip'));

const makeChange = (view, { env, card }) => {
    film(view, env);
    if (card) document.querySelector('.beat-cards')?.append(drawCard(card));
};

/** Plays every beat, then calls onEnd once. Returns how to stop early. */
export const runIntro = (view, { show, onEnd }) => {
    let timers = [];
    const stop = () => {
        timers.forEach(clearTimeout);
        timers = [];
    };
    const end = () => {
        stop();
        onEnd();
    };
    const play = (index) => {
        stop();
        const beat = BEATS[index];
        if (!beat) {
            end();
            return;
        }
        const next = () => play(index + 1);
        show(beatScreen(view, beat, { onNext: next, onSkip: end }));
        film(view, beat.env, { seconds: beat.isSamePlace ? null : beat.seconds, look: beat.look });
        timers = [...(beat.changes ?? []).map((change) => setTimeout(() => makeChange(view, change), change.at * 1000)),
            setTimeout(next, beat.seconds * 1000)];
    };
    play(0);
    return stop;
};
