// Stands in for the browser's canvas. It draws nothing, but refuses a path or
// a color that is not one, which is what a missing symbol turns into.
const refuse = (kind, value) => {
    if (typeof value !== 'string' || /undefined|NaN/.test(value)) throw new Error(`Not a ${kind}: ${value}`);
};

class Path {
    constructor(d) { refuse('path', d); }
}

const pen = () => new Proxy({}, {
    get: (known, name) => known[name] ?? (() => ({ width: 10, addColorStop: (_, color) => refuse('color', color) })),
    set: (known, name, value) => {
        if (name === 'strokeStyle' || (name === 'fillStyle' && value !== null && typeof value !== 'object')) refuse('color', value);
        known[name] = value;
        return true;
    },
});

export const layOutPaper = () => {
    globalThis.Path2D = Path;
    globalThis.document = { createElement: () => ({ getContext: pen }) };
};
