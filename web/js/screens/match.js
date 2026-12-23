// A match: two sides, one environment, five cards in hand.
import { el } from '../dom.js';
import { archetypeName, card as findCard, describeValue, dimension, dimensions, limit } from '../content.js';
import { drawCard } from '../card.js';
import { coachNote, lessonOutcome } from '../coach.js';
import { meter, needChips } from '../meter.js';

const MIN_CHAIN = 2;

const needIn = (point, id) => point.find((need) => need.dimension === id);

/**
 * The value a card alone would leave behind, before effects. A card that can
 * go either way is shown going toward home, or not at all if you don't mind.
 */
const previewMove = (env, cardId, myPoint) => {
    const { dimension: id, move } = findCard(cardId);
    const target = needIn(myPoint, id)?.value;
    const from = env[id];
    if (from === target) return { id, value: from };
    if (move.kind === 'set') return { id, value: move.state };
    if (move.kind === 'either' && target === undefined) return null;
    const delta = move.kind === 'either' ? move.amount * Math.sign(target - from) : move.amount;
    const to = Math.max(-limit(), Math.min(limit(), from + delta));
    const isPassing = typeof target === 'number' && (target - from) * (target - to) < 0;
    return { id, value: isPassing ? target : to };
};

const sidePanel = (side, env, className, title) => {
    const progress = side.start_distance === 0 ? 1 : 1 - side.distance / side.start_distance;
    const bar = el('span', { class: 'side-fill' });
    bar.style.width = `${Math.max(0, Math.min(1, progress)) * 100}%`;
    return el('div', { class: `side ${className}` },
        el('div', {}, el('span', { class: 'side-title' }, title), el('strong', {}, side.name),
            el('span', { class: 'side-kind' }, side.members.map(({ archetype }) => archetypeName(archetype)).join(' and '))),
        el('span', { class: 'side-distance' }, el('b', {}, side.distance), ' away'),
        el('span', { class: 'side-chips' }, needChips(side.point, env)),
        el('span', { class: 'side-bar', 'aria-hidden': 'true' }, bar));
};

const turnBanner = ({ turn, round, rounds, outcome }) => {
    const cards = turn.plays_left === 1 ? '1 card' : `${turn.plays_left} cards`;
    const text = turn.is_mine ? `Your turn: play ${cards}` : `${turn.name} is thinking…`;
    return el('div', { class: `turn${turn.is_mine ? ' is-mine' : ''}` },
        el('span', {}, `Round ${round} of ${rounds}`), el('strong', {}, outcome ? 'The match is over' : text),
        turn.is_mine && !outcome && turn.remaining_ms !== null && el('span', { class: 'turn-clock', 'data-clock': true }));
};

const targetsFor = (id, mine, theirs) => {
    const my = needIn(mine.point, id);
    const their = needIn(theirs.point, id);
    return [my && { className: 'is-mine', value: my.value, who: 'You want' },
        their && { className: 'is-rival', value: their.value, who: 'They want' }].filter(Boolean);
};

const meterGroup = (title, ids, { match, previousEnv, mine, theirs, preview }, key = null) => el('section', { class: `panel meters${key ? ' my-meters' : ''}` },
    el('h3', {}, title), key, ids.map((id) => meter(id, { value: match.env[id], previous: previousEnv?.[id],
        targets: targetsFor(id, mine, theirs), preview: preview?.id === id ? preview.value : undefined })));

const markerKey = (isCoop) => el('p', { class: 'key', 'aria-hidden': 'true' },
    el('span', { class: 'key-now' }), 'now', el('span', { class: 'key-target is-mine' }), isCoop ? 'you both want' : 'you want',
    el('span', { class: 'key-target is-rival' }), isCoop ? 'it wants' : 'they want');

const stepText = ({ cause, dimension: id, from, to, play_again: isAgain, card }) => {
    if (isAgain) return `${findCard(card).name}: play another card`;
    const { kind, label } = dimension(id);
    const change = kind === 'discrete' ? `${label}: ${describeValue(id, to)}` : describeValue(id, to);
    const outcome = from === to ? `${label} holds` : change;
    return cause === 'effect' ? `${findCard(card).name}: ${outcome}` : outcome;
};

const playEntry = (play, mySide, isFresh) => {
    const chain = play.steps.filter(({ cause }) => cause === 'effect').length;
    const verb = play.action === 'swap' ? 'swapped' : 'played';
    return el('li', { class: `play ${play.side === mySide ? 'is-mine' : 'is-rival'}${isFresh ? ' is-fresh' : ''}` },
        el('p', {}, el('strong', {}, play.by), ` ${verb} `, play.action === 'swap' ? 'a card' : el('em', {}, findCard(play.card).name),
            chain >= MIN_CHAIN && el('span', { class: 'chain' }, `${chain} effects!`)),
        play.steps.length > 0 && el('ul', {}, play.steps.map((step) => el('li', { class: step.cause === 'effect' ? 'is-effect' : '' }, stepText(step)))));
};

/** Everything the last player did in their turn, in the order they did it. */
const lastTurn = ([latest, ...earlier]) => {
    if (!latest) return [];
    const others = earlier.findIndex(({ by, round }) => by !== latest.by || round !== latest.round);
    return [latest, ...earlier.slice(0, others === -1 ? earlier.length : others)].reverse();
};

const tableSection = ({ table, my_side: mySide }) => {
    const row = (entry) => el('li', { class: `lying${entry.is_ready ? ' is-ready' : ''}` },
        el('strong', {}, findCard(entry.card).name), el('span', {}, entry.text));
    const group = (title, entries, className) => entries.length > 0 && [el('h4', { class: className }, title), el('ul', { class: 'table' }, entries.map(row))];
    return el('section', { class: 'panel table-panel' }, el('h3', {}, 'Effects on the table'),
        table.length === 0 && el('p', { class: 'hint' }, 'Effects stay here once played. Each one goes off on its owner’s turns while its condition holds.'),
        group('Yours', table.filter(({ side }) => side === mySide), 'is-mine'),
        group('Theirs', table.filter(({ side }) => side !== mySide), 'is-rival'));
};

const actionBar = (match, selected, { onPlay, onSwap }) => {
    if (!match.turn.is_mine) return el('p', { class: 'hint hand-hint' }, 'You can look through your hand while you wait.');
    if (!selected) return el('p', { class: 'hint hand-hint' }, 'Choose a card.');
    const { dimension: id, move } = findCard(selected);
    const { positive, negative } = dimension(id);
    const push = (direction, pole) => el('button', { type: 'button', class: 'button button-main', 'data-way': direction, onclick: () => onPlay(selected, direction) }, `${pole} +${move.amount}`);
    return el('div', { class: 'hand-actions' },
        move.kind === 'either' ? [push('up', positive), push('down', negative)]
            : el('button', { type: 'button', class: 'button button-main', 'data-way': 'none', onclick: () => onPlay(selected, 'none') }, 'Play this card'),
        el('button', { type: 'button', class: 'button button-quiet', 'data-way': 'swap', onclick: () => onSwap(selected) }, 'Swap it for another'));
};

const OUTCOMES = {
    contest: { won: 'You win', lost: 'You lose' },
    cooperate: { won: 'Harmony', lost: 'It came apart' },
};

const outcomeStory = ({ mode, place, outcome }, hasWon) => {
    const us = mode === 'contest' ? 'you' : 'the two of you';
    const winner = hasWon ? us : 'the other side';
    const story = {
        reached: hasWon ? `${place} reached the exact point you were building toward.` : `${place} landed exactly where the other side wanted it.`,
        closest: `After the last round, ${place} was closest to what ${winner} needed.`,
        conceded: hasWon ? 'The other side gave up the match.' : 'You gave up the match.',
        balanced: `After the last round, ${place} was just as close to both sides.`,
    };
    return story[outcome.reason];
};

const outcomeDialog = (match, mine, theirs, onLeave) => {
    const { outcome, mode, my_side: mySide } = match;
    const hasWon = outcome.winner === mySide;
    const verdict = outcome.winner === null ? 'Balanced' : OUTCOMES[mode][hasWon ? 'won' : 'lost'];
    return el('div', { class: 'veil' }, el('div', { class: 'dialog', role: 'dialog', 'aria-modal': 'true', 'aria-labelledby': 'outcome-title' },
        el('h2', { id: 'outcome-title' }, verdict), el('p', {}, outcomeStory(match, hasWon)),
        el('p', { class: 'final-score' }, el('b', { class: 'is-mine' }, mine.distance), ' away from yours, ', el('b', { class: 'is-rival' }, theirs.distance), ' away from theirs'),
        outcome.winner !== null && el('p', { class: 'hint' }, `${match.place} has moved a little closer to what ${hasWon ? 'you need' : 'they need'}.`),
        el('div', { class: 'dialog-actions' }, el('button', { type: 'button', class: 'button button-main', onclick: onLeave }, 'Back to the dungeon'))));
};

export const matchScreen = (match, { selected, previousEnv, openSections, view, coach }, actions) => {
    const mine = match.sides[match.my_side - 1];
    const theirs = match.sides[2 - match.my_side];
    const myIds = mine.point.map(({ dimension: id }) => id);
    const theirIds = theirs.point.map(({ dimension: id }) => id).filter((id) => !myIds.includes(id));
    const shown = selected && previewMove(match.env, selected, mine.point);
    const context = { match, previousEnv, mine, theirs, preview: shown };
    const rest = dimensions().map(({ id }) => id).filter((id) => !myIds.includes(id) && !theirIds.includes(id));
    const latest = lastTurn(match.plays);
    const earlier = match.plays.slice(latest.length);
    const isCoop = match.mode === 'cooperate';
    view.canvas.setAttribute('aria-label', `${theirs.name} stands before you in ${match.place}.`);
    return el('div', { class: 'match' },
        coach && !match.outcome && coachNote(coach, selected, actions),
        el('header', { class: 'match-head' },
            el('div', { class: 'match-scene' }, view.canvas, el('h1', {}, match.place)),
            turnBanner(match), sidePanel(mine, match.env, 'is-mine', isCoop ? 'Together' : 'You'), sidePanel(theirs, match.env, 'is-rival', isCoop ? 'Against' : 'Rival')),
        latest.length > 0 && el('ol', { class: 'latest', 'aria-live': 'polite' }, latest.map((play, index) => playEntry(play, match.my_side, previousEnv !== null && index === latest.length - 1))),
        el('div', { class: 'match-body' },
            meterGroup(isCoop ? 'Your shared point' : 'Your home point', myIds, context, markerKey(isCoop)),
            theirIds.length > 0 && meterGroup('Only they care about', theirIds, context),
            shown && !myIds.includes(shown.id) && !theirIds.includes(shown.id) && meterGroup('This card moves', [shown.id], context),
            tableSection(match),
            el('section', { class: 'panel' }, el('h3', {}, 'What happened before'),
                earlier.length === 0 ? el('p', { class: 'hint' }, 'Nothing yet.')
                    : el('ol', { class: 'plays' }, earlier.map((play) => playEntry(play, match.my_side, false)))),
            el('details', { class: 'panel', 'data-section': 'rest', open: openSections.has('rest') }, el('summary', {}, `The other ${rest.length} dimensions`),
                rest.map((id) => meter(id, { value: match.env[id], previous: previousEnv?.[id] }))),
            !match.outcome && !coach && el('button', { type: 'button', class: 'button button-quiet concede', onclick: actions.onConcede }, 'Concede the match')),
        el('footer', { class: 'hand' }, actionBar(match, selected, actions),
            el('div', { class: 'cards' }, match.hand.map((cardId, index) => drawCard(cardId, { isSelected: actions.isSelected(index),
                isDisabled: match.outcome !== null, onSelect: () => actions.onSelectCard(cardId, index) })))),
        match.outcome && (coach ? lessonOutcome(coach, actions) : outcomeDialog(match, mine, theirs, actions.onLeaveMatch)));
};
