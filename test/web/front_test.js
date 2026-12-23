import assert from 'node:assert/strict';
import { test } from 'node:test';
import { cardIds, continuums, discretes, plainEnv } from './catalog.js';
import { layOutPaper } from './paper.js';
import { BEATS, TITLE_PLACES } from '../../web/js/front/places.js';
import { isKnownLook } from '../../web/js/dungeon/figures.js';
import { WALL_KINDS, drawWall, surfaceKey } from '../../web/js/dungeon/surfaces.js';

layOutPaper();

const envs = [...TITLE_PLACES, ...BEATS, ...BEATS.flatMap(({ changes = [] }) => changes)].map(({ env }) => env);

test('the places in the opening are made of real dimensions and states', () => {
    for (const env of envs) {
        for (const [id, value] of Object.entries(env)) {
            const isReal = continuums.includes(id) ? Math.abs(value) <= 5 : discretes.get(id)?.includes(value);
            assert.ok(isReal, `${id}: ${value}`);
        }
        WALL_KINDS.forEach((kind) => drawWall({ ...plainEnv(), ...env }, kind));
    }
});

test('the opening casts figures and deals cards that exist', () => {
    BEATS.filter(({ look }) => look).forEach(({ look }) => assert.ok(isKnownLook(look), look));
    const dealt = BEATS.flatMap(({ changes = [] }) => changes).map(({ card }) => card).filter(Boolean);
    assert.ok(dealt.length >= 3);
    dealt.forEach((card) => assert.ok(cardIds.includes(card), card));
});

test('every change can be seen, and leaves time to see it', () => {
    for (const { env, changes = [], seconds } of BEATS) {
        const looks = [env, ...changes.map((change) => change.env)].map((place) => surfaceKey({ ...plainEnv(), ...place }));
        looks.slice(1).forEach((look, index) => assert.notEqual(look, looks[index]));
        changes.forEach(({ at }) => assert.ok(seconds - at >= 2, `${at} of ${seconds}`));
    }
});

test('the scale under the title has something to show in every place', () => {
    TITLE_PLACES.forEach(({ env, shows }) => assert.ok(continuums.includes(shows) && Math.abs(env[shows]) >= 4, shows));
});
