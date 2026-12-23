// Where the game server is: next to this page, unless the page says otherwise.

const serverOrigin = () => document.querySelector('meta[name="game-server"]')?.content || location.origin;

export const contentAddress = () => new URL('/api/content', serverOrigin()).href;

export const socketAddress = () => {
    const address = new URL('/ws', serverOrigin());
    address.protocol = address.protocol === 'https:' ? 'wss:' : 'ws:';
    return address.href;
};
