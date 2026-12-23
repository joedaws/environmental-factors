// Everything before the game itself: the title page and the opening scene.
import { runIntro } from './intro.js';
import { runTitle, titleScreen } from './title.js';

// Which part of the screen a key stands in for: starting, going on, skipping.
const KEYS = { Enter: '.button-start, .is-film', ' ': '.button-start, .is-film', ArrowRight: '.is-film', Escape: '.film-skip' };

const listenForKeys = (isOpen) => document.addEventListener('keydown', (event) => {
    // A focused button answers to Enter and the space bar by itself.
    const isHandled = event.target.closest?.('button') && event.key !== 'Escape';
    const stand = isOpen() && !isHandled && KEYS[event.key] && document.querySelector(KEYS[event.key]);
    if (!stand) return;
    event.preventDefault();
    stand.click();
});

/**
 * show(node, name) puts a screen up. onDone is called when the player goes on
 * to the game, or to making a character if they do not have one yet.
 */
export const createFront = (view, { show, onDone }) => {
    let player = null;
    let stop = null;

    const leave = () => {
        stop?.();
        stop = null;
    };
    const finish = () => {
        leave();
        onDone();
    };
    const watchIntro = () => {
        leave();
        // Somebody who already plays was only watching it again.
        stop = runIntro(view, { show: (node) => show(node, 'intro'), onEnd: player === null ? finish : openTitle });
    };
    const openTitle = () => {
        leave();
        show(titleScreen(view, player, { onPlay: finish, onWatchIntro: watchIntro }), 'title');
        stop = runTitle(view);
    };
    const isOpen = () => stop !== null;
    listenForKeys(isOpen);
    return {
        isOpen,
        /** name is null for somebody without a character. */
        open: (name) => {
            player = name;
            openTitle();
        },
        /** For somebody who was in the middle of something. */
        close: leave,
    };
};
