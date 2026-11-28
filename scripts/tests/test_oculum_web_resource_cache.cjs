const assert = require('node:assert/strict');
const {createHash, webcrypto} = require('node:crypto');
const {readFileSync} = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const project = 'https://example.test/Oculum/';
const oldCommit = 'a'.repeat(40);
const newCommit = 'c'.repeat(40);
const entries = {
  [oldCommit]: {'assets/still.webp': 'same illustration', 'main.dart.js': 'old code'},
  [newCommit]: {'assets/still.webp': 'same illustration', 'main.dart.js': 'new code'},
};
const workerPaths = ['web/oculum_resource_worker.js', '.github/pages-delivery/oculum_resource_worker.js'];
const rowFor = text => [createHash('sha256').update(text).digest('hex'), Buffer.byteLength(text)];
const offloadedImage = 'assets/assets/oculum/home_art_webp/fixture.webp';

function fixture(workerPath = workerPaths[0], cacheAvailable = true, serveRawImage = false) {
  const source = readFileSync(path.join(__dirname, '../..', workerPath), 'utf8');
  const storage = new Map();
  const calls = [];
  const failures = new Set();
  const caches = {
    async open(name) {
      if (!cacheAvailable) throw new Error('Storage disabled');
      if (!storage.has(name)) storage.set(name, new Map());
      const bucket = storage.get(name);
      return {
        match: async key => bucket.get(String(key))?.clone(),
        put: async (key, value) => { bucket.set(String(key), value.clone()); },
        delete: async key => bucket.delete(String(key)),
      };
    },
  };
  const fetch = async (input, options) => {
    const url = new URL(input.url || input);
    calls.push(url.href);
    const relative = url.pathname.slice(new URL(project).pathname.length);
    const commit = url.searchParams.get('v');
    if (relative === 'oculum-resources.json' && entries[commit]) {
      const files = Object.fromEntries(Object.entries(entries[commit]).map(([key, text]) => [key, rowFor(text)]));
      if (serveRawImage) files[offloadedImage] = [...rowFor('offloaded WebP'), 'github-raw'];
      return Response.json({commit, files});
    }
    if (serveRawImage && url.hostname === 'raw.githubusercontent.com') {
      assert.equal(url.pathname, `/Mich369/Oculum/${newCommit}/${offloadedImage.slice(7)}`);
      assert.equal(options.credentials, 'omit');
      return new Response('offloaded WebP');
    }
    return new Response(failures.has(relative) ? 'corrupt' : entries[commit]?.[relative] || 'original passthrough');
  };
  function reopen() {
    const handlers = new Map();
    const self = {
      registration: {scope: project},
      addEventListener: (name, handler) => handlers.set(name, handler),
    };
    vm.runInNewContext(source, {self, caches, URL, fetch, Response, crypto: webcrypto});
    return {
      async assign(id, commit) {
        let result, pending;
        handlers.get('message')({
          source: {id, url: project},
          data: {type: 'oculum-release', commit, rawImages: serveRawImage},
          ports: [{postMessage: value => { result = value; }}],
          waitUntil: promise => { pending = promise; },
        });
        await pending;
        assert.equal(result, serveRawImage ? 'oculum-github-raw-v1' : true);
      },
      get(id, path, options) {
        let pending;
        handlers.get('fetch')({
          clientId: id,
          request: new Request(new URL(path, project), options),
          respondWith: promise => { pending = promise; },
        });
        return pending;
      },
    };
  }
  return {reopen, calls, failures, storage};
}

test('two releases reuse identical bytes even after worker restart and skip directly to the target', async () => {
  const f = fixture();
  const previous = f.reopen();
  await previous.assign('old', oldCommit);
  assert.equal(await (await previous.get('old', 'assets/still.webp')).text(), 'same illustration');
  assert.equal(await (await previous.get('old', 'main.dart.js')).text(), 'old code');
  const next = f.reopen();
  await next.assign('new', newCommit);
  assert.equal(await (await next.get('new', 'assets/still.webp')).text(), 'same illustration');
  assert.equal(await (await next.get('new', 'main.dart.js')).text(), 'new code');
  assert.equal(await (await next.get('old', 'main.dart.js')).text(), 'old code');
  assert.equal(f.calls.filter(url => url.includes('still.webp')).length, 1);
  assert.equal(f.calls.filter(url => url.includes('main.dart.js')).length, 2);
  assert.equal(f.calls.filter(url => url.includes('oculum-resources.json')).length, 2);
});

test('a failed hash serves no mismatching code and lets the correct result be fetched later', async () => {
  const f = fixture();
  const w = f.reopen();
  await w.assign('new', newCommit);
  f.failures.add('main.dart.js');
  assert.equal((await w.get('new', 'main.dart.js')).status, 503);
  f.failures.delete('main.dart.js');
  assert.equal(await (await w.get('new', 'main.dart.js')).text(), 'new code');
  assert.equal(f.calls.filter(url => url.includes('main.dart.js')).length, 2);
});

test('login returns, cross-origin requests and authenticated or partial responses bypass the asset cache', async () => {
  const f = fixture();
  const w = f.reopen();
  await w.assign('new', newCommit);
  assert.equal(w.get('new', '?code=temporary'), undefined);
  assert.equal(w.get('new', 'https://backend.example.test/assets/private'), undefined);
  assert.equal(w.get('new', 'assets/still.webp', {headers: {Authorization: 'test'}}), undefined);
  assert.equal(w.get('new', 'assets/still.webp', {headers: {Range: 'bytes=0-24'}}), undefined);
  assert.equal(f.calls.length, 1);
});

for (const workerPath of workerPaths) {
  test(`${workerPath}: a corrupt persisted index is replaced`, async () => {
    const f = fixture(workerPath);
    await f.reopen().assign('first', newCommit);
    const url = new URL(`oculum-resources.json?v=${newCommit}`, project).href;
    const metadata = [...f.storage.values()].find(bucket => bucket.has(url));
    assert.ok(metadata);
    metadata.set(url, new Response('{"commit":'));

    const w = f.reopen();
    await w.assign('second', newCommit);
    assert.equal(await (await w.get('second', 'main.dart.js')).text(), 'new code');
    assert.equal(f.calls.filter(call => call === url).length, 2);

    await f.reopen().assign('third', newCommit);
    assert.equal(f.calls.filter(call => call === url).length, 2);
  });

  test(`${workerPath}: a blocked cache still allows the worker to serve verified bytes`, async () => {
    const f = fixture(workerPath, false);
    const w = f.reopen();
    await w.assign('local', newCommit);
    assert.equal(await (await w.get('local', 'main.dart.js')).text(), 'new code');
  });

  test(`${workerPath}: simultaneous requests share one download`, async () => {
    const f = fixture(workerPath);
    const w = f.reopen();
    await w.assign('tab-one', newCommit);
    await w.assign('tab-two', newCommit);
    const responses = await Promise.all([
      w.get('tab-one', 'assets/still.webp'), w.get('tab-two', 'assets/still.webp'),
    ]);
    assert.deepEqual(await Promise.all(responses.map(response => response.text())), [
      'same illustration', 'same illustration',
    ]);
    assert.equal(f.calls.filter(url => url.includes('still.webp')).length, 1);
  });
}

test('Pages can serve offloaded images even when Cache Storage is blocked', async () => {
  const f = fixture(workerPaths[1], false, true);
  const w = f.reopen();
  await w.assign('pages', newCommit);
  const image = await w.get('pages', offloadedImage);
  assert.equal(image.headers.get('Content-Type'), 'image/webp');
  assert.equal(await image.text(), 'offloaded WebP');
  assert.equal(f.calls.filter(url => url.includes('raw.githubusercontent.com')).length, 1);
});
