// Phrases used on more than one screen.
import { archetypeName } from './content.js';

export const away = (distance) => (distance === 0 ? 'Home' : `${distance} away`);

export const describePerson = ({ kind, archetype }) =>
    (kind === 'player' ? `${archetypeName(archetype)}, another player` : archetypeName(archetype));
