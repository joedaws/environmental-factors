// Small paper cut-outs that stand about: critters, a laid table, a smell or
// a tune hanging in the air, and heaps of things in cluttered places.
import { dimensionPath, statePath } from '../icons.js';
import { paletteOf } from './palette.js';

const SIZE = 192;
const INK = '#1a2461';
const PAPER = '#fffcf2';
const CUTOUT_WIDTH = 4.2;
const ICON_SIZE = 24;

const canvasPen = () => {
    const canvas = document.createElement('canvas');
    canvas.width = SIZE;
    canvas.height = SIZE;
    const pen = canvas.getContext('2d');
    pen.lineJoin = 'round';
    pen.lineCap = 'round';
    return pen;
};

const cutOut = (pen, d, { x, y, size, fill = PAPER }) => {
    const path = new Path2D(d);
    pen.save();
    pen.translate(x - size / 2, y - size / 2);
    pen.scale(size / ICON_SIZE, size / ICON_SIZE);
    Object.assign(pen, { strokeStyle: PAPER, lineWidth: CUTOUT_WIDTH });
    pen.stroke(path);
    pen.fillStyle = fill;
    pen.fill(path);
    Object.assign(pen, { strokeStyle: INK, lineWidth: 1.7 });
    pen.stroke(path);
    pen.restore();
};

const drawings = {
    critters: (pen, env) => cutOut(pen, statePath(env.critters), { x: 96, y: 118, size: 140 }),
    table: (pen, env, colors) => {
        pen.fillStyle = colors.wall;
        Object.assign(pen, { strokeStyle: INK, lineWidth: 5 });
        const legs = new Path2D('M42 112V186M150 112V186');
        const top = new Path2D('M20 96h152l-8 20H28z');
        pen.stroke(legs);
        pen.fill(top);
        pen.stroke(top);
        cutOut(pen, statePath(env.table), { x: 96, y: 58, size: 84 });
    },
    smell: (pen, env) => cutOut(pen, statePath(env.smell), { x: 96, y: 96, size: 110 }),
    music: (pen, env) => cutOut(pen, statePath(env.music), { x: 96, y: 96, size: 110 }),
    heap: (pen, env, colors) => {
        cutOut(pen, dimensionPath('order'), { x: 70, y: 128, size: 120, fill: colors.wallDark });
        cutOut(pen, dimensionPath('order'), { x: 134, y: 142, size: 96, fill: colors.foliage });
    },
};

const NOTHING = { critters: 'no_critters', table: 'empty_table', smell: 'neutral', music: 'silence' };

/** height: where the middle of the cut-out is, above the floor. */
const PLACES = {
    critters: { size: 0.85, height: 0.42 }, table: { size: 1.15, height: 0.57 }, heap: { size: 1.1, height: 0.5 },
    smell: { size: 0.5, height: 1.75 }, music: { size: 0.5, height: 1.9 },
};

export const placeOfProp = (kind) => PLACES[kind];

/** The kinds of things this environment has standing about. */
export const propsOf = (env) => [
    ...Object.keys(NOTHING).filter((kind) => env[kind] !== NOTHING[kind]),
    ...(env.order > 0 ? ['heap'] : []),
];

export const drawProp = (env, kind) => {
    const pen = canvasPen();
    drawings[kind](pen, env, paletteOf(env));
    return pen.canvas;
};

export const propKey = (env) => [env.critters, env.table, env.smell, env.music, env.order, env.gravity].join();
