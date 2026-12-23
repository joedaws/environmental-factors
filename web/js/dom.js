// Small helpers for building DOM and SVG nodes. Text always goes in as text
// nodes, so nothing a player types can turn into markup.

const SVG_NAMESPACE = 'http://www.w3.org/2000/svg';

const append = (node, children) => {
    for (const child of children.flat(Infinity)) {
        if (child === null || child === undefined || child === false) continue;
        node.append(child);
    }
    return node;
};

const setAttribute = (node, name, value) => {
    if (value === null || value === undefined || value === false) return;
    if (name.startsWith('on')) {
        node.addEventListener(name.slice(2), value);
        return;
    }
    node.setAttribute(name, value === true ? '' : value);
};

/** el('button', {class: 'x', onclick: fn}, 'Label') */
export const el = (tag, attributes = {}, ...children) => {
    const node = document.createElement(tag);
    for (const [name, value] of Object.entries(attributes)) setAttribute(node, name, value);
    return append(node, children);
};

export const svg = (tag, attributes = {}, ...children) => {
    const node = document.createElementNS(SVG_NAMESPACE, tag);
    for (const [name, value] of Object.entries(attributes)) setAttribute(node, name, value);
    return append(node, children);
};

export const prefersReducedMotion = () =>
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;
