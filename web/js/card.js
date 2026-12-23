// A card, laid out as sketched: name on the left, then the dimension's symbol
// and how far the card moves it, the art, and the effects underneath.
import { el, svg } from './dom.js';
import { card as findCard, describeMove, dimensions } from './content.js';
import { dimensionIcon, dimensionPath, stateIcon, statePath } from './icons.js';

const GOLDEN_ANGLE = 137.5;

const hueOf = (dimensionId) =>
    Math.round((dimensions().findIndex(({ id }) => id === dimensionId) * GOLDEN_ANGLE) % 360);

const amount = (move) => {
    if (move.kind === 'set') return stateIcon(move.state);
    return move.kind === 'either' ? `±${move.amount}` : `+${Math.abs(move.amount)}`;
};

const isSecondPole = (move) => move.kind === 'slide' && move.amount < 0;

// The art is a wash of the dimension's own color with its symbol inked over
// it, repeated once for each step the card moves. The second pole is drawn at
// night, so the two directions are easy to tell apart.
const symbolAt = (path, x, y, scale, turn) => svg('path', { d: path, class: 'art-symbol',
    transform: `translate(${x} ${y}) rotate(${turn}) scale(${scale}) translate(-12 -12)` });

const LAYOUTS = {
    1: [[60, 38, 2.5, -4]],
    2: [[38, 40, 1.9, -10], [83, 35, 1.9, 9]],
    3: [[27, 44, 1.45, -12], [60, 33, 1.9, 3], [94, 45, 1.45, 13]],
};

const art = ({ dimension, move }) => {
    const hue = hueOf(dimension);
    const isDark = isSecondPole(move);
    const path = move.kind === 'set' ? statePath(move.state) : dimensionPath(dimension);
    const copies = LAYOUTS[move.kind === 'set' ? 1 : Math.abs(move.amount)];
    const [paper, wash, blob] = isDark
        ? [`hsl(${hue} 30% 34%)`, `hsl(${hue + 24} 34% 27%)`, `hsl(${hue - 20} 38% 43%)`]
        : [`hsl(${hue} 62% 86%)`, `hsl(${hue + 24} 58% 77%)`, `hsl(${hue - 20} 72% 92%)`];
    return svg('svg', { class: `card-art${isDark ? ' is-dark' : ''}`, viewBox: '0 0 120 76',
        preserveAspectRatio: 'xMidYMid slice', 'aria-hidden': 'true' },
    svg('rect', { width: 120, height: 76, fill: paper }),
    svg('path', { d: 'M0 52C20 40 42 60 66 50S104 42 120 54V76H0Z', fill: wash }),
    svg('ellipse', { cx: 60, cy: 36, rx: 44, ry: 25, fill: blob, transform: 'rotate(-6 60 36)' }),
    move.kind === 'either' && svg('path', { class: 'art-arrows', d: 'M14 66H106M20 61l-6 5 6 5M100 61l6 5-6 5' }),
    copies.map((layout) => symbolAt(path, ...layout)));
};

export const drawCard = (cardId, { isSelected = false, isDisabled = false, onSelect = null } = {}) => {
    const { name, dimension, move, effects } = findCard(cardId);
    return el('button', { class: `card${isSelected ? ' is-selected' : ''}`, type: 'button',
        'aria-pressed': String(isSelected), disabled: isDisabled, onclick: onSelect, 'data-card': cardId },
    el('span', { class: 'card-head' },
        el('span', { class: 'card-name' }, name),
        el('span', { class: 'card-circle' }, dimensionIcon(dimension, { isStruck: isSecondPole(move) })),
        el('span', { class: 'card-circle card-amount' }, amount(move))),
    art({ dimension, move }),
    el('span', { class: 'card-move' }, describeMove(dimension, move)),
    el('span', { class: 'card-effects' }, effects.map((text) => el('span', {}, text))));
};
