// The people and creatures of the dungeon, as paper cut-outs. People share a
// body and differ in color, hat and what they carry; creatures are one-offs.
import { dimensionPath, statePath } from '../icons.js';

const WIDTH = 256;
const HEIGHT = 384;
const INK = '#1a2461';
const PAPER = '#fffcf2';
const CUTOUT_WIDTH = 22;

const HATS = {
    toque: ['M94 74c-24-6-20-40 6-36 4-24 52-24 56 0 26-4 30 30 6 36v18H94z', PAPER],
    hood: ['M80 128c-10-60 16-86 48-86s58 26 48 86c-8-34-22-48-48-48s-40 14-48 48z', '#8fb3dd'],
    witch: ['M62 92c40 12 92 12 132 0L156 78 138 14 100 78z', '#5b4a86'],
    spectacles: ['M88 104a14 14 0 1 0 28 0a14 14 0 1 0-28 0M140 104a14 14 0 1 0 28 0a14 14 0 1 0-28 0M116 102h24M84 76c10-26 78-26 88 0z', '#8a6a48'],
    jester: ['M84 88C64 40 48 40 36 60c26-34 60-30 92-2 32-28 66-32 92 2-12-20-28-20-48 28z', '#e8506a'],
    souwester: ['M66 96c36 10 88 10 124 0-10-6-22-10-26-20-6-34-66-34-72 0-4 10-16 14-26 20z', '#f2c230'],
    antennae: ['M108 66C104 40 92 30 76 30M148 66c4-26 16-36 32-36M86 84c14-22 70-22 84 0z', '#b3a48c'],
    tophat: ['M78 82h100v-9h-20V24H98v49H78z', '#4c5a78'],
    straw: ['M52 88c40 14 112 14 152 0-16-8-34-10-42-14-6-30-62-30-68 0-8 4-26 6-42 14z', '#e6c878'],
    towel: ['M86 86c-8-44 24-58 48-52 34-6 48 24 36 52-24-12-60-12-84 0zM100 48c18 8 42 6 58-4', '#f4e9f2'],
    leaves: ['M128 78c-30 0-46-14-48-36 24-2 42 10 48 36zM128 78c0-30 14-46 40-48 2 26-14 44-40 48zM92 88c14-14 58-14 72 0z', '#79b069'],
    none: ['M88 88c8-22 72-22 80 0', null],
};

const person = ({ robe, trim, hat, icon, skin = '#f3d9bd' }) => [
    ['M94 160C68 200 52 290 46 362h164c-6-72-22-162-48-202-20 12-48 12-68 0z', robe],
    ['M60 300c40 14 96 14 136 0', null],
    ['M88 178C62 200 52 232 60 262l22-6c-2-22 6-42 20-56z', robe],
    ['M168 178c26 22 36 54 28 84l-22-6c2-22-6-42-20-56z', robe],
    ['M80 116a48 50 0 1 0 96 0a48 50 0 1 0-96 0', skin],
    ['M110 118v2M146 118v2', null, 7],
    ['M114 142c8 7 20 7 28 0', null],
    HATS[hat],
    ['M98 366v10M158 366v10', null, 8],
    ['M88 262a40 40 0 1 0 80 0a40 40 0 1 0-80 0', trim],
    { icon, x: 128, y: 262, size: 54 },
];

const PEOPLE = {
    hearthkeeper: { robe: '#d9694a', trim: '#ffe3b3', hat: 'toque', icon: statePath('fireplace') },
    frost_hermit: { robe: '#6d94c9', trim: '#e6f1ff', hat: 'hood', icon: statePath('snowfall') },
    bog_witch: { robe: '#5f8a56', trim: '#dcefc9', hat: 'witch', icon: statePath('frogs'), skin: '#cfe0b0' },
    archivist: { robe: '#8d6a4a', trim: '#f3e6cd', hat: 'spectacles', icon: statePath('books') },
    carnival_kid: { robe: '#eaa52f', trim: '#fff0c2', hat: 'jester', icon: statePath('drums') },
    lighthouse_keeper: { robe: '#e0b02c', trim: '#dff0fb', hat: 'souwester', icon: statePath('ocean') },
    moth_scholar: { robe: '#8a7f9e', trim: '#efe7f7', hat: 'antennae', icon: statePath('moths') },
    clockmaker: { robe: '#5f7296', trim: '#f0e2bd', hat: 'tophat', icon: statePath('clocks') },
    goatherd: { robe: '#a99a5a', trim: '#f7efcf', hat: 'straw', icon: statePath('goats') },
    spa_owner: { robe: '#e3b7cf', trim: '#e0f5f3', hat: 'towel', icon: statePath('hot_spring') },
    night_gardener: { robe: '#3f6b66', trim: '#d5e8f5', hat: 'leaves', icon: statePath('moonlight') },
    minimalist: { robe: '#c9c9cf', trim: '#ffffff', hat: 'none', icon: statePath('neutral') },
    baron: { robe: '#7fc4c9', trim: '#fff2cf', hat: 'towel', icon: dimensionPath('luxury') },
    gardener: { robe: '#7a5a3f', trim: '#dff0c9', hat: 'leaves', icon: dimensionPath('growth') },
    parade: { robe: '#c9385a', trim: '#ffe08a', hat: 'tophat', icon: dimensionPath('music') },
};

const CREATURES = {
    ghost: [
        ['M58 360C40 220 48 70 128 70s88 150 70 290c-14-20-26-20-36 0-10-20-22-20-34 0-12-20-24-20-34 0-12-20-24-20-36 0z', '#eef1fb'],
        ['M104 150v14M152 150v14', null, 10], ['M112 200c10 10 22 10 32 0', null],
        ['M70 240c40 30 76 30 116 0l8 40c-40 26-92 26-132 0z', '#d9694a'], ['M96 262l64 4M94 280h68', null],
    ],
    goat: [
        ['M70 372V280c-20-60 10-100 58-100s78 40 58 100v92h-24v-60H94v60z', '#f5efe0'],
        ['M84 132C40 116 44 60 84 48c-10 30 6 50 26 62zM172 132c44-16 40-72 0-84 10 30-6 50-26 62z', '#cdbb94'],
        ['M82 130c0 80 14 120 46 120s46-40 46-120c-12-36-80-36-92 0z', '#fffaf0'],
        ['M80 142c-26-6-42 0-50 16 20 12 40 8 54-2zM176 142c26-6 42 0 50 16-20 12-40 8-54-2z', '#e8d9bd'],
        ['M98 152h20M138 152h20', null, 9], ['M118 214h20M128 214v14', null], ['M114 250l14 40 14-40z', '#cdbb94'],
        ['M150 226l50-10M200 200v32h-22', '#c98d4f'],
    ],
    clock: [
        ['M64 372V120L128 50l64 70v252z', '#a8703f'], ['M56 372h144v-20H56z', '#8a5a30'],
        ['M82 150a46 46 0 1 0 92 0a46 46 0 1 0-92 0', '#fff6dc'], ['M128 150v-28M128 150l22 12', null, 6],
        ['M106 136l12 6M150 136l-12 6M112 178c10-8 22-8 32 0', null, 4], ['M90 222h76v106H90z', '#5f3d22'],
        ['M128 222v66M112 296a16 16 0 1 0 32 0a16 16 0 1 0-32 0', '#f3c94e'],
    ],
    moths: [[128, 96, 1.25], [74, 184, 1], [184, 176, 1.05], [126, 262, 1.15], [66, 320, .8], [192, 312, .9]].flatMap(([x, y, s]) => [
        [`M${x} ${y}c${-20 * s} ${-44 * s} ${-60 * s} ${-36 * s} ${-54 * s} ${-6 * s}c${4 * s} ${26 * s} ${32 * s} ${26 * s} ${54 * s} ${6 * s}zM${x} ${y}c${20 * s} ${-44 * s} ${60 * s} ${-36 * s} ${54 * s} ${-6 * s}c${-4 * s} ${26 * s} ${-32 * s} ${26 * s} ${-54 * s} ${6 * s}z`, '#d9c9a3'],
        [`M${x} ${y - 14 * s}v${34 * s}M${x} ${y - 14 * s}l${-8 * s} ${-16 * s}M${x} ${y - 14 * s}l${8 * s} ${-16 * s}`, null, 7],
    ]),
    draft: [
        ['M30 120c60-50 120 30 180-20 20 40-40 60-70 50 50 0 70 40 40 66-50-20-90 20-130-6 40-4 60-20 50-36-30-14-60-14-70-54z', '#d6e8f6'],
        ['M40 250c50-30 100 20 160-10 10 40-50 60-90 46-20 30-60 20-70-36z', '#d6e8f6'], ['M50 340c40-20 90 10 140-10', null, 6],
        ['M108 118v14M146 116v14', null, 10], ['M114 150a13 13 0 1 0 26 0a13 13 0 1 0-26 0', '#1a2461'],
    ],
    cold_spot: [
        ['M128 40l26 60 62-20-24 60 52 40-60 24 10 64-56-26-20 70-24-68-58 22 14-62-52-26 56-34-20-62 62 20z', '#cfe4fa'],
        ['M100 170l20 8M156 170l-20 8', null, 6], ['M108 184v8M148 184v8', null, 9], ['M108 220c12-10 28-10 40 0', null, 5],
        ['M60 340c30-12 100-12 136 0-30 14-106 14-136 0z', '#e9f4ff'],
    ],
    unravelling: [
        ['M128 30c70 0 90 60 60 100 50 10 50 80 0 90 30 50-10 110-60 100-50 10-90-50-60-100-50-10-50-80 0-90-30-40-10-100 60-100z', '#3a2f52'],
        ['M70 80c60 40 120-20 120 50s-140 20-130 90 150-10 130 80M90 300c30-60 60 20 80-40', null, 5, '#bd2c43'],
        ['M94 140a18 22 0 1 0 36 0a18 22 0 1 0-36 0M140 130a14 18 0 1 0 28 0a14 18 0 1 0-28 0', PAPER], ['M112 142v6M154 132v6', null, 11],
        ['M96 200l14 12 14-14 14 14 14-14 14 12', null, 5, PAPER], ['M66 330c-20 20-30 30-26 44M120 322c-4 24 6 34-4 54M180 326c20 16 14 30 30 46', null, 5, '#bd2c43'],
    ],
};

const partsOf = (look) => CREATURES[look] ?? person(PEOPLE[look]);

const pathOf = (part) => new Path2D(Array.isArray(part) ? part[0] : '');

export const FIGURE_RATIO = WIDTH / HEIGHT;

export const isKnownLook = (look) => look in CREATURES || look in PEOPLE;

export const drawFigure = (look) => {
    const canvas = document.createElement('canvas');
    canvas.width = WIDTH;
    canvas.height = HEIGHT;
    const pen = canvas.getContext('2d');
    pen.lineJoin = 'round';
    pen.lineCap = 'round';
    const parts = partsOf(look);
    // The white edge first, as if cut out of a sheet of paper.
    pen.strokeStyle = PAPER;
    pen.lineWidth = CUTOUT_WIDTH;
    parts.forEach((part) => pen.stroke(pathOf(part)));
    for (const part of parts) {
        if (Array.isArray(part)) {
            const [d, fill, weight = 4, stroke = INK] = part;
            const path = new Path2D(d);
            Object.assign(pen, { strokeStyle: stroke, lineWidth: weight, fillStyle: fill });
            if (fill) pen.fill(path);
            pen.stroke(path);
        } else {
            pen.save();
            pen.translate(part.x - part.size / 2, part.y - part.size / 2);
            pen.scale(part.size / 24, part.size / 24);
            Object.assign(pen, { strokeStyle: INK, lineWidth: 1.7 });
            pen.stroke(new Path2D(part.icon));
            pen.restore();
        }
    }
    return canvas;
};
