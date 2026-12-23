// Walls, floors and ceilings, drawn in ink on a canvas. Each surface shows
// several dimensions of the environment: what it is made of, how old and
// overgrown it is, what hangs on it, and what gives off the light.
import { statePath } from '../icons.js';
import { paletteOf } from './palette.js';
import { sequence, seedFrom } from './random.js';

// Drawn on a 256 grid, with twice as many pixels to stay sharp up close.
const SIZE = 256;
const SHARPNESS = 2;
const INK = '#1a2461';
const PAPER = '#fffcf2';
const ICON_SIZE = 24;

const surface = (paint) => {
    const canvas = document.createElement('canvas');
    canvas.width = SIZE * SHARPNESS;
    canvas.height = SIZE * SHARPNESS;
    const pen = canvas.getContext('2d');
    pen.scale(SHARPNESS, SHARPNESS);
    pen.strokeStyle = INK;
    pen.lineWidth = 2.5;
    pen.lineCap = 'round';
    pen.lineJoin = 'round';
    paint(pen);
    return canvas;
};

const line = (pen, ...points) => {
    pen.beginPath();
    points.forEach(([x, y], i) => (i === 0 ? pen.moveTo(x, y) : pen.lineTo(x, y)));
    pen.stroke();
};

const shape = (pen, d, fill) => {
    const path = new Path2D(d);
    if (fill) {
        pen.fillStyle = fill;
        pen.fill(path);
    }
    pen.stroke(path);
};

const blob = (pen, x, y, width, height, fill) => {
    pen.beginPath();
    pen.ellipse(x, y, width, height, 0, 0, Math.PI * 2);
    pen.fillStyle = fill;
    pen.fill();
    pen.stroke();
};

const drawIcon = (pen, stateId, x, y, size, { fill = null, turn = 0, weight = 1.6 } = {}) => {
    pen.save();
    pen.translate(x, y);
    pen.rotate(turn);
    pen.scale(size / ICON_SIZE, size / ICON_SIZE);
    pen.translate(-ICON_SIZE / 2, -ICON_SIZE / 2);
    pen.lineWidth = weight;
    shape(pen, statePath(stateId), fill);
    pen.restore();
};

const rows = (count, draw) => Array.from({ length: count }, (_, i) => draw(i));

const WALLS = {
    wood: (pen, colors, random) => rows(6, (i) => {
        const x = i * 43;
        pen.fillStyle = i % 2 ? colors.wall : colors.wallDark;
        pen.fillRect(x, 0, 43, SIZE);
        line(pen, [x, 0], [x + random() * 3, SIZE]);
        pen.globalAlpha = 0.35;
        line(pen, [x + 14, random() * 90], [x + 12, 110 + random() * 60]);
        line(pen, [x + 29, 90 + random() * 60], [x + 30, 200 + random() * 50]);
        pen.globalAlpha = 1;
    }),
    stone: (pen, colors, random) => rows(4, (row) => {
        let x = row % 2 ? -34 : 0;
        while (x < SIZE) {
            const width = 52 + random() * 34;
            pen.fillStyle = random() < 0.4 ? colors.wallDark : colors.wall;
            pen.beginPath();
            pen.roundRect(x + 2, row * 64 + 2, width - 4, 60, 11);
            pen.fill();
            pen.stroke();
            x += width;
        }
    }),
    brick: (pen, colors, random) => rows(8, (row) => rows(5, (column) => {
        pen.fillStyle = random() < 0.35 ? colors.wallDark : colors.wall;
        const x = column * 64 - (row % 2) * 32;
        pen.fillRect(x, row * 32, 64, 32);
        pen.strokeRect(x, row * 32, 64, 32);
    })),
    glass: (pen, colors) => rows(2, (row) => rows(2, (column) => {
        const [x, y] = [column * 128, row * 128];
        pen.lineWidth = 7;
        pen.strokeRect(x, y, 128, 128);
        pen.lineWidth = 2;
        line(pen, [x + 22, y + 60], [x + 62, y + 20]);
        line(pen, [x + 30, y + 76], [x + 80, y + 26]);
        pen.fillStyle = colors.wallDark;
    })),
    cloth: (pen, colors) => rows(8, (i) => {
        const x = i * 32;
        pen.fillStyle = i % 2 ? colors.wallDark : colors.wall;
        pen.fillRect(x, 0, 32, SIZE);
        shape(pen, `M${x} 0C${x + 9} 80 ${x - 7} 170 ${x + 2} 256`);
        shape(pen, `M${x} 0q16 22 32 0`);
    }),
    metal: (pen, colors) => rows(2, (row) => rows(2, (column) => {
        const [x, y] = [column * 128, row * 128];
        pen.fillStyle = (row + column) % 2 ? colors.wallDark : colors.wall;
        pen.fillRect(x, y, 128, 128);
        pen.strokeRect(x, y, 128, 128);
        [[14, 14], [114, 14], [14, 114], [114, 114]].forEach(([dx, dy]) => blob(pen, x + dx, y + dy, 5, 5, colors.wall));
    })),
};

const FLOORS = {
    moss: (pen, colors, random) => rows(46, () => {
        const [x, y] = [random() * SIZE, random() * SIZE];
        shape(pen, `M${x} ${y}q3 -10 6 0m2 1q3 -8 6 0`);
    }),
    sand: (pen, colors, random) => {
        rows(5, (i) => shape(pen, `M0 ${26 + i * 52}q32 -16 64 0t64 0t64 0t64 0`));
        rows(60, () => blob(pen, random() * SIZE, random() * SIZE, 0.6, 0.6, INK));
    },
    floorboards: (pen, colors) => rows(6, (i) => {
        pen.fillStyle = i % 2 ? colors.floorDark : colors.floor;
        pen.fillRect(0, i * 43, SIZE, 43);
        line(pen, [0, i * 43], [SIZE, i * 43]);
        line(pen, [(i * 97) % SIZE, i * 43], [(i * 97) % SIZE, (i + 1) * 43]);
    }),
    cobblestone: (pen, colors, random) => rows(5, (row) => rows(6, (column) =>
        blob(pen, column * 51 + (row % 2) * 25, row * 51 + 25, 22 + random() * 4, 21, random() < 0.4 ? colors.floorDark : colors.floor))),
    carpet: (pen, colors) => {
        pen.fillStyle = colors.floorDark;
        [18, 60].forEach((inset) => pen.strokeRect(inset, inset, SIZE - 2 * inset, SIZE - 2 * inset));
        shape(pen, 'M128 76l52 52-52 52-52-52z', colors.floorDark);
        shape(pen, 'M128 104l24 24-24 24-24-24z', colors.floor);
    },
    puddles: (pen, colors, random) => rows(5, () => {
        const [x, y] = [40 + random() * 176, 30 + random() * 196];
        blob(pen, x, y, 26 + random() * 18, 11 + random() * 9, colors.water);
        line(pen, [x - 9, y], [x + 8, y]);
    }),
};

const crack = (pen, random) => {
    let [x, y] = [30 + random() * 196, 0];
    const points = [[x, y]];
    while (y < 110) {
        x += (random() - 0.5) * 34;
        y += 14 + random() * 16;
        points.push([x, y]);
    }
    line(pen, ...points);
};

const vine = (pen, colors, random) => {
    const x = random() * SIZE;
    const length = 90 + random() * 150;
    shape(pen, `M${x} 0q${(random() - 0.5) * 60} ${length / 2} ${(random() - 0.5) * 24} ${length}`);
    rows(Math.floor(length / 17), (i) => {
        const side = i % 2 ? 1 : -1;
        shape(pen, `M${x} ${i * 17 + 6}q${side * 14} -9 ${side * 20} 4q${side * -12} 9 ${side * -20} -4z`, colors.foliage);
    });
};

const age = (pen, env, random) => rows(Math.max(0, env.age), () => crack(pen, random));

const overgrow = (pen, env, colors, random) => rows(Math.max(0, env.growth) * 2, () => vine(pen, colors, random));

/** Something hung on the wall: straight in symmetrical places, askew in crooked ones. */
const hang = (pen, env, colors, random) => {
    const turn = env.symmetry < 0 ? (random() - 0.5) * env.symmetry * -0.14 : 0;
    pen.save();
    pen.translate(128, 112);
    pen.rotate(turn);
    pen.fillStyle = env.luxury > 0 ? '#f3c94e' : colors.wallDark;
    pen.fillRect(-58, -58, 116, 116);
    pen.strokeRect(-58, -58, 116, 116);
    pen.fillStyle = PAPER;
    pen.fillRect(-47, -47, 94, 94);
    pen.strokeRect(-47, -47, 94, 94);
    pen.restore();
    drawIcon(pen, env.decor, 128, 112, 78, { turn });
};

const shine = (pen, env, colors) => {
    const halo = pen.createRadialGradient(128, 104, 8, 128, 104, 122);
    halo.addColorStop(0, colors.glow);
    halo.addColorStop(1, 'transparent');
    pen.fillStyle = halo;
    pen.fillRect(0, 0, SIZE, SIZE);
    drawIcon(pen, env.glow, 128, 106, 96, { fill: colors.glow });
};

const WALL_EXTRAS = { plain: () => {}, decor: hang, glow: shine };

export const WALL_KINDS = ['plain', 'decor', 'plain', 'glow'];

export const drawWall = (env, kind) => surface((pen) => {
    const colors = paletteOf(env);
    const random = sequence(seedFrom(env.material + kind));
    pen.fillStyle = colors.wall;
    pen.fillRect(0, 0, SIZE, SIZE);
    WALLS[env.material](pen, colors, random);
    age(pen, env, random);
    overgrow(pen, env, colors, random);
    WALL_EXTRAS[kind](pen, env, colors, random);
});

/** Corner posts and lintels: bare, so nothing on them looks squashed. */
export const drawPost = (env) => surface((pen) => {
    const { wall, wallDark } = paletteOf(env);
    pen.fillStyle = wall;
    pen.fillRect(0, 0, SIZE, SIZE);
    pen.fillStyle = wallDark;
    pen.fillRect(0, SIZE * 0.92, SIZE, SIZE * 0.08);
    pen.lineWidth = 9;
    pen.strokeRect(0, 0, SIZE, SIZE);
});

/** A stream, pool or shoreline, for places that have one. */
const flood = (pen, env, colors) => {
    if (env.water === 'no_water') return;
    shape(pen, env.water === 'pond' || env.water === 'hot_spring' ? 'M46 128C40 70 200 60 212 122S60 206 46 128z'
        : 'M-5 92C60 70 110 130 170 100S240 96 261 104V176C200 160 150 200 100 172S30 166 -5 178z', colors.water);
    [[96, 126], [140, 142], [70, 150]].forEach(([x, y]) => shape(pen, `M${x} ${y}q8 -7 16 0t16 0`));
};

export const drawFloor = (env, isWet) => surface((pen) => {
    const colors = paletteOf(env);
    pen.fillStyle = colors.floor;
    pen.fillRect(0, 0, SIZE, SIZE);
    pen.lineWidth = 2;
    FLOORS[env.ground](pen, colors, sequence(seedFrom(env.ground)));
    if (isWet) flood(pen, env, colors);
});

const beams = (pen, colors) => [64, 192].forEach((y) => {
    pen.fillStyle = colors.wallDark;
    pen.fillRect(0, y - 14, SIZE, 28);
    line(pen, [0, y - 14], [SIZE, y - 14]);
    line(pen, [0, y + 14], [SIZE, y + 14]);
});

const starrySky = (pen, colors, random) => rows(26, () => {
    pen.fillStyle = '#fff6cf';
    pen.beginPath();
    pen.arc(random() * SIZE, random() * SIZE, 1 + random() * 2.2, 0, Math.PI * 2);
    pen.fill();
});

const cloudySky = (pen, colors, random) => rows(3, (i) => {
    const [x, y] = [30 + random() * 90, 50 + i * 80];
    shape(pen, `M${x} ${y}c-26 0-24-28 0-26 6-24 44-24 52-4 30-8 40 30 8 30z`, PAPER);
});

// Moonlit and skylit places are open to the sky; the others have a ceiling.
const CEILINGS = { moonlight: starrySky, skylight: cloudySky };

export const drawCeiling = (env) => surface((pen) => {
    const colors = paletteOf(env);
    pen.fillStyle = env.glow in CEILINGS ? colors.sky : colors.ceiling;
    pen.fillRect(0, 0, SIZE, SIZE);
    (CEILINGS[env.glow] ?? beams)(pen, colors, sequence(seedFrom(env.glow)));
});

/** Changes only when something visible in the surfaces does. */
export const surfaceKey = (env) => [env.material, env.ground, env.decor, env.glow, env.water, env.season, env.hour,
    env.light, env.temperature, env.vibrance, env.color, env.age, env.growth, env.symmetry, env.luxury].join();
