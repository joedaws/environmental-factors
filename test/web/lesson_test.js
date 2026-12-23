import assert from 'node:assert/strict';
import { test } from 'node:test';
import { lessonLooks } from './catalog.js';
import { LOOKS, placeOf } from '../../web/js/coach.js';
import { endLesson, isAwaitedPick, newSession, takeLesson, takeMatch, toggleCard } from '../../web/js/session.js';

const [NORTH, EAST] = [0, 1];

test('everything the notes point at has a place on the screen', () => {
    assert.ok(lessonLooks.length > 40);
    lessonLooks.forEach((look) => assert.ok(look in LOOKS, look));
});

test('the way on is a turn until you face it', () => {
    const coach = { look: 'way', await: { kind: 'reach' } };
    assert.equal(placeOf(coach, { facing: NORTH }), '.pad-turn-right');
    assert.equal(placeOf(coach, { facing: EAST }), '.pad-forward');
});

test('the ring moves from the card to the button that uses it', () => {
    const swap = { look: 'card', await: { kind: 'swap', card: 'picket-fence' } };
    assert.equal(placeOf(swap, { selected: null }), '.card[data-card="picket-fence"]');
    assert.equal(placeOf(swap, { selected: 'raked-gravel' }), '.card[data-card="picket-fence"]');
    assert.equal(placeOf(swap, { selected: 'picket-fence' }), '.hand-actions [data-way="swap"]');
    const play = { look: 'card', await: { kind: 'play', card: 'dimmer-switch', direction: 'up' } };
    assert.equal(placeOf(play, { selected: 'dimmer-switch' }), '.hand-actions [data-way="up"]');
});

const matchWith = (fields) => ({ id: 'm', env: { light: 1 }, hand: ['a', 'b'], turn: { is_mine: true, remaining_ms: 500 }, ...fields });

test('a card stays picked up until it leaves the hand or the turn passes', () => {
    const session = newSession();
    assert.equal(takeMatch(session, matchWith(), 1000), true);
    assert.equal(session.turnEndsAt, 1500);
    toggleCard(session, 'b', 1);
    assert.equal(takeMatch(session, matchWith({ env: { light: 3 } }), 1000), false);
    assert.deepEqual([session.selectedCard, session.previousEnv], [{ id: 'b', index: 1 }, { light: 1 }]);
    takeMatch(session, matchWith({ hand: ['a', 'c'] }), 1000);
    assert.equal(session.selectedCard, null);
    toggleCard(session, 'a', 0);
    takeMatch(session, matchWith({ turn: { is_mine: false, remaining_ms: 0 } }), 1000);
    assert.equal(session.selectedCard, null);
});

test('the real dungeon is waiting when the lesson ends', () => {
    const session = newSession();
    session.world = 'the dungeon';
    const step = { world: 'practice', coach: { await: { kind: 'next' } } };
    assert.equal(takeLesson(session, step), true);
    assert.equal(takeLesson(session, step), false);
    assert.equal(session.world, 'practice');
    session.outside = 'the dungeon, later';
    assert.equal(endLesson(session), true);
    assert.deepEqual([session.world, session.coach, session.match], ['the dungeon, later', null, null]);
    assert.equal(endLesson(session), false);
});

test('only the card a note asks for counts as picked up', () => {
    const session = newSession();
    session.coach = { await: { kind: 'select', card: 'a' } };
    assert.equal(isAwaitedPick(session), false);
    toggleCard(session, 'b', 1);
    assert.equal(isAwaitedPick(session), false);
    toggleCard(session, 'a', 0);
    assert.equal(isAwaitedPick(session), true);
});
