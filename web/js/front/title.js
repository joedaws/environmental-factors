// The title page: the name of the game over a walk through some of its places.
import { el } from '../dom.js';
import { meter } from '../meter.js';
import { film, fullEnv } from './stage.js';
import { TITLE_PLACES } from './places.js';

const SECONDS_PER_PLACE = 7;

const scaleOf = ({ env, shows }, previous) => meter(shows, { value: fullEnv(env)[shows],
    previous: previous?.shows === shows ? fullEnv(previous.env)[shows] : 0 });

/** player: the name of whoever plays in this browser, null for a newcomer. */
const buttons = (player, { onPlay, onWatchIntro }) => (player === null
    ? el('button', { type: 'button', class: 'button button-main button-start', onclick: onWatchIntro }, 'Begin')
    : [el('button', { type: 'button', class: 'button button-main button-start', onclick: onPlay }, `Continue as ${player}`),
        el('button', { type: 'button', class: 'button', onclick: onWatchIntro }, 'Watch the opening')]);

export const titleScreen = (view, player, actions) => el('div', { class: 'front' },
    el('div', { class: 'eyes' }, view.canvas), el('div', { class: 'curtain' }),
    el('div', { class: 'front-title' },
        el('h1', {}, el('span', {}, 'Environmental'), ' ', el('span', {}, 'Factors')),
        el('div', { class: 'front-scale', 'aria-hidden': 'true' }, el('p', {}, 'Some like it'), el('div', { class: 'front-meter' })),
        el('p', { class: 'front-line' }, 'A dungeon crawl for a place that feels like home'),
        el('div', { class: 'front-buttons' }, buttons(player, actions))));

/** Walks through the places behind the title. Returns how to stop. */
export const runTitle = (view) => {
    let index = 0;
    const show = () => {
        const place = TITLE_PLACES[index % TITLE_PLACES.length];
        film(view, place.env, { seconds: SECONDS_PER_PLACE });
        document.querySelector('.front-meter')?.replaceChildren(scaleOf(place, TITLE_PLACES[index - 1] ?? null));
        document.querySelector('.curtain')?.replaceWith(el('div', { class: 'curtain' }));
        index = (index + 1) % TITLE_PLACES.length;
    };
    show();
    const timer = setInterval(show, SECONDS_PER_PLACE * 1000);
    return () => clearInterval(timer);
};
