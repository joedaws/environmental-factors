// The map you draw as you go: a small one centered on you, and all of it.
import { svg } from '../dom.js';
import { HEADINGS, STEPS, isOpen, regionKey, regionOf } from './headings.js';
import { paletteOf } from './palette.js';

const UNIT = 10;
const LOCAL_RADIUS = 4;
const PERSON_RADIUS = 2.4;
const LABEL_RADIUS = 5;
const ARROW = 'M0 -4.2L3.4 3.6L0 1.9L-3.4 3.6Z';

const wallOf = ({ x, y }, facing) => {
    const [dx, dy] = STEPS[facing];
    const [cx, cy] = [(x + 0.5 + dx / 2) * UNIT, (y + 0.5 + dy / 2) * UNIT];
    const half = UNIT / 2;
    return dx === 0 ? `M${cx - half} ${cy}h${UNIT}` : `M${cx} ${cy - half}v${UNIT}`;
};

const cellTile = ([x, y], floor) => svg('rect', { x: x * UNIT, y: y * UNIT, width: UNIT + 0.3, height: UNIT + 0.3, fill: floor });

const wallsOf = (cells) => cells.flatMap(([x, y, mask]) =>
    HEADINGS.map((_, facing) => (isOpen(mask, facing) ? '' : wallOf({ x, y }, facing)))).join('');

const personDot = ({ cell, kind }) => svg('circle', { class: `map-person is-${kind}`, r: PERSON_RADIUS,
    cx: (cell.x + 0.5) * UNIT, cy: (cell.y + 0.5) * UNIT });

const youArrow = ({ x, y }, facing) => svg('path', { class: 'map-you', d: ARROW,
    transform: `translate(${(x + 0.5) * UNIT} ${(y + 0.5) * UNIT}) rotate(${facing * 90})` });

const drawCells = ({ dungeon, regions, cast }, cells) => {
    const floors = new Map(regions.map((region) => [regionKey(region), paletteOf(region.env).floor]));
    return [
        cells.map((cell) => cellTile(cell, floors.get(regionKey(regionOf({ x: cell[0], y: cell[1] }, dungeon.span))))),
        svg('path', { class: 'map-walls', d: wallsOf(cells) }),
        cast.map(personDot),
    ];
};

export const miniMap = (world, facing) => {
    const { x, y } = world.me.cell;
    const size = (2 * LOCAL_RADIUS + 1) * UNIT;
    const near = world.dungeon.seen.filter(([cx, cy]) => Math.abs(cx - x) <= LOCAL_RADIUS && Math.abs(cy - y) <= LOCAL_RADIUS);
    return svg('svg', { class: 'mini-map', 'aria-hidden': 'true',
        viewBox: `${(x - LOCAL_RADIUS) * UNIT} ${(y - LOCAL_RADIUS) * UNIT} ${size} ${size}` }, drawCells(world, near), youArrow(world.me.cell, facing));
};

const regionLabel = ({ x, y, distance }, span) => {
    const at = { x: x * span * UNIT + LABEL_RADIUS, y: y * span * UNIT + LABEL_RADIUS };
    return svg('g', { class: `map-label${distance === 0 ? ' is-home' : ''}`, transform: `translate(${at.x} ${at.y})` },
        svg('circle', { r: LABEL_RADIUS }), svg('text', { y: 2.4 }, distance === 0 ? '♥' : distance));
};

const borders = ({ width, height, span }) => {
    const across = Array.from({ length: height / span - 1 }, (_, i) => `M0 ${(i + 1) * span * UNIT}h${width * UNIT}`);
    const down = Array.from({ length: width / span - 1 }, (_, i) => `M${(i + 1) * span * UNIT} 0v${height * UNIT}`);
    return svg('path', { class: 'map-borders', d: [...across, ...down].join('') });
};

export const fullMap = (world, facing) => {
    const { width, height, span, seen } = world.dungeon;
    return svg('svg', { class: 'full-map', role: 'img', 'aria-label': `Map of the ${world.regions.length} regions you have seen`,
        viewBox: `-2 -2 ${width * UNIT + 4} ${height * UNIT + 4}` },
    svg('rect', { class: 'map-paper', width: width * UNIT, height: height * UNIT }),
    borders(world.dungeon), drawCells(world, seen), world.regions.map((region) => regionLabel(region, span)), youArrow(world.me.cell, facing));
};
