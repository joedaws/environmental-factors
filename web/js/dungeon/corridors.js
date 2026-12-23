// Builds the walls, floors, ceilings and doorways of the cells around you.
import * as THREE from '../../vendor/three/three.module.min.js';
import { HEADINGS, STEPS, ahead, isOpen, regionKey, regionOf, yawOf } from './headings.js';
import { CELL, centerOf } from './placing.js';
import { sequence } from './random.js';
import { WALL_KINDS } from './surfaces.js';
import { placeOfProp } from './props.js';

export const WALL_HEIGHT = 2.9;

const DRAWN_WITHIN = 7;
const POST_WIDTH = 0.26;
const LINTEL_HEIGHT = 0.42;
const PROP_CHANCE = 0.4;
const PROP_CHANCE_PER_CLUTTER = 0.09;
const PROP_CORNER = CELL * 0.33;
const FLOAT_PER_STEP = 0.12;
const WET_FLOOR_CHANCE = 0.4;

const SHAPES = {
    wall: new THREE.PlaneGeometry(CELL, WALL_HEIGHT),
    slab: new THREE.PlaneGeometry(CELL, CELL),
    post: new THREE.BoxGeometry(POST_WIDTH, WALL_HEIGHT, POST_WIDTH),
    lintel: new THREE.BoxGeometry(CELL, LINTEL_HEIGHT, POST_WIDTH),
};

const cellSeed = ({ x, y }) => 1 + x * 37 + y * 1009;

const matrix = (x, y, z, turnX = 0, turnY = 0) => new THREE.Matrix4()
    .makeRotationFromEuler(new THREE.Euler(turnX, turnY, 0, 'YXZ')).setPosition(x, y, z);

const sideMatrix = (center, facing, height) => {
    const [dx, dy] = STEPS[facing];
    return matrix(center.x + (dx * CELL) / 2, height, center.z + (dy * CELL) / 2, 0, yawOf(facing));
};

/** Collects matrices by what they look like, for one draw call per look. */
const createBatches = () => {
    const batches = new Map();
    return {
        add: (shape, material, placed) => {
            const key = `${shape}|${material.uuid}`;
            if (!batches.has(key)) batches.set(key, { shape, material, placements: [] });
            batches.get(key).placements.push(placed);
        },
        meshes: () => [...batches.values()].map(({ shape, material, placements }) => {
            const mesh = new THREE.InstancedMesh(SHAPES[shape], material, placements.length);
            placements.forEach((placed, i) => mesh.setMatrixAt(i, placed));
            // The cells drawn are already the near ones.
            mesh.frustumCulled = false;
            return mesh;
        }),
    };
};

const addSides = (batches, cell, mask, look, span) => {
    const center = centerOf(cell);
    const here = regionKey(regionOf(cell, span));
    HEADINGS.forEach((_, facing) => {
        if (!isOpen(mask, facing)) {
            const kind = WALL_KINDS[(cell.x * 3 + cell.y * 5 + facing * 7) % WALL_KINDS.length];
            batches.add('wall', look.surfaces[`wall-${kind}-${facing % 2}`], sideMatrix(center, facing, WALL_HEIGHT / 2));
        } else if (regionKey(regionOf(ahead(cell, facing), span)) !== here) {
            batches.add('lintel', look.surfaces.post, sideMatrix(center, facing, WALL_HEIGHT - LINTEL_HEIGHT / 2));
        }
    });
};

const addSlabs = (batches, cell, look) => {
    const { x, z } = centerOf(cell);
    const isWet = sequence(cellSeed(cell) + 5)() < WET_FLOOR_CHANCE;
    batches.add('slab', look.surfaces[isWet ? 'wetFloor' : 'floor'], matrix(x, 0, z, -Math.PI / 2));
    batches.add('slab', look.surfaces.ceiling, matrix(x, WALL_HEIGHT, z, Math.PI / 2));
};

const addPosts = (batches, cell, look, taken) => {
    const { x, z } = centerOf(cell);
    for (const [dx, dz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) {
        const [px, pz] = [x + (dx * CELL) / 2, z + (dz * CELL) / 2];
        const key = `${px},${pz}`;
        if (taken.has(key)) continue;
        taken.add(key);
        batches.add('post', look.surfaces.post, matrix(px, WALL_HEIGHT / 2, pz));
    }
};

const propIn = (cell, env, look) => {
    const kinds = Object.keys(look.props);
    const random = sequence(cellSeed(cell));
    if (kinds.length === 0 || random() > PROP_CHANCE + env.order * PROP_CHANCE_PER_CLUTTER) return null;
    const kind = kinds[Math.floor(random() * kinds.length)];
    const { size, height } = placeOfProp(kind);
    const { x, z } = centerOf(cell);
    const sprite = new THREE.Sprite(look.props[kind]);
    sprite.scale.set(size, size, 1);
    const lift = Math.max(0, -env.gravity) * FLOAT_PER_STEP;
    sprite.position.set(x + (random() < 0.5 ? -1 : 1) * PROP_CORNER, height + lift, z + (random() < 0.5 ? -1 : 1) * PROP_CORNER);
    return sprite;
};

const isNear = (a, b) => Math.abs(a.x - b.x) + Math.abs(a.y - b.y) <= DRAWN_WITHIN;

/** Returns { walls, props }: walls stretch with the ceiling, props do not. */
export const buildCorridors = ({ cells, span, envOf, looks, from }) => {
    const batches = createBatches();
    const walls = new THREE.Group();
    const props = new THREE.Group();
    const taken = new Set();
    for (const [x, y, mask] of cells) {
        const cell = { x, y };
        if (!isNear(cell, from)) continue;
        const region = regionKey(regionOf(cell, span));
        const env = envOf(region);
        const look = looks.of(region, env);
        addSlabs(batches, cell, look);
        addSides(batches, cell, mask, look, span);
        addPosts(batches, cell, look, taken);
        const prop = propIn(cell, env, look);
        if (prop) props.add(prop);
    }
    walls.add(...batches.meshes());
    return { walls, props };
};
