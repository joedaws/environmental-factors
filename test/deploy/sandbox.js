// Runs the shell scripts in a folder of their own, with stand-ins for the
// programs that would reach the network or the machine.
import { spawnSync } from 'node:child_process';
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';

export const root = new URL('../../', import.meta.url).pathname;

export const newFolder = () => mkdtempSync(join(tmpdir(), 'factors-test-'));

export const run = (command, args, env = {}) => {
    const { status, stdout, stderr } = spawnSync(command, args, { encoding: 'utf8', env: { ...process.env, ...env } });
    return { status, stdout, stderr };
};

const CURL = `#!/usr/bin/env bash
# Downloads come from the "github" folder; a missing file is a 404. The health
# check passes for releases that contain a file called "works".
while (($#)); do
    case "$1" in
        --output) target="$2"; shift ;;
        --unix-socket) is_health=yes; shift ;;
        http*) url="$1" ;;
    esac
    shift
done
if [[ -n "\${is_health:-}" ]]; then [[ -e "\${EF_ROOT}/current/works" ]]; exit; fi
[[ -z "\${NETWORK_DOWN:-}" ]] || exit 6
cp "\${FAKE_GITHUB}/\${url##*/}" "\${target}" 2>/dev/null || exit 22
`;
const GH = `#!/usr/bin/env bash
printf '%s\\n' "$*" >>"\${FAKE_GITHUB}/verified"
[[ "$(<"\${5}")" == genuine ]]
`;
const SUDO = `#!/usr/bin/env bash
printf '%s\\n' "$*" >>"\${FAKE_GITHUB}/restarts"
`;

const writeProgram = (path, text) => {
    writeFileSync(path, text);
    chmodSync(path, 0o755);
};

/** A server with nothing on it yet, and a GitHub it can fetch releases from. */
export const newServer = () => {
    const folder = newFolder();
    const [bin, github, installed] = ['bin', 'github', 'installed'].map((name) => join(folder, name));
    [bin, github, installed].forEach((path) => mkdirSync(path));
    Object.entries({ curl: CURL, gh: GH, sudo: SUDO, sleep: '#!/bin/sh\n' }).forEach(([name, text]) => writeProgram(join(bin, name), text));
    const env = { PATH: bin + delimiter + process.env.PATH, FAKE_GITHUB: github, EF_ROOT: installed, EF_HEALTH_ATTEMPTS: '2' };
    return {
        installed,
        publish: (tag, { works = true, signature = 'genuine', hasBuild = true } = {}) => {
            writeFileSync(join(github, 'latest'), JSON.stringify({ tag_name: tag }));
            const build = join(newFolder(), 'environmental_factors');
            mkdirSync(build);
            writeFileSync(join(build, works ? 'works' : 'broken'), tag);
            const pack = join(github, 'environmental_factors.tar.gz');
            run('rm', ['-f', pack]);
            if (hasBuild) run('tar', ['-czf', pack, '-C', join(build, '..'), 'environmental_factors']);
            writeFileSync(`${pack}.sigstore.json`, signature);
        },
        update: (extra = {}) => run(join(root, 'deploy/update.sh'), [], { ...env, ...extra }),
        read: (name) => readFileSync(join(github, name), 'utf8'),
    };
};
