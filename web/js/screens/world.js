// Exploring: the dungeon through your own eyes, with the notebook beside it.
import { el } from '../dom.js';
import { coachNote, lessonOffer } from '../coach.js';
import { isSameCell } from '../dungeon/headings.js';
import { PAGES, drawer } from './drawer.js';
import { compassMap, encounterCard, inviteList, meetList, needStrip, plaque, walkPad } from './hud.js';

const TURN_ZONE = 0.28;

/** Tapping the view itself turns at its edges and walks in the middle. */
const strideFromTap = ({ clientX, currentTarget }) => {
    const { left, width } = currentTarget.getBoundingClientRect();
    const share = (clientX - left) / width;
    if (share < TURN_ZONE) return 'turn-left';
    return share > 1 - TURN_ZONE ? 'turn-right' : 'forward';
};

const describeView = (here, cast) => {
    const seen = cast.map(({ name }) => name).join(', ');
    return `A corridor in ${here.name}.${seen ? ` In sight: ${seen}.` : ''}`;
};

export const worldScreen = (world, { facing, page, openSections, view, coach }, actions) => {
    const { me, encounter } = world;
    const here = world.regions.find((region) => isSameCell(region, me.region));
    const isStuck = encounter !== null;
    const isNew = me.wants_lesson && !coach && !isStuck;
    view.canvas.setAttribute('aria-label', describeView(here, world.cast));
    return el('div', { class: 'world' },
        el('section', { class: `stage${isStuck ? ' has-encounter' : ''}`, 'aria-label': 'Dungeon' },
            el('div', { class: 'eyes', onclick: isStuck ? null : (event) => actions.onStride(strideFromTap(event)) }, view.canvas),
            el('div', { class: 'stage-top' },
                el('div', { class: 'stage-where' }, plaque(here), needStrip(me.needs, here.env, () => actions.onOpenPage('place'))),
                compassMap(world, facing, () => actions.onOpenPage('map'))),
            coach && coachNote(coach, null, actions),
            inviteList(world.invites, actions.onAnswerInvite),
            el('div', { class: 'stage-foot' },
                encounter ? encounterCard(world, here, actions.onAnswerEncounter) : meetList(world, actions.onMeet),
                !isStuck && el('div', { class: 'stage-controls' },
                    el('nav', { class: 'openers', 'aria-label': 'Notebook pages' }, PAGES.map(([id, label]) =>
                        el('button', { type: 'button', class: 'button', onclick: () => actions.onOpenPage(id) }, label))),
                    walkPad(actions.onStride, isStuck)))),
        drawer(world, here, { page, facing, openSections, isPractising: Boolean(coach) }, actions),
        isNew && lessonOffer(actions));
};
