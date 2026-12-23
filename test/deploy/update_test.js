import assert from 'node:assert/strict';
import { existsSync, readdirSync, readlinkSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { newServer } from './sandbox.js';

const running = ({ installed }) => readlinkSync(join(installed, 'current'));
const releases = ({ installed }) => readdirSync(join(installed, 'releases')).sort();
const leftovers = ({ installed }) => readdirSync(installed).filter((name) => name.startsWith('.incoming'));

const serverRunning = (tag) => {
    const server = newServer();
    server.publish(tag);
    assert.equal(server.update().status, 0);
    return server;
};

test('a signed release is installed and started', () => {
    const server = serverRunning('v1.0.0');
    assert.equal(running(server), 'releases/v1.0.0');
    assert.equal(server.read('restarts'), 'systemctl restart environmental-factors.service\n');
    assert.deepEqual(leftovers(server), []);
});

test('the signature has to come from our release workflow, for this very tag', () => {
    const asked = serverRunning('v1.0.0').read('verified');
    assert.match(asked, /--repo joedaws\/environmental-factors /);
    assert.match(asked, /--signer-workflow joedaws\/environmental-factors\/\.github\/workflows\/release\.yml /);
    assert.match(asked, /--source-ref refs\/tags\/v1\.0\.0 /);
    assert.match(asked, /--deny-self-hosted-runners/);
});

test('a build with a bad signature is never unpacked', () => {
    const server = serverRunning('v1.0.0');
    server.publish('v1.1.0', { signature: 'forged' });
    const { status, stderr } = server.update();
    assert.equal(status, 1);
    assert.match(stderr, /not signed/);
    assert.deepEqual([running(server), releases(server)], ['releases/v1.0.0', ['v1.0.0']]);
});

test('nothing happens when the newest release is already running', () => {
    const server = serverRunning('v1.0.0');
    assert.equal(server.update().status, 0);
    assert.equal(server.read('restarts').trim().split('\n').length, 1);
});

test('a release that does not start is undone, and not tried again', () => {
    const server = serverRunning('v1.0.0');
    server.publish('v1.1.0', { works: false });
    const { status, stderr } = server.update();
    assert.equal(status, 1);
    assert.match(stderr, /went back to v1\.0\.0/);
    assert.equal(running(server), 'releases/v1.0.0');
    const restarts = server.read('restarts');
    assert.equal(server.update().status, 0);
    assert.equal(server.read('restarts'), restarts);
});

test('a release without a build yet is left for the next time', () => {
    const server = serverRunning('v1.0.0');
    server.publish('v1.1.0', { hasBuild: false });
    assert.equal(server.update().status, 0);
    assert.equal(running(server), 'releases/v1.0.0');
    server.publish('v1.1.0');
    server.update();
    assert.equal(running(server), 'releases/v1.1.0');
});

test('a tag that is not a version is refused before it is used as a path', () => {
    const server = newServer();
    server.publish('v1.0.0/../../../etc');
    const { status, stderr } = server.update();
    assert.equal(status, 1);
    assert.match(stderr, /not a version/);
    assert.equal(existsSync(join(server.installed, 'current')), false);
});

test('without a network it fails, and leaves the game alone', () => {
    const server = serverRunning('v1.0.0');
    server.publish('v1.1.0');
    assert.equal(server.update({ NETWORK_DOWN: 'yes' }).status, 1);
    assert.equal(running(server), 'releases/v1.0.0');
});

test('only the last three releases are kept', () => {
    const server = newServer();
    ['v1.0.0', 'v1.1.0', 'v1.2.0', 'v1.10.0'].forEach((tag) => {
        server.publish(tag);
        assert.equal(server.update().status, 0);
    });
    assert.deepEqual(releases(server), ['v1.1.0', 'v1.10.0', 'v1.2.0']);
});
