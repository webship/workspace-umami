import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import http from 'http';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-umami.sh');
const STAND_INS = path.join(PKG, 'tests', 'fixtures', 'stand-ins.sh');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const tmp = (name: string) => fs.mkdtempSync(path.join(os.tmpdir(), `umami-${name}-`));
const IMAGE = 'ghcr.io/umami-software/umami@sha256:3a7d6bc4a873db874c0674fd38cddb2507d416dc7beccacd19e2d196d02222a0';

// The cucumber.js webship-js 2.0.19 scaffolds (bin/init-webship.js), as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    timeout: 30000,
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
      selectors: {
        css: {},
      },
    },
  },
};
`;

// The plugin's script against the app's API, stood in for: its command and input written to the log, and its answer.
const ADMIN = `umami_admin_call() { local in ; in="$(cat)" ; printf '%s' "\${in}" > "$LOG.input" ; echo "admin_call $2" >> "$LOG" ; [ "\${FAIL:-}" = admin ] && return 1 ; case "$2" in admin) echo 'admin replaced' ;; viewer) echo "made $(sed -n 2p <<< "\${in}" | tr -d '\\r')" ;; remove) echo "removed $(sed -n 2p <<< "\${in}" | tr -d '\\r')" ;; esac ; } ;`;

/** Run bash with the stand-ins and the plugin's functions sourced; every call of a stand-in is written to LOG. */
function bash(script: string, env: Record<string, string> = {}) {
  const dir = tmp('run');
  const log = path.join(dir, 'calls.log');
  const r = spawnSync('bash', ['-c', `source ${STAND_INS}\nsource ${FUNCTIONS}\n${ADMIN}\n${script}`], { encoding: 'utf8', cwd: env.CWD || dir, env: { ...process.env, LOG: log, ...env } });
  const calls = fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '';
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls, dir };
}

/** A workspace with the tooling folder the installer would have filled, and a project folder. */
function workspace(kind: 'umami' | 'drupal') {
  const root = tmp('ws');
  const dir = path.join(root, 'dev', 'um1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: um1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind !== 'drupal') fs.writeFileSync(path.join(dir, '.ddev', 'config.umami.yaml'), '# Umami in this project.\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'um1', devDependencies: { 'webship-js': '^2.0.20' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plug = path.join(scripts, 'plugins', 'umami');
  fs.mkdirSync(plug, { recursive: true });
  for (const f of ['testing/site.feature', 'scripts/umami-admin.py']) fs.copyFileSync(path.join(PKG, f), path.join(plug, path.basename(f)));
  return { root, dir, scripts };
}

function loadConfig(file: string, env: Record<string, string> = {}) {
  const r = spawnSync(process.execPath, ['-e', 'process.stdout.write(JSON.stringify(require(process.argv[1])))', file], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.strictEqual(r.status, 0, r.stderr);
  return JSON.parse(r.stdout);
}

// The app answers at once: no container is asked.
const HEALTHY = `umami_healthy() { echo "healthy $1" >> "$LOG" ; return 0 ; } ;`;

test('no default users; the user tools make and remove the viewer through the app\'s API, the passwords on the input only', () => {
  const { root, dir } = workspace('umami');
  const own = path.join(dir, '.webship-umami');
  fs.mkdirSync(own);
  fs.writeFileSync(path.join(own, 'admin-password'), 'Ws-the-admins-password-of-the-test', { mode: 0o600 });
  const r = bash('set_umami_users ; echo "users=${#users[@]}" ; add_umami_users ; ls -l .webship-umami/webship-viewer-password | cut -c1-10 ; cp "$LOG.input" input.txt ; cp .webship-umami/webship-viewer-password pw.txt ; cancel_umami_users', { WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'um1', CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /^users=0$/m);
  assert.match(r.stdout, /^-rw-------$/m, 'the password file is 0600');
  assert.match(r.calls, /^admin_call viewer$/m);
  const input = fs.readFileSync(path.join(dir, 'input.txt'), 'utf8');
  const password = fs.readFileSync(path.join(dir, 'pw.txt'), 'utf8').trim();
  assert.ok(input.includes(password) && input.includes('Ws-the-admins-password-of-the-test'), 'the passwords go on the input');
  assert.ok(!r.calls.includes(password), 'and never on a command line');
  assert.match(input, /\nwebship-viewer\n/);
  assert.match(r.stdout, /The user webship-viewer is removed\./);
  assert.ok(!fs.existsSync(path.join(own, 'webship-viewer-password')), 'its file removed with it');
});

test('the testing hook adds the step pack, the admin and the file of its password (read at the run), the address and a first feature, once', () => {
  const { dir, scripts } = workspace('umami');
  const r = bash(`testing_configure_umami ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'um1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).devDependencies['@webship-js/umami-steps'], '^2.0.0');
  const config = loadConfig(path.join(dir, 'cucumber.js'), { UMAMI_PASSWORD_FILE: '' }).default;
  assert.ok(config.require.includes('node_modules/@webship-js/umami-steps/tests/step-definitions/*.js'));
  assert.strictEqual(config.worldParameters.webAnalytics.username, 'admin');
  assert.strictEqual(config.worldParameters.webAnalytics.passwordFile, path.join(dir, '.webship-umami', 'admin-password'), 'the project\'s own file, never the password');
  assert.strictEqual(config.worldParameters.launchUrl, 'https://um1.ddev.site');
  assert.ok(fs.existsSync(path.join(dir, 'tests', 'features', 'site.feature')));
  const again = bash(`testing_configure_umami ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'um1' });
  assert.doesNotMatch(again.stdout, /cucumber\.js:|package\.json:|site\.feature/, 'a second run adds nothing');
});

test('the testing hook leaves any other project alone', () => {
  const { dir, scripts } = workspace('drupal');
  const r = bash(`testing_configure_umami ${dir}`, { WORKSPACE_SCRIPTS: scripts });
  assert.strictEqual(r.status, 0);
  assert.strictEqual(r.stdout, '');
});

test('a new project on DDEV: Umami as a service of the project, DDEV\'s PostgreSQL, nginx sending the address, its settings and its default password replaced', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${HEALTHY} umami_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'um2', INSTALL: 'yes' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const dir = path.join(root, 'dev', 'um2');
  const own = path.join(dir, '.webship-umami');
  assert.strictEqual(fs.statSync(own).mode & 0o777, 0o700);
  for (const f of ['admin-password', 'umami.env', 'app-secret', 'two-factor-key']) assert.strictEqual(fs.statSync(path.join(own, f)).mode & 0o777, 0o600, f);
  const password = fs.readFileSync(path.join(own, 'admin-password'), 'utf8');
  const secret = fs.readFileSync(path.join(own, 'app-secret'), 'utf8');
  assert.ok(password.length >= 20 && secret.length >= 64);
  assert.ok(!r.calls.includes(password) && !r.stdout.includes(password) && !r.calls.includes(secret), 'no secret on a command line or in the output');
  assert.strictEqual(fs.readFileSync(`${r.dir}/calls.log.input`, 'utf8'), password, 'the new admin password is the script\'s input');
  const env = fs.readFileSync(path.join(own, 'umami.env'), 'utf8').split('\n');
  for (const line of ['DATABASE_URL=postgresql://db:db@db:5432/db', 'PORT=3000', 'DISABLE_TELEMETRY=1', 'DISABLE_UPDATES=1', 'FAVICON_URL=/favicon-32x32.png']) assert.ok(env.includes(line), line);
  const compose = fs.readFileSync(path.join(dir, '.ddev', 'docker-compose.umami.yaml'), 'utf8');
  assert.ok(compose.includes(`image: ${IMAGE}`));
  assert.match(compose, /env_file:\n {6}- \.\.\/\.webship-umami\/umami\.env/);
  assert.match(compose, /depends_on:\n {6}db:\n {8}condition: service_healthy/, 'it starts once the database answers');
  assert.match(compose, /restart: on-failure:5/);
  const nginx = fs.readFileSync(path.join(dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8');
  assert.match(nginx, /proxy_pass http:\/\/umami:3000;/);
  assert.doesNotMatch(nginx, /ddev-generated/);
  assert.match(r.calls, /ddev config --project-type=php --docroot= --database=postgres:17 --project-name=um2 --auto[\s\S]*ddev start -y\n[\s\S]*healthy [\s\S]*admin_call admin/);
  assert.match(r.calls, /^rt_memory umami 768m\nrt_memory web 512m\nrt_memory db 384m$/m, 'the app, DDEV\'s web container and the database capped through the core');
  assert.match(r.stdout, /its default admin password replaced/);
});

test('a default password that cannot be replaced stops the build, and says so', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${HEALTHY} umami_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'um3', INSTALL: 'yes', FAIL: 'admin' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /default admin password could not be replaced: do not leave the project running with it/);
});

test('an older Workspace, without the core\'s memory limit: said, before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('unset -f rt_memory ; umami_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'um6' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /needs Webship Workspace 1\.0\.60 or newer/);
  assert.doesNotMatch(r.calls, /ddev config/);
});

test('a bad name or an unproven runtime stop the build before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('umami_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'Bad_Name' });
  assert.strictEqual(r.status, 1);
  assert.doesNotMatch(r.calls, /drop_database|ddev config/);
  const l = bash('runtime_of() { echo lando ; } ; umami_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'um4' });
  assert.match(l.stdout, /not proven for it yet/);
});

for (const rt of ['docker', 'podman', 'kubernetes']) {
  test(`on ${rt}: the image as the stack, its own start as the server, its writes given to the stack's user, the database capped`, () => {
    const { root, scripts } = workspace('drupal');
    const stubs = `runtime_of() { echo ${rt} ; } ; rt_url() { echo http://127.0.0.1:8600 ; } ; rt_claim() { echo "rt_claim $*" >> "$LOG" ; } ; rt_stack() { echo "rt_stack $*" >> "$LOG" ; } ; rt_serve() { echo "rt_serve $*" >> "$LOG" ; } ; rt_web_build() { echo "rt_web_build $1: $(grep -v '^#' | tr '\\n' ' ')" >> "$LOG" ; } ;`;
    const r = bash(`${stubs} ${HEALTHY} umami_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'um5', INSTALL: 'yes' });
    assert.strictEqual(r.status, 0, r.stdout + r.stderr);
    assert.match(r.calls, /ddev config --project-type=generic --webserver-type=generic --docroot= --database=postgres:17 --project-name=um5/);
    assert.match(r.calls, /^rt_claim umami$/m);
    assert.ok(r.calls.includes(`rt_stack image ${IMAGE}\n`));
    assert.match(r.calls, /^rt_web_build umami: RUN chown -R www-data:www-data \/app\/public \/app\/\.next ENTRYPOINT \[\] $/m);
    assert.match(r.calls, /^rt_serve 3000 set -a ; \. \.\/\.webship-umami\/umami\.env ; set \+a ; cd \/app && exec sh scripts\/start-docker\.sh$/m);
    assert.match(r.calls, /^rt_memory web 768m\nrt_memory mail 128m\nrt_memory db 384m$/m, 'the app, the stack\'s mail catcher and the database capped');
    assert.match(r.calls, /^admin_call admin$/m, 'the default password replaced through the app\'s API');
    assert.doesNotMatch(r.calls + r.stdout, /ddev\.site/);
  });
}

test('the admin script replaces the default password through the API, never takes a password from a command line', async () => {
  const py = read('scripts/umami-admin.py');
  assert.doesNotMatch(py, /sys\.argv\[[3-9]\]|os\.environ|getenv/, 'nothing secret from a command line or the environment');
  assert.match(py, /login\('admin', 'umami'\)/, 'the default seeded password is tried first');
  assert.match(py, /'\/api\/me\/password'/);
  // Against a stand-in of the app's API on this machine: the default replaced once, kept after.
  let password = 'umami';
  const server = http.createServer((req, res) => {
    let body = '';
    req.on('data', (d) => { body += d; });
    req.on('end', () => {
      const data = body ? JSON.parse(body) : {};
      if (req.url === '/api/auth/login') {
        if (data.username === 'admin' && data.password === password) { res.writeHead(200); res.end(JSON.stringify({ token: 'tok' })); } else { res.writeHead(401); res.end('{}'); }
      } else if (req.url === '/api/me/password' && data.currentPassword === password) { password = data.newPassword; res.writeHead(200); res.end('{}'); } else { res.writeHead(404); res.end('{}'); }
    });
  });
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', () => resolve()));
  const port = (server.address() as any).port;
  const run = (input: string) => new Promise<{ code: number | null; out: string }>((resolve) => {
    const { spawn } = require('child_process');
    const p = spawn('python3', ['-I', path.join(PKG, 'scripts', 'umami-admin.py'), `http://127.0.0.1:${port}`, 'admin'], { stdio: ['pipe', 'pipe', 'pipe'] });
    let out = '';
    p.stdout.on('data', (d: Buffer) => { out += d; });
    p.stderr.on('data', (d: Buffer) => { out += d; });
    p.on('close', (code: number | null) => resolve({ code, out }));
    p.stdin.end(input);
  });
  const first = await run('Ws-a-new-admin-password\n');
  assert.strictEqual(first.code, 0, first.out);
  assert.match(first.out, /^admin replaced$/m);
  assert.strictEqual(password, 'Ws-a-new-admin-password', 'the default no longer signs in');
  const again = await run('Ws-a-new-admin-password\n');
  assert.match(again.out, /^admin kept$/m);
  const short = await run('short\n');
  assert.notStrictEqual(short.code, 0, 'a short password is refused');
  server.close();
});

test('the first feature names no platform in the words of a step', () => {
  const lines = read('testing/site.feature').split('\n').filter((l) => /^\s*(Given|When|Then|And|But) /.test(l));
  assert.ok(lines.length >= 6);
  for (const s of lines) assert.doesNotMatch(s, /umami|next\.?js/i, s);
});
