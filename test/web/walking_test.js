import assert from 'node:assert/strict';
import { test } from 'node:test';
import { ahead, facingToward, firstOpenFacing, isOpen, maskAt, regionOf, shortestTurn, turned } from '../../web/js/dungeon/headings.js';
import { CELL, placeCast, placeFacing } from '../../web/js/dungeon/placing.js';
import { createExplorer, readStride } from '../../web/js/explore.js';

const [NORTH, EAST, SOUTH, WEST] = [0, 1, 2, 3];
const OPEN_NORTH_AND_EAST = 1 + 2;

test('openings add up north 1, east 2, south 4, west 8, as the server sends them', () => {
    assert.deepEqual([NORTH, EAST, SOUTH, WEST].map((facing) => isOpen(OPEN_NORTH_AND_EAST, facing)), [true, true, false, false]);
    assert.equal(maskAt([[2, 3, 9]], { x: 2, y: 3 }), 9);
    assert.equal(maskAt([[2, 3, 9]], { x: 3, y: 3 }), 0);
});

test('turning wraps around in both directions', () => {
    assert.equal(turned(NORTH, -1), WEST);
    assert.equal(turned(WEST, 1), NORTH);
});

test('north is up the map and east is to the right', () => {
    assert.deepEqual(ahead({ x: 4, y: 4 }, NORTH), { x: 4, y: 3 });
    assert.deepEqual(ahead({ x: 4, y: 4 }, EAST), { x: 5, y: 4 });
    assert.equal(facingToward({ x: 4, y: 4 }, { x: 4, y: 5 }), SOUTH);
    assert.equal(facingToward({ x: 4, y: 4 }, { x: 3, y: 4 }), WEST);
});

test('the camera takes the short way round', () => {
    assert.equal(shortestTurn(0, (-3 * Math.PI) / 2), Math.PI / 2);
    assert.equal(shortestTurn((-3 * Math.PI) / 2, 0), -Math.PI / 2);
});

test('you arrive looking down a corridor', () => {
    assert.equal(firstOpenFacing(4), SOUTH);
});

test('cells belong to square regions', () => {
    assert.deepEqual(regionOf({ x: 5, y: 6 }, 3), { x: 1, y: 2 });
});

test('strides are relative to the way you face', () => {
    assert.deepEqual(readStride('forward', EAST, OPEN_NORTH_AND_EAST), { heading: 'east' });
    assert.deepEqual(readStride('left', EAST, OPEN_NORTH_AND_EAST), { heading: 'north' });
    assert.deepEqual(readStride('back', EAST, OPEN_NORTH_AND_EAST), { wall: WEST });
    assert.deepEqual(readStride('turn-right', EAST, OPEN_NORTH_AND_EAST), { facing: SOUTH });
});

const world = { me: { id: 'me', cell: { x: 1, y: 1 }, region: { x: 0, y: 0 } }, cast: [], encounter: null,
    regions: [{ x: 0, y: 0, env: {} }], dungeon: { span: 3, seen: [[1, 1, 1]] } };

const watchedExplorer = () => {
    const calls = { shown: [], bumps: [] };
    const view = { show: (what) => calls.shown.push(what), bumpInto: (facing) => calls.bumps.push(facing), isStepping: () => false };
    const explorer = createExplorer(view);
    explorer.look(world, null);
    return { explorer, calls };
};

test('a second step waits for the server to answer the first', () => {
    const { explorer } = watchedExplorer();
    assert.equal(explorer.stride('forward', world), 'north');
    assert.equal(explorer.stride('forward', world), null);
    explorer.look(world, null);
    assert.equal(explorer.stride('forward', world), 'north');
});

test('walking into a wall bumps and asks the server nothing', () => {
    const { explorer, calls } = watchedExplorer();
    assert.equal(explorer.stride('back', world), null);
    assert.deepEqual(calls.bumps, [SOUTH]);
});

test('during a match the place looks the way the cards have left it', () => {
    const { explorer, calls } = watchedExplorer();
    const [rival, me] = [{ id: 'them', look: 'goat' }, { id: 'me', look: 'archivist' }];
    explorer.look(world, { env: { light: 5 }, my_side: 1, sides: [{ members: [me] }, { members: [rival] }] });
    const { regions, people } = calls.shown.at(-1);
    assert.equal(regions[0].env.light, 5);
    assert.deepEqual(people.map(({ id }) => id), ['them']);
});

const spot = { cell: { x: 2, y: 2 }, facing: NORTH, isClear: true };

test('people sharing a cell stand side by side in it', () => {
    const cell = { x: 2, y: 0 };
    const [left, right] = placeCast([{ id: 1, cell }, { id: 2, cell }], spot);
    assert.equal(left.z, right.z);
    assert.ok(right.x - left.x > 0.5);
    assert.equal((left.x + right.x) / 2, 2 * CELL);
});

test('someone in your own cell stands in front of you, not inside you', () => {
    const [person] = placeCast([{ id: 1, cell: spot.cell }], spot);
    assert.ok(person.z < 2 * CELL);
});

test('facing a wall, a rival stands on your side of it', () => {
    const [rival] = placeFacing({ rivals: [{ id: 1 }] }, { ...spot, isClear: false });
    assert.ok(2 * CELL - rival.z < CELL / 2);
});

test('an ally stands to your left whichever way you face', () => {
    const [, ally] = placeFacing({ rivals: [{ id: 1 }], allies: [{ id: 2 }] }, { ...spot, facing: SOUTH });
    assert.ok(ally.x > 2 * CELL);
});
