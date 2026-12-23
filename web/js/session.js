// What this browser knows about the game, and how messages change it. In the
// practice rooms, world and match are the ones in there; outside is the real
// dungeon, which goes on in the meantime.

export const newSession = () => ({
    world: null, match: null, previousEnv: null, turnEndsAt: 0,
    page: null, selectedCard: null, openSections: new Set(),
    coach: null, outside: null,
});

export const clearSelection = (session) => { session.selectedCard = null; };

export const leaveMatch = (session) => {
    Object.assign(session, { match: null, previousEnv: null });
    clearSelection(session);
};

export const toggleCard = (session, id, index) => {
    const isSame = session.selectedCard?.index === index;
    Object.assign(session, { selectedCard: isSame ? null : { id, index }, previousEnv: null });
};

/** Returns whether this is a match the session did not know about yet. */
export const takeMatch = (session, match, now) => {
    const isNew = session.match?.id !== match.id;
    const previousEnv = isNew ? null : session.match.env;
    Object.assign(session, { match, previousEnv, turnEndsAt: now + match.turn.remaining_ms });
    const isStillHeld = match.hand[session.selectedCard?.index] === session.selectedCard?.id;
    if (isNew || !match.turn.is_mine || !isStillHeld) clearSelection(session);
    return isNew;
};

/** Returns whether the player has only now walked into the practice rooms. */
export const takeLesson = (session, { world, coach }) => {
    const isArriving = session.coach === null;
    if (isArriving) {
        leaveMatch(session);
        Object.assign(session, { outside: session.world, page: null });
    }
    Object.assign(session, { world, coach });
    return isArriving;
};

/** Returns false if there was no lesson to end. */
export const endLesson = (session) => {
    if (session.coach === null) return false;
    leaveMatch(session);
    Object.assign(session, { world: session.outside, outside: null, coach: null, page: null });
    return true;
};

/** The note asks for this card to be picked up, which only we can see happen. */
export const isAwaitedPick = ({ coach, selectedCard }) =>
    coach?.await.kind === 'select' && coach.await.card === selectedCard?.id;
