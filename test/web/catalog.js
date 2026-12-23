// Reads the game's content files, so the tests cover whatever is in them.
import { readFileSync } from 'node:fs';

const read = (name) => readFileSync(new URL(`../../priv/content/${name}.config`, import.meta.url), 'utf8').replace(/^\s*%.*$/gm, '');

const dimensionsText = read('dimensions');

export const continuums = [...dimensionsText.matchAll(/\{continuum,\s*(\w+)/g)].map(([, id]) => id);

export const discretes = new Map([...dimensionsText.matchAll(/\{discrete,\s*(\w+),\s*"[^"]*",\s*\[([^\]]*)\]/g)]
    .map(([, id, states]) => [id, [...states.matchAll(/\{(\w+),/g)].map(([, state]) => state)]));

export const archetypeIds = [...read('archetypes').matchAll(/\{archetype,\s*(\w+)/g)].map(([, id]) => id);

export const neighborLooks = [...read('neighbors').matchAll(/\{(?:wanderer|encounter),\s*"[^"]*",\s*(\w+)/g)].map(([, look]) => look);

export const cardIds = [...read('cards').matchAll(/\{card,\s*"([^"]*)"/g)].map(([, name]) => name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, ''));

const AWAITS = '(?:\\w+|\\{(?:select|swap), "[^"]+"\\}|\\{play, "[^"]+", \\w+\\})';

/** The places that the notes in the practice rooms point at. */
export const lessonLooks = [...read('lesson').matchAll(new RegExp(`\\{${AWAITS}, (\\w+), "`, 'g'))].map(([, look]) => look);

export const plainEnv = () => Object.fromEntries([
    ...continuums.map((id) => [id, 0]),
    ...[...discretes].map(([id, [first]]) => [id, first]),
]);
