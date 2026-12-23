// Choosing who you are and what home means to you.
import { el } from '../dom.js';
import { archetypes, describeValue, dimension, dimensions, limit } from '../content.js';
import { dimensionIcon } from '../icons.js';

const MAX_NAME_LENGTH = 20;

const defaultValue = ({ kind, states }) => (kind === 'discrete' ? states[0].id : 0);

const dimensionOptions = (kind, selectedId, takenIds) => dimensions()
    .filter((candidate) => candidate.kind === kind)
    .map(({ id, label, positive, negative }) => el('option',
        { value: id, selected: id === selectedId, disabled: takenIds.includes(id) && id !== selectedId },
        kind === 'discrete' ? label : `${positive} or ${negative.toLowerCase()}`));

const valueControl = (need, onChange) => {
    const { kind, states, positive, negative, label } = dimension(need.dimension);
    if (kind === 'discrete') {
        return el('select', { 'aria-label': label, onchange: ({ target }) => onChange(target.value) },
            states.map(({ id, label: name }) => el('option', { value: id, selected: id === need.value }, name)));
    }
    // The first pole is on the left, as in the notebook, so the slider runs
    // from high to low.
    return el('span', { class: 'need-slider' }, el('span', {}, positive),
        el('input', { type: 'range', min: -limit(), max: limit(), step: 1, value: -need.value,
            'aria-label': label, 'aria-valuetext': describeValue(need.dimension, need.value),
            oninput: ({ target }) => onChange(-Number(target.value)) }),
        el('span', {}, negative));
};

const needRow = (need, needs, { onDimension, onValue }) => {
    const taken = needs.map(({ dimension: id }) => id);
    const reading = el('output', { class: 'need-reading' }, describeValue(need.dimension, need.value));
    return el('li', { class: 'need-row' },
        dimensionIcon(need.dimension),
        el('select', { class: 'need-dimension', 'aria-label': 'Dimension', onchange: ({ target }) => onDimension(target.value) },
            el('optgroup', { label: 'Scales' }, dimensionOptions('continuum', need.dimension, taken)),
            el('optgroup', { label: 'One of several' }, dimensionOptions('discrete', need.dimension, taken))),
        reading,
        valueControl(need, (value) => {
            onValue(value);
            reading.textContent = describeValue(need.dimension, value);
        }));
};

const archetypeButton = ({ id, name, tagline, needs }, isSelected, onSelect) => el('button',
    { class: `archetype${isSelected ? ' is-selected' : ''}`, type: 'button', 'aria-pressed': String(isSelected), onclick: () => onSelect(id) },
    el('strong', {}, name), el('span', {}, tagline),
    el('span', { class: 'archetype-icons' }, needs.map(({ dimension: need }) => dimensionIcon(need))));

const copyNeeds = (archetypeId) => archetypes().find(({ id }) => id === archetypeId).needs.map((need) => ({ ...need }));

export const createScreen = ({ onCreate }) => {
    const [first] = archetypes();
    const draft = { name: '', archetype: first.id, needs: copyNeeds(first.id) };
    const root = el('div', { class: 'create' });
    const needList = el('ul', { class: 'needs' });
    const archetypeList = el('div', { class: 'archetypes' });

    const showNeeds = () => needList.replaceChildren(...draft.needs.map((need) => needRow(need, draft.needs, {
        onDimension: (id) => {
            Object.assign(need, { dimension: id, value: defaultValue(dimension(id)) });
            showNeeds();
        },
        onValue: (value) => { need.value = value; },
    })));
    const showArchetypes = () => archetypeList.replaceChildren(...archetypes().map((archetype) =>
        archetypeButton(archetype, archetype.id === draft.archetype, (id) => {
            Object.assign(draft, { archetype: id, needs: copyNeeds(id) });
            showArchetypes();
            showNeeds();
        })));

    const submit = (event) => {
        event.preventDefault();
        onCreate({ name: draft.name, archetype: draft.archetype, needs: draft.needs });
    };
    showNeeds();
    showArchetypes();
    root.append(
        el('header', { class: 'title' }, el('h1', {}, 'Environmental Factors'),
            el('p', {}, 'Some like it hot, some like it cold. Go and find, or make, the place where you would thrive.')),
        el('form', { class: 'create-form', onsubmit: submit },
            el('section', { class: 'create-who' }, el('h2', {}, 'Who are you?'), archetypeList),
            el('section', { class: 'create-home' }, el('h2', {}, 'What does home feel like?'),
                el('p', { class: 'hint' }, 'These six needs are your home point. Change any of them, or swap in other dimensions.'),
                needList),
            el('section', { class: 'create-finish' },
                el('label', { class: 'name-field' }, 'Your name',
                    el('input', { name: 'name', required: true, maxlength: MAX_NAME_LENGTH, autocomplete: 'nickname',
                        oninput: ({ target }) => { draft.name = target.value; } })),
                el('button', { class: 'button button-main', type: 'submit' }, 'Set out'))));
    return root;
};
