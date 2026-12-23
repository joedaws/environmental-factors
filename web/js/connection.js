// The WebSocket to the server. Reconnects by itself, waiting a little longer
// after each failure, and logs back in with the token kept in this browser.

const TOKEN_KEY = 'environmental-factors.token';
const FIRST_RETRY_MS = 500;
const LONGEST_RETRY_MS = 10000;
const PING_INTERVAL_MS = 25000;

const socketAddress = () => `${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/ws`;

export const connect = ({ onMessage, onStatus }) => {
    let socket = null;
    let retryDelay = FIRST_RETRY_MS;

    const send = (type, fields = {}) => {
        if (socket?.readyState !== WebSocket.OPEN) return false;
        socket.send(JSON.stringify({ type, ...fields }));
        return true;
    };

    const open = () => {
        socket = new WebSocket(socketAddress());
        socket.addEventListener('open', () => {
            retryDelay = FIRST_RETRY_MS;
            onStatus('open');
            const token = localStorage.getItem(TOKEN_KEY);
            send('hello', token ? { token } : {});
        });
        socket.addEventListener('message', ({ data }) => {
            const message = JSON.parse(data);
            if (message.type === 'token') localStorage.setItem(TOKEN_KEY, message.token);
            else if (message.type !== 'pong') onMessage(message);
        });
        socket.addEventListener('close', () => {
            onStatus('lost');
            setTimeout(open, retryDelay);
            retryDelay = Math.min(retryDelay * 2, LONGEST_RETRY_MS);
        });
    };

    setInterval(() => send('ping'), PING_INTERVAL_MS);
    open();
    return { send };
};
