// What the title page and the opening scene show. Places are written as the
// dimensions that set them apart; everything else about them is neutral.
const HEARTH = { temperature: 4, comfort: 4, light: 1, vibrance: 2, material: 'brick', ground: 'carpet', glow: 'fireplace',
    critters: 'cats', table: 'fresh_bread', smell: 'baked_goods', decor: 'quilts', weather: 'falling_leaves', water: 'no_water', music: 'silence' };
const FROST = { temperature: -5, light: 1, comfort: -3, vibrance: 1, sound: -4, hour: 'midnight', material: 'glass', ground: 'cobblestone', glow: 'moonlight',
    critters: 'no_critters', table: 'empty_table', smell: 'neutral', decor: 'clocks', weather: 'snowfall', water: 'no_water' };
const CARNIVAL = { vibrance: 5, color: 5, mood: 5, sound: 5, light: 2, crowding: 4, hour: 'dusk', material: 'cloth', ground: 'sand', glow: 'neon',
    critters: 'goats', table: 'berries', decor: 'masks', weather: 'rainbow', water: 'no_water', music: 'drums' };
const SPA = { temperature: 5, moisture: 4, light: 2, texture: -3, hour: 'noon', material: 'wood', ground: 'moss', glow: 'candles',
    critters: 'frogs', table: 'spicy_noodles', decor: 'houseplants', weather: 'sunshine', water: 'hot_spring' };
const ATTIC = { light: -4, mystery: 4, magic: 3, age: 4, material: 'wood', ground: 'floorboards', glow: 'candles',
    critters: 'moths', table: 'empty_table', decor: 'books', weather: 'drizzle', hour: 'midnight' };
const PLAIN = { vibrance: -4, color: -4, comfort: -2, material: 'stone', ground: 'floorboards', glow: 'candles',
    critters: 'no_critters', table: 'empty_table', smell: 'neutral', decor: 'clocks', weather: 'drizzle', water: 'no_water', light: -2 };
const WAY_DOWN = { light: -1, magic: 4, mystery: 4, scale: 3, temperature: -3, vibrance: 3, hour: 'midnight', material: 'stone', ground: 'cobblestone', glow: 'fairy_lights',
    critters: 'moths', table: 'empty_table', smell: 'neutral', decor: 'maps', weather: 'drizzle', water: 'no_water', music: 'silence' };

/** Behind the title, in turn. shows is the scale that sets each one apart. */
export const TITLE_PLACES = [
    { env: SPA, shows: 'temperature' }, { env: FROST, shows: 'temperature' },
    { env: CARNIVAL, shows: 'sound' }, { env: { ...ATTIC, sound: -4 }, shows: 'sound' },
];

/**
 * The opening scene. Each beat walks slowly down a corridor. changes happen to
 * the place while it is on screen, some of them by a card.
 */
export const BEATS = [
    { env: HEARTH, seconds: 4.5, caption: 'You had a home once.' },
    { env: HEARTH, seconds: 5.5, caption: 'Then the place changed, and it was not yours any more.', isSamePlace: true,
        changes: [{ at: 0.7, env: { ...HEARTH, light: -2, glow: 'moonlight', critters: 'no_critters', table: 'empty_table' } }, { at: 2, env: FROST }] },
    { env: SPA, seconds: 3.6, caption: 'Some like it hot.', look: 'spa_owner' },
    { env: FROST, seconds: 3.6, caption: 'Some like it cold.', look: 'frost_hermit' },
    { env: CARNIVAL, seconds: 3.6, caption: 'And some like it loud.', look: 'carnival_kid' },
    { env: PLAIN, seconds: 7.5, caption: 'But any place can change, one card at a time.', changes: [
        { at: 1.4, card: 'light-the-hearth', env: { ...PLAIN, glow: 'fireplace', light: 1, temperature: 3 } },
        { at: 3, card: 'paint-it-marigold', env: { ...PLAIN, glow: 'fireplace', light: 2, temperature: 3, vibrance: 4, color: 3 } },
        { at: 4.6, card: 'cat-moves-in', env: { ...HEARTH, light: 2, vibrance: 4, color: 3, critters: 'cats' } },
    ] },
    { env: WAY_DOWN, seconds: 5.5, caption: 'Somewhere down here is one that suits you.' },
];
