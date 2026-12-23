// Your eyes: where the camera is, and its steps and turns.
import { shortestTurn, yawOf } from './headings.js';
import { CELL, centerOf } from './placing.js';

const STEP_SECONDS = 0.32;
const TURN_SECONDS = 0.24;
const BUMP_SECONDS = 0.2;
const BUMP_DISTANCE = 0.22;
const STRIDE_BOB = 0.05;

const ease = (t) => t * t * (3 - 2 * t);

const steady = (t) => t;

const between = (from, to, t) => from + (to - from) * t;

export const createWalker = ({ isStill }) => {
    const pose = { x: 0, z: 0, yaw: 0, bob: 0 };
    let step = null;
    let turn = null;
    let bump = null;
    let place = null;

    const stepTo = (cell) => {
        const goal = centerOf(cell);
        const isFar = place === null || Math.abs(goal.x - place.x) + Math.abs(goal.z - place.z) > CELL * 1.1;
        if (isFar || isStill()) {
            Object.assign(pose, goal);
            step = null;
        }
        else if (goal.x !== place.x || goal.z !== place.z) step = { from: { ...pose }, to: goal, spent: 0, seconds: STEP_SECONDS, pace: ease };
        place = goal;
    };
    const glideTo = (cell, { from, seconds }) => {
        place = centerOf(cell);
        Object.assign(pose, isStill() ? place : centerOf(from));
        step = isStill() ? null : { from: { ...pose }, to: place, spent: 0, seconds, pace: steady };
    };
    const turnTo = (facing) => {
        const goal = yawOf(facing);
        if (isStill()) pose.yaw = goal;
        else if (shortestTurn(turn?.to ?? pose.yaw, goal) !== 0) turn = { from: pose.yaw, to: pose.yaw + shortestTurn(pose.yaw, goal), spent: 0 };
    };
    const moveStep = (seconds) => {
        step.spent += seconds;
        const t = Math.min(1, step.spent / step.seconds);
        pose.x = between(step.from.x, step.to.x, step.pace(t));
        pose.z = between(step.from.z, step.to.z, step.pace(t));
        pose.bob = step.pace === steady ? 0 : Math.sin(t * Math.PI) * STRIDE_BOB;
        if (t === 1) step = null;
    };
    const moveTurn = (seconds) => {
        turn.spent += seconds;
        const t = Math.min(1, turn.spent / TURN_SECONDS);
        pose.yaw = between(turn.from, turn.to, ease(t));
        if (t === 1) turn = null;
    };
    return {
        pose,
        goTo: (cell, facing, glide) => {
            const isFirst = place === null;
            if (glide) glideTo(cell, glide);
            else stepTo(cell);
            if (isFirst) pose.yaw = yawOf(facing);
            else turnTo(facing);
        },
        /** Walking into a wall: a nudge in that direction and back. */
        bumpInto: (facing) => {
            if (!isStill()) bump = { yaw: yawOf(facing), spent: 0 };
        },
        isStepping: () => step !== null,
        move: (seconds) => {
            if (step) moveStep(seconds);
            if (turn) moveTurn(seconds);
            if (!bump) return { x: pose.x, z: pose.z };
            bump.spent += seconds;
            const reach = Math.sin(Math.min(1, bump.spent / BUMP_SECONDS) * Math.PI) * BUMP_DISTANCE;
            const nudged = { x: pose.x - Math.sin(bump.yaw) * reach, z: pose.z - Math.cos(bump.yaw) * reach };
            if (bump.spent >= BUMP_SECONDS) bump = null;
            return nudged;
        },
    };
};
