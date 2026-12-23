// A stretch of corridor to film in: the dungeon view, without the dungeon.
import { dimensions } from '../content.js';
import { centerOf } from '../dungeon/placing.js';

const [NORTH_SOUTH, ALL_WAYS] = [5, 15];
const LENGTH = 12;
const CROSSING = 5;
const START = { x: 1, y: 11 };
const NORTH = 0;
// How far the camera drifts in one shot, and where it finds somebody.
const DRIFT_CELLS = 2;
const APPROACH_CELLS = 0.7;
const PERSON_CELLS_AHEAD = 0.8;

const CELLS = [
    ...Array.from({ length: LENGTH }, (_, y) => [START.x, y, y === CROSSING ? ALL_WAYS : NORTH_SOUTH]),
    [0, CROSSING, 2], [2, CROSSING, 8],
];

/** A whole environment from the few things that matter about it. */
export const fullEnv = (particulars) => ({
    ...Object.fromEntries(dimensions().map(({ id, kind, states }) => [id, kind === 'discrete' ? states[0].id : 0])),
    ...particulars,
});

const END = { x: START.x, y: START.y - DRIFT_CELLS };

const personAt = (look) => {
    const { x, z } = centerOf({ x: END.x, y: END.y - PERSON_CELLS_AHEAD });
    return { id: look, name: look, look, kind: 'npc', x, z };
};

/** Shows a place. With seconds, the camera starts over and drifts through it. */
export const film = (view, particulars, { seconds = null, look = null } = {}) => view.show({
    dungeon: { span: LENGTH, seen: CELLS }, cell: END, facing: NORTH,
    regions: [{ x: 0, y: 0, env: fullEnv(particulars) }],
    people: look ? [personAt(look)] : [], isLifted: false,
    glide: seconds && { from: look ? { ...END, y: END.y + APPROACH_CELLS } : START, seconds },
});
