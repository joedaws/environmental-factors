// Which way you face, what your steps mean, and what the 3D view should show.
// The server only knows which cell you are in; turning your head is yours.
import { HEADINGS, facingToward, firstOpenFacing, isOpen, isSameCell, maskAt, turned } from './dungeon/headings.js';
import { placeCast, placeFacing } from './dungeon/placing.js';

const TURNS = { 'turn-left': -1, 'turn-right': 1 };
const STEPS = { forward: 0, right: 1, back: 2, left: 3 };
// A step the server never answered should not leave you stuck.
const ANSWER_TIMEOUT_MS = 1500;

/** What a stride does from here: a new facing, a heading to walk, or a wall. */
export const readStride = (stride, facing, mask) => {
    if (stride in TURNS) return { facing: turned(facing, TURNS[stride]) };
    const way = turned(facing, STEPS[stride]);
    return isOpen(mask, way) ? { heading: HEADINGS[way] } : { wall: way };
};

const withMatchEnv = (regions, here, env) => regions.map((region) => (isSameCell(region, here) ? { ...region, env } : region));

const matchPeople = ({ sides, my_side: mySide }, me, spot) => placeFacing({
    rivals: sides[2 - mySide].members,
    allies: sides[mySide - 1].members.filter(({ id }) => id !== me.id),
}, spot);

const worldPeople = ({ cast, encounter }, spot) => (encounter
    ? placeFacing({ rivals: [encounter] }, spot)
    : placeCast(cast, spot));

export const createExplorer = (view) => {
    let facing = null;
    let askedAt = 0;

    const spotOf = ({ me, dungeon }) => ({ cell: me.cell, facing, isClear: isOpen(maskAt(dungeon.seen, me.cell), facing) });

    return {
        facing: () => facing,
        /** Somewhere else entirely, so look for a corridor again. */
        lookAfresh: () => { facing = null; },
        /** Turn to whoever a match has just begun with, if they are next door. */
        faceRival: (world, match) => {
            const rivals = match.sides[2 - match.my_side].members.map(({ id }) => id);
            const rival = world.cast.find(({ id }) => rivals.includes(id));
            if (rival && !isSameCell(rival.cell, world.me.cell)) facing = facingToward(world.me.cell, rival.cell);
        },
        look: (world, match) => {
            const { me, dungeon, regions } = world;
            askedAt = 0;
            facing ??= firstOpenFacing(maskAt(dungeon.seen, me.cell));
            const spot = spotOf(world);
            view.show({
                dungeon, cell: me.cell, facing,
                regions: match ? withMatchEnv(regions, me.region, match.env) : regions,
                people: match ? matchPeople(match, me, spot) : worldPeople(world, spot),
                isLifted: !match && world.encounter !== null,
            });
        },
        /** Returns the heading to send to the server, if this was a step. */
        stride: (stride, { me, dungeon }) => {
            const isWaiting = Date.now() - askedAt < ANSWER_TIMEOUT_MS;
            if (isWaiting || view.isStepping()) return null;
            const result = readStride(stride, facing, maskAt(dungeon.seen, me.cell));
            if (result.facing !== undefined) facing = result.facing;
            if (result.wall !== undefined) view.bumpInto(result.wall);
            if (!result.heading) return null;
            askedAt = Date.now();
            return result.heading;
        },
    };
};
