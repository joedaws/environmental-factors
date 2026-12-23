// Where everybody stands, in dungeon units: x east, z south, one cell is CELL.
import { STEPS, isSameCell, turned } from './headings.js';

export const CELL = 3;

const SHOULDER_ROOM = 1;
// Somebody in your own cell stands before you, close enough to stay in front
// of the wall when you are facing one.
const FACE_TO_FACE = 1.05;
const FACE_TO_FACE_IN_THE_OPEN = 1.35;
const ALLY_SIDE = -1.15;

export const centerOf = ({ x, y }) => ({ x: x * CELL, z: y * CELL });

const shifted = ({ x, z }, facing, distance) => ({ x: x + STEPS[facing][0] * distance, z: z + STEPS[facing][1] * distance });

const spread = (index, count) => (index - (count - 1) / 2) * SHOULDER_ROOM;

const before = (cell, facing, isClear) => shifted(centerOf(cell), facing, isClear ? FACE_TO_FACE_IN_THE_OPEN : FACE_TO_FACE);

/** People in the corridors, side by side when they share a cell. */
export const placeCast = (cast, { cell, facing, isClear }) => cast.map((person) => {
    const sharing = cast.filter((other) => isSameCell(other.cell, person.cell));
    const base = isSameCell(person.cell, cell) ? before(cell, facing, isClear) : centerOf(person.cell);
    return { ...person, is_tagged: true, ...shifted(base, turned(facing, 1), spread(sharing.indexOf(person), sharing.length)) };
});

/** Rivals in a match or encounter face you; an ally stands at your left hand. */
export const placeFacing = ({ rivals, allies = [] }, { cell, facing, isClear }) => {
    const front = before(cell, facing, isClear);
    const right = turned(facing, 1);
    return [
        ...rivals.map((person, i) => ({ ...person, ...shifted(front, right, spread(i, rivals.length) + (allies.length > 0 ? 0.35 : 0)) })),
        ...allies.map((person) => ({ ...person, ...shifted(front, right, ALLY_SIDE) })),
    ];
};
