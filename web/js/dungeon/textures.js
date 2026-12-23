// Canvas drawings as three.js textures and materials.
import * as THREE from '../../vendor/three/three.module.min.js';

const ANISOTROPY = 4;

export const textureOf = (canvas) => {
    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.anisotropy = ANISOTROPY;
    return texture;
};

export const cutOutMaterial = (canvas) => new THREE.SpriteMaterial({ map: textureOf(canvas), transparent: true, alphaTest: 0.35 });
