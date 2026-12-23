// Drawing replaces the whole screen, so what the reader was doing is noted
// first and put back afterwards.
const SCROLLERS = [['.cards', 'scrollLeft'], ['.page', 'scrollTop'], ['.encounter', 'scrollTop']];

const focusKey = (node) => `${node.tagName}|${node.getAttribute('aria-label') ?? node.textContent}`;

const rememberPlace = (container) => {
    const focused = container.contains(document.activeElement) ? focusKey(document.activeElement) : null;
    const page = window.scrollY;
    const scrolled = SCROLLERS.map(([selector, edge]) => [selector, edge, container.querySelector(selector)?.[edge] ?? 0]);
    return () => {
        window.scrollTo(0, page);
        for (const [selector, edge, amount] of scrolled) {
            const node = container.querySelector(selector);
            if (node) node[edge] = amount;
        }
        const candidates = [...container.querySelectorAll('button, summary')];
        candidates.find((node) => focusKey(node) === focused)?.focus({ preventScroll: true });
    };
};

const settle = (container, node, selector) => {
    // Something that was already open should not make its entrance again.
    if (container.querySelector(selector)) node.querySelector(selector)?.classList.add('is-settled');
};

const noteSections = (container, openSections) => {
    for (const section of container.querySelectorAll('details[data-section]')) {
        section.addEventListener('toggle', () => {
            openSections[section.open ? 'add' : 'delete'](section.dataset.section);
        });
    }
};

const focusDialog = (container) => {
    const dialog = container.querySelector('[role="dialog"]');
    if (dialog && !dialog.contains(document.activeElement)) dialog.querySelector('button')?.focus({ preventScroll: true });
};

/** isFresh: another page or screen, so start at its top. */
export const mount = (node, name, openSections, isFresh = false) => {
    const container = document.getElementById('screen');
    const isNewScreen = document.body.dataset.screen !== name;
    const returnToPlace = rememberPlace(container);
    ['.dialog', '.encounter', '.drawer.is-open'].forEach((selector) => settle(container, node, selector));
    container.replaceChildren(node);
    document.body.dataset.screen = name;
    if (isNewScreen) window.scrollTo(0, 0);
    else returnToPlace();
    if (isFresh) container.querySelector('.page')?.scrollTo(0, 0);
    noteSections(container, openSections);
    focusDialog(container);
};
