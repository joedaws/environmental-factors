// What lies over the first-person view: where you are, what you need, the
// mini-map, the walking buttons, and whoever is close enough to talk to.
import { el } from '../dom.js';
import { HEADINGS } from '../dungeon/headings.js';
import { miniMap } from '../dungeon/map.js';
import { needChips, needMeters } from '../meter.js';
import { away, describePerson } from '../words.js';

const PAD = [
    ['turn-left', 'Turn left', '↶'], ['forward', 'Walk forward', '↑'], ['turn-right', 'Turn right', '↷'],
    ['left', 'Step left', '←'], ['back', 'Step back', '↓'], ['right', 'Step right', '→'],
];

export const plaque = (here) => el('header', { class: 'plaque' }, el('h1', {}, here.name),
    el('p', {}, here.distance === 0 ? 'This is home.' : `${away(here.distance)} from home`));

export const needStrip = (needs, env, onOpen) => el('button', { type: 'button', class: 'need-strip', onclick: onOpen, 'aria-label': 'What you need, and how it is here' },
    needChips(needs, env));

export const compassMap = (world, facing, onOpen) => el('button', { type: 'button', class: 'mini', onclick: onOpen,
    'aria-label': `Open the map. You are facing ${HEADINGS[facing]}.` },
miniMap(world, facing), el('span', { class: 'mini-heading' }, `Facing ${HEADINGS[facing]}`));

export const walkPad = (onStride, isStuck) => el('div', { class: 'pad', role: 'group', 'aria-label': 'Walk' },
    PAD.map(([stride, label, arrow]) => el('button', { type: 'button', class: `button pad-${stride}${stride === 'forward' ? ' button-main' : ''}`, disabled: isStuck,
        'aria-label': label, onclick: () => onStride(stride) }, arrow)));

const meetActions = (person, isBlocked, onMeet) => el('div', { class: 'person-actions' },
    el('button', { type: 'button', class: 'button', disabled: isBlocked, onclick: () => onMeet(person, 'cooperate') }, 'Work together'),
    el('button', { type: 'button', class: 'button button-rival', disabled: isBlocked, onclick: () => onMeet(person, 'contest') }, 'Contest'));

const meetCard = (person, isRegionBusy, onMeet) => el('li', { class: 'meet' },
    el('div', { class: 'person-who' }, el('strong', {}, person.name), el('span', {}, describePerson(person)),
        person.greeting && el('q', {}, person.greeting)),
    meetActions(person, person.is_busy || isRegionBusy, onMeet));

/** People within reach. Those further off are only seen down the corridor. */
export const meetList = ({ cast, is_region_busy: isRegionBusy }, onMeet) => {
    const near = cast.filter(({ is_in_reach: isInReach }) => isInReach);
    return near.length > 0 && el('ul', { class: 'meets' },
        isRegionBusy && el('li', { class: 'hint' }, 'A match is reshaping this region right now.'),
        near.map((person) => meetCard(person, isRegionBusy, onMeet)));
};

export const encounterCard = ({ encounter, is_region_busy: isBusy }, here, onAnswer) => el('section',
    { class: 'encounter', role: 'dialog', 'aria-labelledby': 'encounter-title' },
    el('div', { class: 'encounter-who' }, el('p', { class: 'kicker' }, 'Something blocks your way'),
        el('h2', { id: 'encounter-title' }, encounter.name), el('p', {}, encounter.greeting)),
    el('div', { class: 'encounter-needs' }, el('h3', {}, 'It wants'), needMeters(encounter.needs, here.env, 'is-rival', 'It wants')),
    el('div', { class: 'dialog-actions' },
        el('button', { type: 'button', class: 'button button-rival', disabled: isBusy, onclick: () => onAnswer('contest') }, 'Contest this place'),
        el('button', { type: 'button', class: 'button', disabled: isBusy, onclick: () => onAnswer('cooperate') }, 'Work together'),
        el('button', { type: 'button', class: 'button button-quiet', onclick: () => onAnswer('walk_on') }, 'Walk on')));

const inviteRow = ({ id, mode, from, to, is_incoming: isIncoming }, onAnswer) => {
    const deed = mode === 'contest' ? 'contest this region' : 'work together here';
    if (!isIncoming) return el('div', { class: 'invite' }, `Waiting for ${to} to answer: ${deed}.`);
    return el('div', { class: 'invite' }, el('span', {}, `${from} wants to ${deed}${mode === 'contest' ? ' with you' : ''}.`),
        el('button', { type: 'button', class: 'button button-main', onclick: () => onAnswer(id, 'accept') }, 'Accept'),
        el('button', { type: 'button', class: 'button button-quiet', onclick: () => onAnswer(id, 'decline') }, 'Decline'));
};

export const inviteList = (invites, onAnswer) => invites.length > 0
    && el('div', { class: 'invites' }, invites.map((invite) => inviteRow(invite, onAnswer)));
