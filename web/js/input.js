// Keys and pointers that belong to the page as a whole.
const STRIDE_KEYS = {
    ArrowUp: 'forward', ArrowDown: 'back', ArrowLeft: 'turn-left', ArrowRight: 'turn-right',
    w: 'forward', s: 'back', a: 'left', d: 'right', q: 'turn-left', e: 'turn-right',
};

/** Calls onStride for walking keys, unless the reader is typing something. */
export const listenForWalking = (canWalk, onStride) => document.addEventListener('keydown', (event) => {
    const stride = STRIDE_KEYS[event.key];
    const isTyping = event.target.closest?.('input, select, textarea') || event.ctrlKey || event.metaKey || event.altKey;
    if (!stride || isTyping || !canWalk()) return;
    event.preventDefault();
    onStride(stride);
});

/**
 * Redrawing between a press and its release would swallow the tap, so updates
 * that arrive in between wait until the pointer is up.
 */
export const createPressGuard = (redraw) => {
    let isDown = false;
    let isWaiting = false;
    const release = () => setTimeout(() => {
        isDown = false;
        if (isWaiting) redraw();
    });
    document.addEventListener('pointerdown', () => { isDown = true; });
    document.addEventListener('pointerup', release);
    document.addEventListener('pointercancel', release);
    return {
        mustWait: () => {
            isWaiting = isDown;
            return isDown;
        },
    };
};
