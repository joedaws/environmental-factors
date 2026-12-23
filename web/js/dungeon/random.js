// Repeatable pseudo-random numbers, so a wall looks the same on every visit.
export const sequence = (seed) => {
    let state = (Math.abs(seed) * 7919 + 104729) % 2147483647;
    return () => {
        state = (state * 48271) % 2147483647;
        return state / 2147483647;
    };
};

export const seedFrom = (text) => [...text].reduce((sum, letter) => (sum * 31 + letter.charCodeAt(0)) % 1000003, 7);
