import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { newFolder, root, run } from './sandbox.js';

const build = (server) => {
    const output = join(newFolder(), 'site');
    const { status, stderr } = run(join(root, 'bin/build-site.sh'), [output, server]);
    return { output, status, stderr };
};

const policyOf = (text) => Object.fromEntries(text.split(';').map((part) => part.trim().split(/ (.*)/)));

test('the hosted page knows its server, and may only talk to that', () => {
    const { output, status } = build('https://games-api.example.com');
    assert.equal(status, 0);
    const page = readFileSync(join(output, 'index.html'), 'utf8');
    assert.match(page, /<meta name="game-server" content="https:\/\/games-api\.example\.com">/);
    const [, policy] = page.match(/Content-Security-Policy" content="([^"]*)"/);
    assert.equal(policyOf(policy)['connect-src'], 'https://games-api.example.com wss://games-api.example.com');
});

test('apart from that, it follows the same policy as the page Caddy serves', () => {
    const { output } = build('https://games-api.example.com');
    const [, hosted] = readFileSync(join(output, 'index.html'), 'utf8').match(/Content-Security-Policy" content="([^"]*)"/);
    const [, served] = readFileSync(join(root, 'Caddyfile'), 'utf8').match(/Content-Security-Policy "([^"]*)"/);
    // frame-ancestors only works in a header.
    const { 'connect-src': _here, 'frame-ancestors': _header, ...ours } = policyOf(served);
    const { 'connect-src': _there, ...theirs } = policyOf(hosted);
    assert.deepEqual(theirs, ours);
});

test('something that is not an address is refused', () => {
    assert.equal(build('https://games-api.example.com"><script>').status, 1);
});

test('no file expects to be at the top of its host', () => {
    const files = readdirSync(join(root, 'web'), { recursive: true }).filter((name) => /\.(html|css|js)$/.test(name) && !name.includes('vendor'));
    assert.ok(files.length > 20);
    files.forEach((name) => assert.doesNotMatch(readFileSync(join(root, 'web', name), 'utf8'), /(href=|src=|url\(|from )["']\//, name));
});
