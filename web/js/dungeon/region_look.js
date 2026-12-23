// The materials of one region: its walls, floors, ceiling and props, drawn
// from its environment.
import * as THREE from '../../vendor/three/three.module.min.js';
import { WALL_KINDS, drawCeiling, drawFloor, drawPost, drawWall, surfaceKey } from './surfaces.js';
import { drawProp, propKey, propsOf } from './props.js';
import { cutOutMaterial, textureOf } from './textures.js';

// Walls that run north to south are a little darker, so corners read.
const SIDE_SHADE = 0.82;
const POST_SHADE = 0.68;

const solid = (map, shade = 1) => new THREE.MeshBasicMaterial({ map, color: new THREE.Color(shade, shade, shade) });

const surfaceMaterials = (env) => {
    const materials = {
        floor: solid(textureOf(drawFloor(env, false))),
        wetFloor: solid(textureOf(drawFloor(env, true))),
        ceiling: solid(textureOf(drawCeiling(env))),
        post: solid(textureOf(drawPost(env)), POST_SHADE),
    };
    for (const kind of new Set(WALL_KINDS)) {
        const texture = textureOf(drawWall(env, kind));
        materials[`wall-${kind}-0`] = solid(texture);
        materials[`wall-${kind}-1`] = solid(texture, SIDE_SHADE);
    }
    return materials;
};

const release = (materials) => Object.values(materials).forEach((material) => {
    material.map.dispose();
    material.dispose();
});

/** Keeps the drawings of each region until its environment changes. */
export const createLooks = () => {
    const looks = new Map();
    return {
        of: (regionId, env) => {
            const key = `${surfaceKey(env)}|${propKey(env)}`;
            const known = looks.get(regionId);
            if (known?.key === key) return known;
            if (known) release({ ...known.surfaces, ...known.props });
            const props = Object.fromEntries(propsOf(env).map((kind) => [kind, cutOutMaterial(drawProp(env, kind))]));
            const look = { key, surfaces: surfaceMaterials(env), props };
            looks.set(regionId, look);
            return look;
        },
    };
};
