// What drifts through the air around you: rain, snow, leaves and sparkles.
import * as THREE from '../../vendor/three/three.module.min.js';
import { sequence } from './random.js';
import { textureOf } from './textures.js';
import { SPARKLE, WEATHERS } from './weather_kinds.js';

const REACH = 4;
// Nothing falls right in front of your eyes.
const ELBOW_ROOM = 1.1;
const CEILING = 2.8;
const SWAY_WIDTH = 0.5;
const SPRITE_SIZE = 32;
const SPARKLES_PER_STEP = 9;

const mark = ({ d, fill, stroke }) => {
    const canvas = document.createElement('canvas');
    canvas.width = SPRITE_SIZE;
    canvas.height = SPRITE_SIZE;
    const pen = canvas.getContext('2d');
    const path = new Path2D(d);
    if (fill) {
        pen.fillStyle = fill;
        pen.fill(path);
    }
    if (stroke) {
        Object.assign(pen, { strokeStyle: stroke, lineWidth: 2 });
        pen.stroke(path);
    }
    return canvas;
};

const rainbowColors = (count) => Float32Array.from(Array.from({ length: count }, (_, i) =>
    new THREE.Color().setHSL(i / count, 0.85, 0.62).toArray()).flat());

const cloud = (kind, count) => {
    const random = sequence(count + 17);
    const geometry = new THREE.BufferGeometry();
    const places = new Float32Array(count * 3);
    for (let i = 0; i < count; i += 1) {
        const [angle, away] = [random() * Math.PI * 2, ELBOW_ROOM + random() * (REACH - ELBOW_ROOM)];
        places.set([Math.cos(angle) * away, random() * CEILING, Math.sin(angle) * away], i * 3);
    }
    geometry.setAttribute('position', new THREE.BufferAttribute(places, 3));
    if (kind.isRainbow) geometry.setAttribute('color', new THREE.BufferAttribute(rainbowColors(count), 3));
    const material = new THREE.PointsMaterial({ map: textureOf(mark(kind)), size: kind.size, transparent: true,
        depthWrite: false, vertexColors: Boolean(kind.isRainbow) });
    const points = new THREE.Points(geometry, material);
    points.frustumCulled = false;
    points.userData = { ...kind, homes: Float32Array.from({ length: count }, (_, i) => places[i * 3]) };
    return points;
};

const wrap = (value, size) => ((value % size) + size) % size;

const drift = (points, seconds, pace) => {
    const { fall, sway, homes } = points.userData;
    const places = points.geometry.getAttribute('position');
    for (let i = 0; i < places.count; i += 1) {
        places.setY(i, wrap(places.getY(i) - fall * pace * seconds, CEILING));
        places.setX(i, homes[i] + Math.sin(places.getY(i) * 2 + i) * sway * SWAY_WIDTH);
    }
    places.needsUpdate = true;
};

const discardCloud = (points) => {
    points.geometry.dispose();
    points.material.map.dispose();
    points.material.dispose();
    points.removeFromParent();
};

export const createWeather = (scene) => {
    let clouds = [];
    let key = null;
    let pace = 1;
    return {
        set: (env) => {
            const sparkles = Math.max(0, env.magic) * SPARKLES_PER_STEP;
            pace = 1 + env.pace * 0.12;
            const wanted = `${env.weather}|${sparkles}`;
            if (wanted === key) return;
            key = wanted;
            clouds.forEach(discardCloud);
            clouds = [cloud(WEATHERS[env.weather], WEATHERS[env.weather].count)];
            if (sparkles > 0) clouds.push(cloud(SPARKLE, sparkles));
            scene.add(...clouds);
        },
        move: (seconds, { x, z }) => clouds.forEach((points) => {
            drift(points, seconds, pace);
            points.position.set(x, 0, z);
        }),
    };
};
