// The first-person view. There is one for the whole visit: its canvas moves
// from the exploring screen to the match screen and back.
import * as THREE from '../../vendor/three/three.module.min.js';
import { prefersReducedMotion } from '../dom.js';
import { createCast } from './cast.js';
import { buildCorridors } from './corridors.js';
import { regionKey, regionOf } from './headings.js';
import { paletteOf } from './palette.js';
import { createLooks } from './region_look.js';
import { propKey } from './props.js';
import { surfaceKey } from './surfaces.js';
import { createWalker } from './walker.js';
import { createWeather } from './weather.js';

const EYE_HEIGHT = 1.42;
// Your eyes are near the back of your cell, so a wall ahead is not in your face.
const STAND_BACK = 1.15;
const FIELD_OF_VIEW = 68;
const NARROW_FIELD_OF_VIEW = 78;
const NARROW_LIFTED_FIELD_OF_VIEW = 95;
const MAX_PIXEL_RATIO = 2;
const LIFT = 0.2;
const NARROW_LIFT = 0.3;
const FRAME_SECONDS = 1 / 40;
const LONGEST_FRAME_SECONDS = 0.1;
// How far you can see in clear air and in thick fog, in dungeon units.
const SIGHT = 15;
const SIGHT_PER_HAZE = -1.1;
const FOG_START = 0.12;
const HEIGHT_PER_SCALE = 0.07;
const LOWEST_CEILING = 0.72;

const ceilingFactor = (env) => Math.max(LOWEST_CEILING, 1 + env.scale * HEIGHT_PER_SCALE);

const createStage = (canvas) => {
    const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio, MAX_PIXEL_RATIO));
    const scene = new THREE.Scene();
    scene.background = new THREE.Color('#1a2461');
    scene.fog = new THREE.Fog('#1a2461', 1, SIGHT);
    const camera = new THREE.PerspectiveCamera(FIELD_OF_VIEW, 1, 0.05, 60);
    camera.rotation.order = 'YXZ';
    return { renderer, scene, camera };
};

/** Lifting moves the picture up, clear of what covers its lower part. */
const fitTo = ({ renderer, camera }, { width, height }, isLifted) => {
    if (width === 0 || height === 0) return;
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    const isNarrow = width < height;
    const narrowField = isLifted ? NARROW_LIFTED_FIELD_OF_VIEW : NARROW_FIELD_OF_VIEW;
    const lift = isNarrow ? NARROW_LIFT : LIFT;
    camera.fov = isNarrow ? narrowField : FIELD_OF_VIEW;
    camera.setViewOffset(width, height, 0, isLifted ? height * lift : 0, width, height);
};

const createDungeonView = (canvas) => {
    const stage = createStage(canvas);
    const { renderer, scene, camera } = stage;
    const walker = createWalker({ isStill: prefersReducedMotion });
    const weather = createWeather(scene);
    const cast = createCast(scene);
    const looks = createLooks();
    let built = { key: null, walls: null, props: null };
    let size = { width: 0, height: 0 };
    let isRaised = false;
    let last = 0;

    const rebuild = ({ cells, span, envOf, cell, envs }) => {
        const key = [cells.length, cell.x, cell.y, ...envs.map(({ id, env }) => `${id}:${surfaceKey(env)}:${propKey(env)}`)].join('|');
        if (key === built.key) return;
        const { walls, props } = buildCorridors({ cells, span, envOf, looks, from: cell });
        built.walls?.children.forEach((mesh) => mesh.dispose());
        built.walls?.removeFromParent();
        built.props?.removeFromParent();
        built = { key, walls, props };
        scene.add(walls, props);
    };

    const setAir = (env) => {
        const { distance } = paletteOf(env);
        scene.background.set(distance);
        scene.fog.color.set(distance);
        scene.fog.far = SIGHT + env.haze * SIGHT_PER_HAZE;
        scene.fog.near = scene.fog.far * FOG_START;
        built.walls.scale.y = ceilingFactor(env);
        weather.set(env);
    };

    const drawFrame = (now) => {
        const seconds = (now - last) / 1000;
        if (seconds < FRAME_SECONDS || !canvas.isConnected || !built.key) return;
        last = now;
        const passed = Math.min(seconds, LONGEST_FRAME_SECONDS);
        const at = walker.move(passed);
        const { yaw, bob } = walker.pose;
        camera.position.set(at.x + Math.sin(yaw) * STAND_BACK, EYE_HEIGHT + bob, at.z + Math.cos(yaw) * STAND_BACK);
        camera.rotation.y = yaw;
        cast.move(passed);
        weather.move(prefersReducedMotion() ? 0 : passed, camera.position);
        renderer.render(scene, camera);
    };

    new ResizeObserver(([{ contentRect }]) => {
        size = contentRect;
        fitTo(stage, size, isRaised);
        if (built.key) renderer.render(scene, camera);
    }).observe(canvas);
    renderer.setAnimationLoop(drawFrame);

    return {
        canvas,
        /** regions: [{x, y, env}], people: from placing.js, already placed.
         *  isLifted: something covers the bottom of the view.
         *  glide: {from, seconds}, to drift to the cell from another one. */
        show: ({ dungeon, regions, cell, facing, people, isLifted, glide = null }) => {
            const envs = regions.map(({ x, y, env }) => ({ id: regionKey({ x, y }), env }));
            const envOf = (id) => envs.find((region) => region.id === id).env;
            rebuild({ cells: dungeon.seen, span: dungeon.span, envOf, cell, envs });
            setAir(envOf(regionKey(regionOf(cell, dungeon.span))));
            walker.goTo(cell, facing, glide);
            cast.set(people);
            if (isRaised === isLifted) return;
            isRaised = isLifted;
            fitTo(stage, size, isRaised);
        },
        bumpInto: walker.bumpInto,
        isStepping: walker.isStepping,
    };
};

const createMissingView = () => {
    const canvas = document.createElement('p');
    canvas.className = 'no-view';
    canvas.textContent = 'This browser cannot draw the dungeon in 3D (WebGL is off). The map and the buttons still work.';
    return { canvas, show: () => {}, bumpInto: () => {}, isStepping: () => false };
};

export const createView = () => {
    const canvas = document.createElement('canvas');
    canvas.className = 'dungeon-canvas';
    canvas.setAttribute('role', 'img');
    try {
        return createDungeonView(canvas);
    } catch (error) {
        console.error('Could not start the 3D view:', error);
        return createMissingView();
    }
};
