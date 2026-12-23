// A dimension, drawn the way the notebook does: Bright <--> Dark, with the
// first pole on the left. Markers show where things are and where people
// would like them to be.
import { el, prefersReducedMotion } from './dom.js';
import { describeValue, dimension, gap, limit, stateLabel } from './content.js';
import { dimensionIcon, stateIcon } from './icons.js';

const SLIDE_MS = 700;

const percentAlong = (value) => ((limit() - value) / (2 * limit())) * 100;

const slideFrom = (marker, previous, value) => {
    if (previous === undefined || previous === value || prefersReducedMotion()) return;
    marker.animate([{ left: `${percentAlong(previous)}%` }, { left: `${percentAlong(value)}%` }],
        { duration: SLIDE_MS, easing: 'cubic-bezier(.3,1.4,.5,1)' });
};

const mark = (className, value) => {
    const node = el('span', { class: `mark ${className}` });
    node.style.left = `${percentAlong(value)}%`;
    return node;
};

const continuumMeter = ({ positive, negative }, { value, previous, targets, preview }) => {
    const current = mark('mark-now', value);
    slideFrom(current, previous, value);
    return el('div', { class: 'scale' },
        el('span', { class: `pole${value > 0 ? ' is-leaning' : ''}` }, positive),
        el('div', { class: 'track' },
            targets.map(({ className, value: target }) => mark(`mark-target ${className}`, target)),
            preview !== undefined && preview !== value && mark('mark-preview', preview),
            current),
        el('span', { class: `pole pole-right${value < 0 ? ' is-leaning' : ''}` }, negative));
};

const discreteMeter = ({ id, label }, { value, previous, targets, preview }) => {
    const hasChanged = previous !== undefined && previous !== value;
    const hasPreview = preview !== undefined && preview !== value;
    return el('div', { class: 'states' },
        el('span', { class: 'pole' }, label),
        el('span', { class: `state state-now${hasChanged ? ' is-changed' : ''}` }, stateIcon(value), stateLabel(id, value)),
        hasPreview && el('span', { class: 'state state-preview' }, 'then ', stateLabel(id, preview)),
        targets.map(({ className, value: target }) => el('span',
            { class: `state state-target ${className}${target === value ? ' is-met' : ''}` },
            stateIcon(target), stateLabel(id, target))));
};

/**
 * targets: [{className, value, who}] where className is one of
 * 'is-mine', 'is-rival' or 'is-harmony'.
 */
export const meter = (dimensionId, { value, previous, targets = [], preview }) => {
    const details = dimension(dimensionId);
    const metBy = targets.length > 0 && targets[0].value === value ? targets[0].className : null;
    const spoken = [`${details.label}: ${describeValue(dimensionId, value)}.`,
        ...targets.map(({ who, value: target }) => `${who}: ${describeValue(dimensionId, target)}.`)].join(' ');
    const draw = details.kind === 'discrete' ? discreteMeter : continuumMeter;
    return el('div', { class: `meter${metBy ? ` is-met ${metBy}` : ''}`, role: 'group', 'aria-label': spoken, 'data-dimension': dimensionId },
        dimensionIcon(dimensionId), draw(details, { value, previous, targets, preview }));
};

/** What each need is still missing, small enough to take in at a glance. */
export const needChips = (needs, env) => needs.map(({ dimension: id, value }) => {
    const missing = gap(env[id], value);
    return el('span', { class: `chip${missing === 0 ? ' is-met' : ''}`, title: dimension(id).label }, dimensionIcon(id), missing === 0 ? '✓' : missing);
});

export const needMeters = (needs, env, className, who) => needs.map(({ dimension: id, value }) =>
    meter(id, { value: env[id], targets: [{ className, value, who }] }));
