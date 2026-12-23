// Turns an environment into colors. Bright places are pale, muted ones grey,
// warm ones lean toward ochre and cool ones toward blue.

const HOURS = {
    dawn: { hue: 24, lightness: 78 },
    noon: { hue: 200, lightness: 82 },
    dusk: { hue: 262, lightness: 62 },
    midnight: { hue: 232, lightness: 26 },
};
const GROUNDS = {
    moss: [108, 36], sand: [42, 52], floorboards: [26, 42], cobblestone: [222, 24], carpet: [350, 42], puddles: [188, 30],
};
const MATERIALS = {
    wood: [28, 42, 60], stone: [32, 20, 70], glass: [185, 40, 80], brick: [10, 46, 60], cloth: [45, 55, 74], metal: [205, 30, 62],
};
const FOLIAGE = { spring: 96, summer: 128, autumn: 26, winter: 190 };

export const GLOWS = {
    candles: '#ffcf70', fireplace: '#ff8a4c', neon: '#ff6bd0', moonlight: '#b9caff', fairy_lights: '#ffe68a', skylight: '#c3ecff',
};

const clamp = (value, low, high) => Math.max(low, Math.min(high, value));

export const paletteOf = (env) => {
    const strength = clamp(1 + env.vibrance * 0.13, 0.25, 1.65) * (env.color < 0 ? 1 + env.color * 0.17 : 1);
    const warmth = env.temperature * -4;
    const tint = (hue, saturation, lightness) =>
        `hsl(${hue}, ${clamp(saturation * strength, 2, 68)}%, ${clamp(lightness + env.light * 2, 8, 92)}%)`;
    const hour = HOURS[env.hour];
    const [groundHue, groundSaturation] = GROUNDS[env.ground];
    const [wallHue, wallSaturation, wallLightness] = MATERIALS[env.material];
    return {
        sky: tint(hour.hue, 36, hour.lightness),
        // Distance fades to a dim version of the sky.
        distance: tint(hour.hue, 34, hour.lightness * 0.42 + 6),
        wall: tint(wallHue + warmth, wallSaturation, wallLightness),
        wallDark: tint(wallHue + warmth, wallSaturation, wallLightness - 14),
        floor: tint(groundHue + warmth, groundSaturation, 56),
        floorDark: tint(groundHue + warmth, groundSaturation, 44),
        ceiling: tint(wallHue + warmth, wallSaturation * 0.6, 46),
        foliage: tint(FOLIAGE[env.season], 46, 42),
        water: tint(202, 56, 56),
        glow: GLOWS[env.glow],
    };
};
