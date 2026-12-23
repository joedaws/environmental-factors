// The notebook beside the view, with a page each for this place, the map and
// yourself. On a phone it opens over the view.
import { el } from '../dom.js';
import { archetypeName, dimensions } from '../content.js';
import { fullMap } from '../dungeon/map.js';
import { meter, needMeters } from '../meter.js';
import { away } from '../words.js';

const JOURNAL_LENGTH = 10;
const NEWS_LENGTH = 6;

export const PAGES = [['place', 'This place'], ['map', 'Map'], ['me', 'You']];

const harmonySection = ({ harmony, me }, env) => el('section', { class: 'panel' }, el('h3', {}, 'Harmony'),
    harmony.people.length < 2
        ? el('p', { class: 'hint' }, 'You are the only one nearby. When others are close, this shows the condition that would let everybody flourish.')
        : [el('p', { class: 'hint' }, `If this region were like this, everybody nearby would flourish. It is ${away(harmony.distance)}.`),
            el('ul', { class: 'flourish' }, harmony.people.map(({ id, name, distance_now: now, distance_in_harmony: then }) =>
                el('li', {}, el('strong', {}, id === me.id ? 'You' : name), ` ${now} away now, ${then} in harmony`))),
            needMeters(harmony.point, env, 'is-harmony', 'In harmony')]);

const everythingSection = (env, needs, openSections) => el('details', { class: 'panel', 'data-section': 'everything', open: openSections.has('everything') },
    el('summary', {}, `All ${dimensions().length} dimensions`),
    dimensions().map(({ id }) => {
        const need = needs.find(({ dimension }) => dimension === id);
        return meter(id, { value: env[id], targets: need ? [{ className: 'is-mine', value: need.value, who: 'You want' }] : [] });
    }));

const placePage = (world, here, openSections) => [
    el('section', { class: 'panel' }, el('h2', {}, here.name),
        el('p', { class: 'hint' }, here.distance === 0 ? 'Everything is just as you need it.' : `${away(here.distance)} from what you need.`),
        needMeters(world.me.needs, here.env, 'is-mine', 'You want')),
    harmonySection(world, here.env),
    everythingSection(here.env, world.me.needs, openSections),
];

const mapPage = (world, facing) => [
    el('section', { class: 'panel' }, el('h2', {}, 'Map'), fullMap(world, facing),
        el('p', { class: 'hint' }, 'The number on a region is how far it is from your home point. Lower is better, and a heart is home.')),
    el('section', { class: 'panel' }, el('h3', {}, 'Closest to home'),
        el('ol', { class: 'region-list' }, [...world.regions].sort((a, b) => a.distance - b.distance)
            .map((region) => el('li', {}, el('span', {}, region.name), el('b', {}, away(region.distance)))))),
];

const notes = (title, entries, length) => entries.length > 0 && el('section', { class: 'panel' }, el('h3', {}, title),
    el('ol', { class: 'journal' }, entries.slice(0, length).map((note) => el('li', {}, note))));

const CHECKLIST = [
    'Which gaps are biggest, and which needs do you share with the other side?',
    'Does a card do two jobs, or wake an effect that is waiting on the table? Play it first.',
    'Nothing in your hand helps? Swap. Your effects go off all the same.',
    'In the last round, take whatever moves the difference between you most.',
];

const practicePanel = (onStartLesson) => el('section', { class: 'panel' }, el('h3', {}, 'Planning a turn'),
    el('ol', { class: 'checklist' }, CHECKLIST.map((question) => el('li', {}, question))),
    el('button', { type: 'button', class: 'button', onclick: onStartLesson }, 'Go to the practice rooms'));

const mePage = ({ me, news }, isPractising, onStartLesson) => [
    el('section', { class: 'panel' }, el('h2', {}, me.name), el('p', { class: 'me-archetype' }, archetypeName(me.archetype)),
        el('p', {}, me.origin), el('p', {}, me.motivation),
        el('dl', { class: 'record' }, [['Homes', me.record.homes], ['Contests', me.record.wins], ['Harmonies', me.record.harmonies], ['Losses', me.record.losses]]
            .map(([label, count]) => el('div', {}, el('dt', {}, label), el('dd', {}, count)))),
        el('p', { class: 'hint' }, `Tastes change: yours will shift in ${me.steps_to_drift} ${me.steps_to_drift === 1 ? 'step' : 'steps'}.`)),
    !isPractising && practicePanel(onStartLesson),
    notes('Journal', me.journal, JOURNAL_LENGTH),
    notes('News of the world', news, NEWS_LENGTH),
];

/** page is null when a phone has it closed; wide screens then show the first. */
export const drawer = (world, here, { page, facing, openSections, isPractising }, { onOpenPage, onStartLesson }) => {
    const shown = page ?? PAGES[0][0];
    const pages = { place: () => placePage(world, here, openSections), map: () => mapPage(world, facing), me: () => mePage(world, isPractising, onStartLesson) };
    return el('aside', { class: `drawer${page ? ' is-open' : ''}`, 'aria-label': 'Notebook' },
        el('nav', { class: 'tabs' },
            PAGES.map(([id, label]) => el('button', { type: 'button', class: 'tab', 'aria-pressed': String(id === shown), onclick: () => onOpenPage(id) }, label)),
            el('button', { type: 'button', class: 'button button-quiet drawer-close', onclick: () => onOpenPage(null) }, 'Close')),
        el('div', { class: 'page' }, pages[shown]()));
};
