#!/usr/bin/env node
'use strict';
// Observe real Oculum Web sessions on an authorized staging project. No raw
// request/response, photograph, profile, account or room identifier is saved.
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { isDeepStrictEqual } = require('node:util');
const { setTimeout: delay } = require('node:timers/promises');
const digest = value => crypto.createHash('sha256').update(value).digest('hex');
const hashed = value => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);
const assert = (ok, message) => { if (!ok) throw new Error(message); };
const events = new Set(['initiative_shared', 'combat_help', 'combat_ack']);

// Several unrelated messages share the combat_help transport. Count only the
// ordinary "Aiuta compagno" bonus and the acknowledgement for that request.
function helpIdentity(type, payload, hash) {
  const {id, encounterId, sourceTag, targetTag} = payload || {};
  const fields = [id, encounterId, sourceTag, targetTag];
  if (!fields.every(v => typeof v === 'string' && v.trim()) || sourceTag === targetTag) return;
  if (type === 'combat_help') {
    if (payload.kind !== 'help' || payload.helpMode != null || !Number.isSafeInteger(payload.helpBonus)) return;
  } else if (type !== 'combat_ack' || payload.phase !== 'help' || payload.senderTag !== targetTag) return;
  return hash(JSON.stringify(fields));
}

function matchedHelp(clients, after) {
  for (const sender of clients) for (const [id, event] of sender.sent) {
    if (event.type !== 'combat_help' || event.at <= after || event.from !== sender.session || !event.match) continue;
    for (const peer of clients) {
      if (peer === sender || peer.received.get(id) !== peer.session) continue;
      for (const [ackId, ack] of peer.sent) {
        if (ack.type !== 'combat_ack' || ack.from !== peer.session || ack.at <= after ||
            ack.match !== event.match || sender.received.get(ackId) !== sender.session) continue;
        return {eventId:id, from:sender.session, to:peer.session, match:event.match,
                ack:{eventId:ackId, from:peer.session, to:sender.session, match:ack.match}};
      }
    }
  }
}

function configuration(signing) {
  const url = process.env.OCULUM_QA_STAGING_URL || '';
  assert(/^https:\/\/[a-z0-9]{20}\.supabase\.co$/.test(url) &&
    url !== 'https://jgpxdlkbuxhriltxezdc.supabase.co', 'Only isolated staging is supported');
  const publicKey = crypto.createPublicKey({
    key: Buffer.from(process.env.OCULUM_QA_VERIFY_KEY || '', 'base64'), format: 'der', type: 'spki'
  });
  assert(publicKey.asymmetricKeyType === 'ed25519', 'Invalid station public key');
  if (!signing) return { url, publicKey };
  const file = fs.realpathSync(process.env.OCULUM_QA_SIGNING_KEY_FILE || '');
  const relative = path.relative(fs.realpathSync(path.resolve(__dirname, '..')), file);
  assert(relative.startsWith('..' + path.sep) || path.isAbsolute(relative), 'Keep the private key outside Git');
  const privateKey = crypto.createPrivateKey(fs.readFileSync(file));
  assert(privateKey.asymmetricKeyType === 'ed25519' && crypto.createPublicKey(privateKey).equals(publicKey),
         'Station signing key does not match the pinned public key');
  return { url, publicKey, privateKey };
}

function validate(data, binding) {
  assert(isDeepStrictEqual(data.binding, binding), 'Wrong source or artifact binding');
  const rows = data.clients;
  assert(Array.isArray(rows) && rows.length === 3 && hashed(data.room), 'Missing staging clients');
  for (const field of ['account', 'session']) {
    assert(rows.every(c => hashed(c[field])) && new Set(rows.map(c => c[field])).size === 3,
           'Sessions and accounts must be independent');
  }
  assert(rows.every(c => Number.isSafeInteger(c.interactions) && c.interactions > 0) &&
         isDeepStrictEqual(rows.map(c => c.role).sort(), ['coMaster', 'master', 'player']),
         'Staging users must interact with all three role windows');
  const player = rows.find(c => c.role === 'player');
  assert(hashed(player.previousSession) && !rows.some(c => c.session === player.previousSession),
         'Player reconnection is missing');
  const {before, after, help} = data;
  const observed = [before, after, help, help?.ack];
  assert(observed.every(e => e && hashed(e.eventId)) &&
         new Set(observed.map(e => e.eventId)).size === 4, 'Event identifiers must differ');
  const master = rows.find(c => c.role === 'master');
  for (const event of [before, after]) {
    const receivers = rows.filter(c => c !== master).map(c =>
      event === before && c === player ? player.previousSession : c.session).sort();
    assert(event.from === master.session && isDeepStrictEqual(event.to, receivers),
           'Both peers must receive each Master turn');
  }
  assert(rows.some(c => c.session === help.from) && rows.some(c => c.session === help.to) &&
         help.from !== help.to && hashed(help.match) && help.ack.match === help.match &&
         help.ack.from === help.to && help.ack.to === help.from, 'Missing acknowledged cross-client combat help');
}

function verify(receipt, binding, publicKey) {
  const raw = Buffer.from(receipt.body, 'base64');
  const signature = Buffer.from(receipt.signature, 'base64');
  assert(raw.length < 16000 && signature.length === 64 && crypto.verify(null, raw, publicKey, signature),
         'Untrusted staging receipt');
  validate(JSON.parse(raw.toString('utf8')), binding);
}

function identity(client) {
  return {room:client.room, rawSession:client.rawSession, session:client.session,
          generation:client.generation, at:Date.now()};
}

function watchSession(client, url, hash) {
  const pending = new WeakMap();
  const listener = observe(client, url, hash);
  client.page.on('request', request => pending.set(request, identity(client)));
  client.page.on('response', response => {
    const started = pending.get(response.request());
    if (!started) return;
    listener(response, started).catch(() => { client.invalid = true; });
  });
}

function observe(client, url, hash) {
  return async (response, started = identity(client)) => {
    const current = () => client.generation === started.generation &&
      client.rawSession === started.rawSession && client.room === started.room;
    const address = new URL(response.url());
    if (!current() || address.origin !== url || !response.ok() || response.request().method() === 'OPTIONS') return;
    const endpoint = address.pathname.slice('/rest/v1/'.length);
    if (!address.pathname.startsWith('/rest/v1/')) return;
    if (endpoint === 'oculum_room_events') {
      if (!started.session || address.searchParams.get('room_id') !== 'eq.' + started.room) return;
      const body = await response.json();
      if (!current() || client.session !== started.session) return;
      for (const row of Array.isArray(body) ? body : [body]) {
        const id = row?.id || address.searchParams.get('id')?.replace(/^eq\./, '');
        if (id && client.session && events.has(row?.event) &&
            (row.event === 'initiative_shared' || helpIdentity(row.event, row.payload, hash))) {
          client.received.set(hash(id), started.session);
        }
      }
      return;
    }
    if (!['rpc/oculum_touch_room_session', 'rpc/oculum_room_presence', 'rpc/oculum_emit_room_event'].includes(endpoint)) return;
    const request = response.request().postDataJSON();
    if (!request?.p_room) return;
    if (endpoint === 'rpc/oculum_touch_room_session' && request.p_session) {
      // This RPC only succeeds for an approved member. The authenticated
      // userId and role are supplied by the subsequent server presence RPC.
      if (client.room && client.room !== request.p_room) client.invalid = true;
      if (request.p_session !== client.rawSession || request.p_room !== client.room) {
        client.generation = (client.generation || 0) + 1;
        client.session = undefined;
        client.peers = [];
        client.sent.clear();
        client.received.clear();
      }
      client.room = request.p_room;
      client.rawSession = request.p_session;
    } else if (request.p_room === client.room && endpoint === 'rpc/oculum_room_presence') {
      const roster = await response.json();
      if (!current()) return;
      const own = roster.find(row => row.sessionId === started.rawSession);
      if (!own?.userId || !own.role) return;
      if (client.account && client.account !== hash(own.userId)) client.invalid = true;
      client.account = hash(own.userId);
      client.session = hash(own.sessionId);
      client.role = own.role;
      client.peers = roster.filter(row => row.sessionId && row.userId).map(row => hash(row.sessionId));
    } else if (request.p_room === client.room && endpoint === 'rpc/oculum_emit_room_event' &&
               started.session && request.p_session === started.rawSession && events.has(request.p_event)) {
      const id = await response.json();
      if (!current() || client.session !== started.session) return;
      const match = helpIdentity(request.p_event, request.p_payload, hash);
      if (typeof id === 'string' && id && client.session && (request.p_event === 'initiative_shared' || match))
        client.sent.set(hash(id), {type: request.p_event, from: started.session, match, at: started.at});
    }
  };
}

async function collect(input, target, settings) {
  const {origin, binding} = input;
  assert(/^http:\/\/127\.0\.0\.1:\d+$/.test(origin) && binding.stagingDigest === digest(settings.url),
         'Missing isolated build');
  const chromium = require('playwright').chromium;
  const browsers = [], clients = [];
  const random = crypto.randomBytes(32);
  const hash = value => crypto.createHmac('sha256', random).update(value).digest('hex');
  const started = Date.now();
  try {
    for (let i = 0; i < 3; i++) {
      const browser = await chromium.launch({headless: false});
      browsers.push(browser);
      const context = await browser.newContext({serviceWorkers: 'block', acceptDownloads: false});
      await context.route('**/*', route => {
        const url = new URL(route.request().url());
        if (url.origin === origin || url.origin === settings.url) return route.continue();
        return route.abort('blockedbyclient');
      });
      await context.routeWebSocket(/.*/, ws => {
        if (new URL(ws.url()).origin === settings.url.replace(/^https:/, 'wss:')) ws.connectToServer();
        else return ws.close();
      });
      const page = await context.newPage();
      const client = {page, interactions: 0, peers: [], sent: new Map(), received: new Map()};
      clients.push(client);
      await page.exposeFunction('oculumQaInteraction', () => { client.interactions++; });
      await page.addInitScript(() => document.addEventListener('pointerdown', e => {
        if (e.isTrusted) void window.oculumQaInteraction();
      }, true));
      watchSession(client, settings.url, hash);
      page.on('pageerror', () => { client.invalid = true; });
      await page.goto(origin, {waitUntil:'domcontentloaded'});
      await page.locator('flutter-view, flt-glass-pane').first().waitFor({state:'attached', timeout:120000});
    }
    console.log('Use staging only. Join one new room as Master, Co-Master and Player. Share a turn with both peers.');
    let before, previousSession, rejoined;
    while (Date.now() - started < 30 * 60 * 1000) {
      await delay(500);
      assert(clients.every(c => !c.invalid && !c.page.isClosed() && new URL(c.page.url()).origin === origin),
             'A client changed room/account, closed or reported an error');
      const master = clients.find(c => c.role === 'master');
      const player = clients.find(c => c.role === 'player');
      const co = clients.find(c => c.role === 'coMaster');
      if (!master || !co || !player || !clients.every(c => c.room === master.room && c.interactions &&
          clients.every(peer => c.peers.includes(peer.session)))) continue;
      const turn = [...master.sent].find(([id, event]) => event.type === 'initiative_shared' &&
          event.from === master.session && event.at > (rejoined || started) &&
          co.received.get(id) === co.session && player.received.get(id) === player.session);
      if (!before && turn) {
        before = {eventId: turn[0], from: master.session, to: [co.session, player.session].sort()};
        previousSession = player.session;
        console.log('First shared turn observed. Reload Player and reconnect the same account to the same room.');
      } else if (before && !rejoined && player.session !== previousSession) {
        rejoined = Date.now();
        console.log('Player reconnected. Share a new turn and send combat help across clients.');
      } else if (rejoined && turn) {
        const help = matchedHelp(clients, rejoined);
        if (!help) continue;
        const data = {binding, room: hash(master.room), before, help,
          after: {eventId: turn[0], from: master.session, to: [co.session, player.session].sort()},
          clients: clients.map(c => ({account:c.account, role:c.role, interactions:c.interactions,
            session:c.session, ...(c === player ? {previousSession} : {})}))};
        validate(data, binding);
        const bytes = Buffer.from(JSON.stringify(data));
        const record = {body:bytes.toString('base64'), signature:crypto.sign(null, bytes, settings.privateKey).toString('base64')};
        verify(record, binding, settings.publicKey);
        fs.writeFileSync(target, JSON.stringify(record), {flag:'wx', mode:0o600});
        return;
      }
    }
    throw new Error('Insufficient online observations');
  } finally {
    await Promise.allSettled(browsers.map(browser => browser.close()));
  }
}

async function main() {
  const mode = process.argv[2];
  assert(['preflight', 'collect', 'verify'].includes(mode), 'Invalid operation');
  const settings = configuration(mode !== 'verify');
  if (mode === 'preflight') {
    assert(fs.existsSync(require('playwright').chromium.executablePath()), 'Install Playwright Chromium');
    return;
  }
  const input = JSON.parse(fs.readFileSync(0, 'utf8'));
  if (mode === 'collect') return collect(input, process.argv[3], settings);
  verify(JSON.parse(process.env.OCULUM_QA_ONLINE_RECEIPT), input, settings.publicKey);
}

module.exports = {observe, matchedHelp, watchSession};
if (require.main === module) main().catch(() => {
  console.error('Staging QA failed. Check the station configuration, source binding and independent client observations.');
  process.exitCode = 1;
});
