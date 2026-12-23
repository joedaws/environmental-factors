import assert from 'node:assert/strict';
import { test } from 'node:test';
import { archetypeIds, continuums, discretes, neighborLooks, plainEnv } from './catalog.js';
import { layOutPaper } from './paper.js';
import { drawFigure, isKnownLook } from '../../web/js/dungeon/figures.js';
import { drawProp, propsOf } from '../../web/js/dungeon/props.js';
import { WALL_KINDS, drawCeiling, drawFloor, drawPost, drawWall, surfaceKey } from '../../web/js/dungeon/surfaces.js';
import { WEATHERS } from '../../web/js/dungeon/weather_kinds.js';
import { dimensionPath, statePath } from '../../web/js/icons.js';

layOutPaper();

const drawAll = (env) => {
    WALL_KINDS.forEach((kind) => drawWall(env, kind));
    [true, false].forEach((isWet) => drawFloor(env, isWet));
    drawCeiling(env);
    drawPost(env);
    propsOf(env).forEach((kind) => drawProp(env, kind));
};

test('the game has 40 dimensions, and each has a symbol of its own', () => {
    const ids = [...continuums, ...discretes.keys()];
    assert.equal(ids.length, 40);
    assert.equal(new Set(ids.map(dimensionPath)).size, 40);
    ids.forEach((id) => assert.match(dimensionPath(id), /^M/, id));
});

test('every state of a discrete dimension has a symbol', () => {
    for (const [id, states] of discretes) states.forEach((state) => assert.match(statePath(state) ?? '', /^M/, `${id}: ${state}`));
});

test('every state of a discrete dimension can be drawn as a place', () => {
    for (const [id, states] of discretes) states.forEach((state) => drawAll({ ...plainEnv(), [id]: state }));
});

test('both ends of every scale can be drawn as a place', () => {
    continuums.forEach((id) => [-5, 5].forEach((value) => drawAll({ ...plainEnv(), [id]: value })));
});

test('every weather falls its own way', () => {
    assert.deepEqual(Object.keys(WEATHERS).sort(), [...discretes.get('weather')].sort());
});

test('every archetype and neighbor has a figure', () => {
    assert.equal(archetypeIds.length, 12);
    assert.ok(neighborLooks.length >= 15);
    for (const look of [...archetypeIds, ...neighborLooks, 'unravelling']) {
        assert.ok(isKnownLook(look), look);
        drawFigure(look);
    }
});

test('a change you can see calls for a new drawing, and one you cannot does not', () => {
    const env = plainEnv();
    assert.notEqual(surfaceKey({ ...env, light: 3 }), surfaceKey(env));
    assert.equal(surfaceKey({ ...env, privacy: 3 }), surfaceKey(env));
});

test('empty tables, silence and absent critters leave nothing standing about', () => {
    assert.deepEqual(propsOf({ ...plainEnv(), critters: 'no_critters', table: 'empty_table', smell: 'neutral', music: 'silence' }), []);
});
