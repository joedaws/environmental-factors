// The people and creatures you can see. Those down the corridor have a name
// tag; whoever you are dealing with is named on the screen itself.
import * as THREE from '../../vendor/three/three.module.min.js';
import { FIGURE_RATIO, drawFigure } from './figures.js';
import { cutOutMaterial, textureOf } from './textures.js';

const FIGURE_HEIGHT = 1.75;
const TAG_HEIGHT = 0.22;
const TAG_PIXELS = 64;
const TAG_FONT = "44px 'Patrick Hand', cursive";
const TAG_COLORS = { player: '#bd2c43', npc: '#2a3a9c' };
const CATCH_UP_PER_SECOND = 5;
const BOB = 0.025;

const drawTag = (text, color) => {
    const canvas = document.createElement('canvas');
    const pen = canvas.getContext('2d');
    pen.font = TAG_FONT;
    canvas.width = Math.ceil(pen.measureText(text).width) + 36;
    canvas.height = TAG_PIXELS;
    pen.fillStyle = '#fffcf2';
    pen.strokeStyle = color;
    pen.lineWidth = 4;
    pen.beginPath();
    pen.roundRect(3, 3, canvas.width - 6, TAG_PIXELS - 6, 16);
    pen.fill();
    pen.stroke();
    Object.assign(pen, { font: TAG_FONT, fillStyle: color, textBaseline: 'middle', textAlign: 'center' });
    pen.fillText(text, canvas.width / 2, TAG_PIXELS / 2 + 2);
    return canvas;
};

const tagText = ({ name, is_busy: isBusy }) => (isBusy ? `${name} (in a match)` : name);

const createTag = (person) => {
    const canvas = drawTag(tagText(person), TAG_COLORS[person.kind]);
    const tag = new THREE.Sprite(new THREE.SpriteMaterial({ map: textureOf(canvas), transparent: true, fog: false }));
    tag.scale.set((TAG_HEIGHT * canvas.width) / TAG_PIXELS, TAG_HEIGHT, 1);
    tag.position.y = FIGURE_HEIGHT + TAG_HEIGHT * 0.7;
    return tag;
};

const createFigure = (person) => {
    const group = new THREE.Group();
    const body = new THREE.Sprite(cutOutMaterial(drawFigure(person.look)));
    body.scale.set(FIGURE_HEIGHT * FIGURE_RATIO, FIGURE_HEIGHT, 1);
    body.position.y = FIGURE_HEIGHT / 2;
    group.add(body);
    if (person.is_tagged) group.add(createTag(person));
    group.position.set(person.x, 0, person.z);
    group.userData = { body, phase: person.name.length };
    return group;
};

const discardFigure = (group) => {
    group.children.forEach(({ material }) => {
        material.map.dispose();
        material.dispose();
    });
    group.removeFromParent();
};

const figureKey = (person) => `${person.id}|${person.look}|${person.is_tagged ? tagText(person) : ''}`;

export const createCast = (scene) => {
    const figures = new Map();
    let elapsed = 0;
    return {
        set: (people) => {
            const wanted = new Set(people.map(figureKey));
            for (const [key, { group }] of figures) {
                if (wanted.has(key)) continue;
                discardFigure(group);
                figures.delete(key);
            }
            for (const person of people) {
                const key = figureKey(person);
                if (!figures.has(key)) {
                    const group = createFigure(person);
                    scene.add(group);
                    figures.set(key, { group });
                }
                figures.get(key).target = { x: person.x, z: person.z };
            }
        },
        move: (seconds) => {
            elapsed += seconds;
            const share = Math.min(1, seconds * CATCH_UP_PER_SECOND);
            for (const { group, target } of figures.values()) {
                group.position.x += (target.x - group.position.x) * share;
                group.position.z += (target.z - group.position.z) * share;
                group.userData.body.position.y = FIGURE_HEIGHT / 2 + (1 + Math.sin(elapsed * 2 + group.userData.phase)) * BOB;
            }
        },
    };
};
