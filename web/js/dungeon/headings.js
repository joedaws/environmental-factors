// Directions in the dungeon. A facing is 0 north, 1 east, 2 south, 3 west.
// Openings of a cell add up 1, 2, 4 and 8 in the same order.
export const HEADINGS = ['north', 'east', 'south', 'west'];
export const STEPS = [[0, -1], [1, 0], [0, 1], [-1, 0]];

const FACINGS = HEADINGS.length;

export const turned = (facing, quarters) => (((facing + quarters) % FACINGS) + FACINGS) % FACINGS;

export const isOpen = (mask, facing) => (mask & (1 << facing)) !== 0;

export const ahead = ({ x, y }, facing) => ({ x: x + STEPS[facing][0], y: y + STEPS[facing][1] });

export const isSameCell = (a, b) => a.x === b.x && a.y === b.y;

export const maskAt = (cells, { x, y }) => cells.find(([cx, cy]) => cx === x && cy === y)?.[2] ?? 0;

/** Look down a corridor rather than at a wall when you first arrive. */
export const firstOpenFacing = (mask) => Math.max(0, HEADINGS.findIndex((_, facing) => isOpen(mask, facing)));

/** The facing that looks from one cell toward another, along the longer axis. */
export const facingToward = (from, to) => {
    const [dx, dy] = [to.x - from.x, to.y - from.y];
    if (Math.abs(dx) > Math.abs(dy)) return dx > 0 ? 1 : 3;
    return dy > 0 ? 2 : 0;
};

export const yawOf = (facing) => (-facing * Math.PI) / 2;

/** The turn from one angle to another that takes the short way round. */
export const shortestTurn = (from, to) => {
    const difference = (to - from) % (2 * Math.PI);
    if (difference > Math.PI) return difference - 2 * Math.PI;
    return difference < -Math.PI ? difference + 2 * Math.PI : difference;
};

export const regionOf = ({ x, y }, span) => ({ x: Math.floor(x / span), y: Math.floor(y / span) });

export const regionKey = ({ x, y }) => `${x},${y}`;
