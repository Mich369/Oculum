// Local R16 WebRTC test. Uses only Playwright's own browser, temporary
// contexts, a new loopback Dart relay, and Chromium's virtual camera/mic.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {spawn, execFileSync} = require('node:child_process');
const {once} = require('node:events');
const {createHash} = require('node:crypto');
const {chromium} = require('playwright');

const output = path.resolve(__dirname, '../../build/development-studio-20261212/review/calls',
  new Date().toISOString().replaceAll(':', '-'));
fs.mkdirSync(output, {recursive: true});
const report = {
  scope: 'Loopback only, three isolated Chromium contexts and synthetic media',
  sources: {}, screens: [], checks: [], errors: [], passed: false,
};
for (const name of ['app.js', 'media.js', 'server.dart', 'style.css', 'index.html', 'playtest.cjs']) {
  report.sources[name] = createHash('sha256').update(fs.readFileSync(path.join(__dirname, name))).digest('hex');
}
const pages = [];
let server, browser, origin, privatePhase = true, leaked = false;
const privateText = 'La chiave della torre resta fra noi.';
const groupText = 'Ritrovo alla locanda.';
const party = 'La Compagnia';
const members = [
  ['Elda', {width: 1440, height: 900}],
  ['Milo', {width: 768, height: 1024}],
  ['Vera', {width: 390, height: 844}],
];
let step;
function begin(label) { step = label; console.log(label); }
function done(details = {}) { report.checks.push({step, ...details}); }
async function shot(page, name) {
  await page.screenshot({path: path.join(output, name + '.png'), timeout: 6000});
  report.screens.push({name, viewport: page.viewportSize()});
}
async function startServer() {
  const win = process.platform === 'win32';
  let dart = process.env.DART_EXE || 'dart';
  if (win && !process.env.DART_EXE) {
    const launcher = execFileSync('where.exe', ['dart'], {encoding: 'utf8'}).trim().split(/\r?\n/)[0];
    dart = launcher.endsWith('.exe') ? launcher :
      path.join(path.dirname(launcher), 'cache', 'dart-sdk', 'bin', 'dart.exe');
  }
  server = spawn(dart, [path.join(__dirname, 'server.dart')], {
    cwd: __dirname, windowsHide: true, stdio: ['ignore', 'pipe', 'pipe'],
    env: {...process.env, DART_SUPPRESS_ANALYTICS: 'true'},
  });
  server.stderr.on('data', () => report.errors.push('Dart server stderr'));
  const [data] = await once(server.stdout, 'data', {signal: AbortSignal.timeout(30000)});
  const url = new URL(data.toString().trim());
  assert.equal(url.hostname, '127.0.0.1');
  assert.equal(url.protocol, 'http:');
  assert.ok(url.port);
  return url.origin;
}
async function signIn([name, viewport]) {
  const ctx = await browser.newContext({viewport, locale: 'it-IT', serviceWorkers: 'block'});
  ctx.setDefaultTimeout(12000);
  await ctx.route('**/*', route => {
    const url = new URL(route.request().url());
    if (url.origin === origin) return route.continue();
    report.errors.push('Blocked non-local request');
    return route.abort();
  });
  ctx.on('page', p => {
    p.on('pageerror', e => report.errors.push(name + ': ' + e.message));
    p.on('console', m => {
      if (m.type() === 'error') report.errors.push(name + ': ' + m.text().slice(0, 180));
    });
    p.on('response', r => { if (r.status() >= 400) report.errors.push(name + ': HTTP ' + r.status()); });
    p.on('websocket', ws => {
      if (ws.url() !== origin.replace('http:', 'ws:') + '/socket') report.errors.push('Unexpected WebSocket');
      if (name !== 'Vera') return;
      ws.on('framereceived', ({payload}) => {
        const event = JSON.parse(String(payload));
        if (event.rooms?.some(r => r.kind === 'dm') || event.text === privateText ||
            (privatePhase && ['message', 'signal', 'ring'].includes(event.type))) leaked = true;
      });
    });
  });
  const p = await ctx.newPage();
  pages.push(p);
  await p.goto(origin);
  await p.locator('#username').fill(name);
  await p.locator('#signin button').click();
  await p.locator('#who').filter({hasText: name}).waitFor();
  return p;
}
const tile = (page, name) => page.locator('#tiles .tile').filter({hasText: name});
const video = (page, name) => tile(page, name).locator('video');
async function message(page, value) {
  await page.locator('#draft').fill(value);
  await page.locator('#compose button').click();
}
async function countTiles(page, n) {
  await page.waitForFunction(count => document.querySelectorAll('#tiles .tile:not([hidden])').length === count, n);
}
async function thirdTileOffset(page) {
  const offset = await page.locator('#tiles').evaluate(grid => {
    const r = grid.getBoundingClientRect();
    const last = grid.querySelector('.tile:nth-child(3):last-child').getBoundingClientRect();
    return Math.abs(last.x + last.width / 2 - (r.x + r.width / 2));
  });
  assert.ok(offset <= 1, 'Third tile off center by ' + offset + ' px');
  return offset;
}
async function switchDevice(page, id, on) {
  await page.locator('#' + id).click();
  await page.locator('#' + id + '[aria-pressed="' + on + '"]:enabled').waitFor();
}
async function waitTrack(page, name, kind, expected) {
  await page.waitForFunction(({name, kind, expected}) => {
    const v = [...document.querySelectorAll('.tile')].find(t => t.textContent.includes(name))?.querySelector('video');
    return !!v && (v.srcObject?.getTracks() || []).some(t =>
      t.kind === kind && t.readyState === 'live' && t.enabled) === expected;
  }, {name, kind, expected});
}
async function frame(page, name) {
  await waitTrack(page, name, 'video', true);
  return video(page, name).evaluate(v => new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('No decoded frame on ' + v.parentElement.textContent)), 14000);
    v.requestVideoFrameCallback((_, data) => {
      if (!v.videoWidth || !v.videoHeight || v.readyState < 2 || v.paused || v.muted) return;
      clearTimeout(timer);
      resolve({width: v.videoWidth, height: v.videoHeight, frames: data.presentedFrames});
    });
  }));
}
async function remember(page, name, kind) {
  return video(page, name).evaluateHandle((v, k) => v.srcObject.getTracks().find(t => t.kind === k), kind);
}
async function ended(track) {
  assert.equal(await track.evaluate(t => t.readyState), 'ended');
  await track.dispose();
}
async function hang(page) {
  await page.locator('#hang').click();
  await page.locator('#stage').waitFor({state: 'hidden'});
  assert.equal(await page.locator('#tiles video').count(), 0);
  for (const id of ['mic', 'cam']) assert.equal(await page.locator('#' + id).getAttribute('aria-pressed'), 'false');
}
async function play() {
  begin('Three isolated members');
  origin = await startServer();
  browser = await chromium.launch({headless: true, args: [
    '--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream',
    '--disable-background-networking', '--disable-component-update',
  ]});
  report.browser = browser.version();
  for (const member of members) await signIn(member);
  const [a, b, c] = pages;
  assert.equal(new Set(pages.map(p => p.context())).size, 3);
  for (const p of pages) await p.locator('#status').filter({hasText: '3 in linea'}).waitFor();
  done({contexts: 3});

  begin('Private message and private ring excluded from third client');
  await a.locator('#people').getByText('Milo', {exact: true}).click();
  await message(a, privateText);
  await b.locator('#rooms').getByText('@ Elda', {exact: true}).click();
  await b.locator('#history').getByText(privateText, {exact: true}).waitFor();
  await shot(b, 'dm-tablet');
  await a.locator('#join').click();
  await b.locator('#refuse').click();
  const firstRing = Date.now();
  await b.locator('#incoming').waitFor({state: 'hidden'});
  await hang(a);
  await c.locator('#rooms').evaluate(rooms => {
    if (rooms.children.length || !document.querySelector('#incoming').hidden) throw new Error('DM leak');
  });
  assert.equal(leaked, false);
  await shot(c, 'outside-dm-phone');
  done();
  privatePhase = false;

  begin('Group delivery and answer on tablet and phone');
  await a.locator('#new').click();
  await a.locator('#roomname').fill(party);
  for (const name of ['Milo', 'Vera']) await a.locator('#choices').getByLabel(name).check();
  await a.locator('#create .primary').click();
  await a.locator('#subject').filter({hasText: party}).waitFor();
  await message(a, groupText);
  for (const p of [b, c]) {
    await p.locator('#rooms').getByText('# ' + party, {exact: true}).click();
    await p.locator('#history').getByText(groupText, {exact: true}).waitFor();
    assert.equal(await p.locator('#history').getByText(privateText).count(), 0);
  }
  await a.locator('#join').click();
  await c.locator('#incoming').filter({hasText: party}).waitFor();
  const ring = await c.locator('#incoming').boundingBox();
  const send = await c.locator('#compose button').boundingBox();
  assert.ok(ring && send && ring.y + ring.height <= send.y,
    'The incoming call must not cover the message controls');
  await shot(c, 'ring-phone');
  for (const p of [b, c]) await p.locator('#accept').click();
  for (const p of pages) {
    await countTiles(p, 3);
    assert.equal(await p.locator('video').evaluateAll(vs => vs.every(v => !v.srcObject)), true);
  }
  await shot(a, 'grid-off');
  done();

  begin('Mic enabled, received, stopped and removed remotely');
  await switchDevice(a, 'mic', true);
  for (const p of pages) await waitTrack(p, 'Elda', 'audio', true);
  for (const p of [b, c]) {
    await p.waitForFunction(() => [...document.querySelectorAll('.tile')].some(t => {
      const v = t.querySelector('video');
      return t.textContent.includes('Elda') && !v.muted && !v.paused && v.currentTime > .1;
    }));
  }
  const firstMic = await remember(a, 'Elda', 'audio');
  await switchDevice(a, 'mic', false);
  for (const p of pages) await waitTrack(p, 'Elda', 'audio', false);
  await ended(firstMic);
  done();

  begin('Two-way webcam frames on all three endpoints');
  await switchDevice(a, 'mic', true);
  await switchDevice(a, 'cam', true);
  await switchDevice(b, 'cam', true);
  const frames = await Promise.all([frame(b, 'Elda'), frame(c, 'Elda'), frame(a, 'Milo'), frame(c, 'Milo')]);
  const mic = await remember(a, 'Elda', 'audio');
  const cam = await remember(a, 'Elda', 'video');
  const secondCam = await remember(b, 'Milo', 'video');
  const received = await remember(c, 'Elda', 'video');
  await shot(a, 'grid-live');
  await shot(b, 'grid-tablet');
  await shot(c, 'grid-phone');
  done({frames, thirdTileOffsets: await Promise.all(pages.map(thirdTileOffset))});

  begin('Pin and restore grid');
  await a.getByRole('button', {name: 'Fissa Milo', exact: true}).click();
  await countTiles(a, 1);
  await frame(a, 'Milo');
  await shot(a, 'pinned');
  await a.locator('#grid').click();
  await countTiles(a, 3);
  done();

  begin('Fullscreen and restore');
  await a.locator('#full').click();
  await a.waitForFunction(() => document.fullscreenElement?.id === 'stage');
  await frame(a, 'Milo');
  await shot(a, 'full');
  await a.locator('#full').click();
  await a.waitForFunction(() => document.fullscreenElement === null);
  done();

  begin('Detach, render and reattach live stage');
  const [away] = await Promise.all([a.context().waitForEvent('page'), a.locator('#pop').click()]);
  await away.setViewportSize({width: 740, height: 520});
  await away.locator('body.detached #stage').waitFor();
  assert.equal(await a.locator('#stage').count(), 0);
  try {
    await away.waitForFunction(() => getComputedStyle(document.getElementById('tiles')).display === 'grid');
    report.popup = await away.evaluate(() => ({
      adopted: document.adoptedStyleSheets.length,
      layout: getComputedStyle(document.getElementById('tiles')).display,
      height: document.body.scrollHeight,
      viewportHeight: innerHeight,
      hangBottom: document.getElementById('hang').getBoundingClientRect().bottom,
    }));
    assert.ok(report.popup.hangBottom <= report.popup.viewportHeight);
    report.popup.thirdTileOffset = await thirdTileOffset(away);
    await away.locator('#hang').click({trial: true});
  } catch (error) {
    report.popup = await away.evaluate(() => ({
      sheets: document.styleSheets.length, adopted: document.adoptedStyleSheets.length,
      layout: getComputedStyle(document.getElementById('tiles')).display,
      height: document.body.scrollHeight,
      viewportHeight: innerHeight,
    }));
    await shot(away, 'failed-window');
    throw error;
  }
  await frame(away, 'Milo');
  await shot(away, 'detached');
  await away.locator('#mic').press('Enter');
  await away.locator('#mic[aria-pressed=false]:enabled').waitFor();
  await ended(mic);
  await waitTrack(b, 'Elda', 'audio', false);
  await away.locator('#mic').press('Space');
  await away.locator('#mic[aria-pressed=true]:enabled').waitFor();
  await waitTrack(b, 'Elda', 'audio', true);
  await Promise.all([away.waitForEvent('close'), away.locator('#pop').click()]);
  await a.locator('#dock #stage').waitFor();
  await countTiles(a, 3);
  await waitTrack(a, 'Elda', 'audio', true);
  const popMic = await remember(a, 'Elda', 'audio');
  await frame(a, 'Milo');
  await shot(a, 'reattached');
  done();

  begin('End camera and calls, verify closed capture and receivers');
  for (const p of pages) assert.equal(await p.locator('#mediaNote').textContent(), '');
  await switchDevice(b, 'cam', false);
  await ended(secondCam);
  for (const p of pages) await waitTrack(p, 'Milo', 'video', false);
  await hang(a);
  await ended(popMic);
  await ended(cam);
  await countTiles(b, 2);
  await countTiles(c, 2);
  await ended(received);
  await hang(b);
  await hang(c);
  assert.equal(leaked, false);
  for (const p of pages) {
    await p.locator('#join').filter({hasText: 'Chiama'}).waitFor();
    assert.equal(await p.locator('#mediaNote').textContent(), '');
  }
  await shot(a, 'ended');
  assert.deepEqual(report.errors, []);
  done({localTracksEnded: 5, remoteTracksEnded: 1});

  begin('Leave the lobby and return with empty session data');
  await c.locator('#back').click();
  await c.locator('#exit').click();
  await c.locator('#username').waitFor();
  await a.locator('#status').filter({hasText: '2 in linea'}).waitFor();
  await c.locator('#username').fill('Vera');
  await c.locator('#signin button').click();
  await c.locator('#status').filter({hasText: '3 in linea'}).waitFor();
  assert.equal(await c.locator('#rooms button').count(), 0);
  assert.equal(await c.locator('#history article').count(), 0);
  await shot(c, 'rejoined-phone');
  done();

  begin('Private callback accepted without a group participant');
  privatePhase = true;
  await b.locator('#rooms').getByText('@ Elda', {exact: true}).click();
  // The local server intentionally permits only one ring per room per 10 s.
  await new Promise(resolve => setTimeout(resolve, Math.max(0, firstRing + 10200 - Date.now())));
  await b.locator('#join').click();
  await a.locator('#accept').click();
  await countTiles(a, 2);
  await countTiles(b, 2);
  await switchDevice(b, 'mic', true);
  await waitTrack(a, 'Milo', 'audio', true);
  const callbackMic = await remember(b, 'Milo', 'audio');
  await shot(a, 'private-accepted');
  await hang(b);
  await ended(callbackMic);
  await hang(a);
  assert.equal(leaked, false);
  assert.equal(await c.locator('#incoming').isVisible(), false);
  assert.deepEqual(report.errors, []);
  done({localTracksEnded: 1});
  report.passed = true;
}

(async () => {
  console.log(output);
  try {
    await play();
  } catch (error) {
    report.failure = {step, message: error.message.slice(0, 800)};
    console.error(report.failure);
    process.exitCode = 1;
    for (const [i, p] of pages.entries()) {
      await shot(p, 'failed-' + i).catch(() => {});
    }
  } finally {
    await browser?.close().catch(() => {});
    if (server?.pid && server.exitCode === null && server.signalCode === null) {
      const exit = once(server, 'exit');
      server.kill();
      await exit;
    }
    report.relayClosed = !!server?.pid && (server.exitCode !== null || server.signalCode !== null);
    if (!report.relayClosed || report.errors.length) {
      report.passed = false;
      process.exitCode = 1;
    }
    fs.writeFileSync(path.join(output, 'report.json'), JSON.stringify(report, null, 2) + '\n');
    console.log('Passed:', report.passed, 'Relay closed:', report.relayClosed, report.errors);
  }
})();
