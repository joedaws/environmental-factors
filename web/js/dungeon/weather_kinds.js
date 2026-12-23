// How each weather looks and falls. fall is in dungeon units a second, and
// negative for things that rise; d is a mark on a 32 x 32 grid.
export const WEATHERS = {
    sunshine: { count: 36, fall: -0.05, sway: 0.25, size: 0.05, d: 'M16 10a6 6 0 1 0 .1 0z', fill: '#fff1a8' },
    drizzle: { count: 90, fall: 3.4, sway: 0, size: 0.2, d: 'M16 3V29', stroke: '#3f6fb5' },
    thunderstorm: { count: 220, fall: 5.2, sway: 0, size: 0.28, d: 'M19 2L13 30', stroke: '#2f4f93' },
    snowfall: { count: 130, fall: 0.5, sway: 0.4, size: 0.09, d: 'M16 6a10 10 0 1 0 .1 0z', fill: '#ffffff', stroke: '#8fa6cf' },
    rainbow: { count: 60, fall: -0.12, sway: 0.3, size: 0.09, d: 'M16 6a10 10 0 1 0 .1 0z', fill: '#ffffff', isRainbow: true },
    falling_leaves: { count: 46, fall: 0.6, sway: 0.9, size: 0.17, d: 'M4 22C6 6 18 4 28 6 28 18 20 28 4 22zM4 24L20 12', fill: '#e08a3c', stroke: '#7a3f1d' },
};
export const SPARKLE = { fall: -0.2, sway: 0.3, size: 0.13, d: 'M16 2q2 12 14 14-12 2-14 14-2-12-14-14 12-2 14-14z', fill: '#ffd95c', stroke: '#1a2461' };
