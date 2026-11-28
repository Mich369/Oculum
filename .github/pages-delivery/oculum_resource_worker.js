'use strict';

const scope = new URL(self.registration.scope);
const assetCache = `oculum-static-sha256-1:${scope.pathname}`;
const metadataCache = `oculum-static-revisions-2:${scope.pathname}`;
const rawImagePath = /^assets\/assets\/oculum\/(?:home_art_webp|home_art_authored)\/[a-zA-Z0-9_-][a-zA-Z0-9_.-]*\.webp$/;
const revisions = new Map();
const manifests = new Map();
const downloads = new Map();
const validCommit = value => typeof value === 'string' && /^[0-9a-f]{40}$/.test(value);
const scopedUrl = path => new URL(path, scope);

self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));

async function manifestFiles(response, commit) {
  if (!response.ok) throw new Error('Manifest unavailable');
  const parsed = await response.json();
  if (parsed?.commit !== commit || !parsed.files || typeof parsed.files !== 'object' || Array.isArray(parsed.files)) {
    throw new Error('Manifest revision mismatch');
  }
  return parsed.files;
}

function manifestFor(commit) {
  if (!manifests.has(commit)) {
    const request = scopedUrl(`oculum-resources.json?v=${commit}`);
    const task = (async () => {
      const cache = await caches.open(metadataCache).catch(() => null);
      const saved = await cache?.match(request).catch(() => null);
      if (saved) {
        try { return await manifestFiles(saved, commit); }
        catch (_) { await cache.delete(request).catch(() => {}); }
      }
      const response = await fetch(request, {
        cache: 'no-cache', credentials: 'omit', redirect: 'error',
      });
      const files = await manifestFiles(cache ? response.clone() : response, commit);
      await cache?.put(request, response).catch(() => {});
      return files;
    })();
    manifests.set(commit, task);
    task.catch(() => manifests.delete(commit));
  }
  return manifests.get(commit);
}

const clientMarker = id => scopedUrl(`__oculum_worker_client__/${encodeURIComponent(id)}`);

self.addEventListener('message', event => {
  const {type, commit, rawImages} = event.data || {};
  const source = event.source;
  if (type !== 'oculum-release' || !validCommit(commit) || !source?.id ||
      !source.url.startsWith(scope.href) || !event.ports[0]) return;
  event.waitUntil((async () => {
    try {
      const files = await manifestFor(commit);
      if (rawImages && !Object.entries(files).some(([path, entry]) =>
        rawImagePath.test(path) && entry?.[2] === 'github-raw')) throw new Error('Image manifest missing');
      revisions.set(source.id, commit);
      const cache = await caches.open(metadataCache).catch(() => null);
      await cache?.put(clientMarker(source.id), new Response(commit)).catch(() => {});
      event.ports[0].postMessage(rawImages ? 'oculum-github-raw-v1' : true);
    } catch (_) {
      event.ports[0].postMessage(false);
    }
  })());
});

async function revisionOf(clientId) {
  if (revisions.has(clientId)) return revisions.get(clientId);
  const cache = await caches.open(metadataCache);
  const saved = await cache.match(clientMarker(clientId));
  const commit = await saved?.text();
  if (!validCommit(commit)) return null;
  revisions.set(clientId, commit);
  return commit;
}

async function readResource(request, url, clientId) {
  const commit = await revisionOf(clientId).catch(() => null);
  if (commit === null || (url.search && url.search !== `?v=${commit}`)) return fetch(request);
  const files = await manifestFor(commit).catch(() => null);
  const relative = url.pathname.slice(scope.pathname.length);
  const pair = files && Object.hasOwn(files, relative) ? files[relative] : null;
  if (!Array.isArray(pair) || !/^[0-9a-f]{64}$/.test(pair[0]) ||
      !Number.isSafeInteger(pair[1]) || pair[1] < 0 || pair[1] > 24 * 1024 * 1024) {
    return fetch(request);
  }
  const [digest, size, host] = pair;
  const useRawImage = host === 'github-raw';
  if (useRawImage && !rawImagePath.test(relative)) return new Response(null, {status: 503});
  const extension = /\.([A-Za-z0-9]+)$/.exec(relative)?.[1] || 'bin';
  const key = scopedUrl(`__oculum_worker_content__/${digest}.${extension}`);
  const cache = await caches.open(assetCache).catch(() => null);
  const cached = await cache?.match(key).catch(() => null);
  if (cached) return cached;
  const requestKey = `${commit}:${relative}`;
  if (!downloads.has(requestKey)) {
    downloads.set(requestKey, fetchVerifiedResource(url, relative, commit, digest, size, useRawImage, cache, key)
      .finally(() => downloads.delete(requestKey)));
  }
  return (await downloads.get(requestKey)).clone();
}

async function fetchVerifiedResource(url, relative, commit, digest, size, useRawImage, cache, key) {
  let response;
  if (useRawImage) {
    const raw = `https://raw.githubusercontent.com/Mich369/Oculum/${commit}/${relative.slice(7)}`;
    response = await fetch(raw, {
      mode: 'cors', credentials: 'omit', redirect: 'error', referrerPolicy: 'no-referrer',
    }).catch(() => null);
    if (response?.status !== 200) return new Response(null, {status: 503});
  } else {
    url.searchParams.set('v', commit);
    response = await fetch(url, {cache: 'no-cache', credentials: 'omit', redirect: 'error'});
    if (response.status !== 200) return response;
  }
  const bytes = await response.clone().arrayBuffer();
  const raw = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
  const actual = Array.from(raw, byte => byte.toString(16).padStart(2, '0')).join('');
  if (bytes.byteLength !== size || actual !== digest) {
    return new Response('Oculum: risorsa ancora in aggiornamento.', {status: 503});
  }
  const verified = useRawImage ? new Response(bytes, {headers: {'Content-Type': 'image/webp'}}) : response;
  await cache?.put(key, verified.clone()).catch(() => {});
  return verified;
}

self.addEventListener('fetch', event => {
  const {clientId, request} = event;
  const url = new URL(request.url);
  if (!clientId || request.method !== 'GET' || request.mode === 'navigate' ||
      request.headers.has('Authorization') || request.headers.has('Range') ||
      url.origin !== scope.origin || !url.pathname.startsWith(scope.pathname)) return;
  const relative = url.pathname.slice(scope.pathname.length);
  if (!relative.startsWith('assets/') && !relative.startsWith('canvaskit/') &&
      !/^main\.dart(?:\.js_\d+\.part)?\.(?:js|mjs|wasm)$/.test(relative)) return;
  event.respondWith(readResource(request, url, clientId));
});
