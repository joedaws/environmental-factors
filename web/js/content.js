// The catalog of dimensions, cards and archetypes, fetched once at startup.
import { contentAddress } from './server.js';

const indexById = (items) => new Map(items.map((item) => [item.id, item]));

let catalog = null;

export const loadContent = async () => {
    const response = await fetch(contentAddress());
    if (!response.ok) throw new Error(`Loading game content failed: HTTP ${response.status}`);
    const { limit, dimensions, cards, archetypes } = await response.json();
    catalog = {
        limit,
        dimensions,
        archetypes,
        dimensionById: indexById(dimensions),
        cardById: indexById(cards),
        archetypeById: indexById(archetypes),
    };
};

export const limit = () => catalog.limit;
export const dimensions = () => catalog.dimensions;
export const archetypes = () => catalog.archetypes;
export const dimension = (id) => catalog.dimensionById.get(id);
export const card = (id) => catalog.cardById.get(id);
export const archetypeName = (id) => catalog.archetypeById.get(id)?.name ?? 'A force of nature';

export const stateLabel = (dimensionId, stateId) =>
    dimension(dimensionId).states.find(({ id }) => id === stateId).label;

/** "Bright 3", "Dark 2", "Neither bright nor dark" or "Pines". */
export const describeValue = (dimensionId, value) => {
    const { kind, positive, negative } = dimension(dimensionId);
    if (kind === 'discrete') return stateLabel(dimensionId, value);
    if (value === 0) return `Neither ${positive.toLowerCase()} nor ${negative.toLowerCase()}`;
    return value > 0 ? `${positive} ${value}` : `${negative} ${-value}`;
};

/** "Bright +3", "Bright or dark +2" or "Pines". */
export const describeMove = (dimensionId, move) => {
    const { positive, negative } = dimension(dimensionId);
    if (move.kind === 'set') return stateLabel(dimensionId, move.state);
    if (move.kind === 'either') return `${positive} or ${negative.toLowerCase()} +${move.amount}`;
    return `${move.amount > 0 ? positive : negative} +${Math.abs(move.amount)}`;
};

const DISCRETE_GAP = 3;

/** Mirrors ef_point:gap/2 on the server; used only for display. */
export const gap = (value, target) => {
    if (value === target) return 0;
    return typeof value === 'number' ? Math.abs(value - target) : DISCRETE_GAP;
};
