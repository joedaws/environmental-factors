// Short messages that go away by themselves.
import { el } from './dom.js';

const VISIBLE_MS = 5000;

export const notify = (text, className = '') => {
    const notice = el('p', { class: `notice ${className}` }, text);
    document.getElementById('notices').append(notice);
    setTimeout(() => notice.remove(), VISIBLE_MS);
};
