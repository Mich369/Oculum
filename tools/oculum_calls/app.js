import {CallMedia} from './media.js';

const nodes = new Map([...document.querySelectorAll('[id]')].map(n=>[n.id,n]));
const $ = id => nodes.get(id);
const stage = $('stage'), tiles = $('tiles'), dock = $('dock');
const history = new Map(), unread = new Set(), drafts = new Map(), streams = new Map();
let socket, self, rooms = [], users = [], selected, active, target, incoming, media, popup, pinned;
let timeout, ringTimeout, pendingOpen, browse = false;
const pendingMessages = new Map();
function el(tag, text, cls) {
  const node = document.createElement(tag);
  if (text) node.textContent = text;
  if (cls) node.className = cls;
  return node;
}
function notice(text) {
  clearTimeout(timeout);
  $('notice').textContent = text;
  $('notice').hidden = false;
  timeout = setTimeout(() => $('notice').hidden = true, 4300);
}
function send(type, data) {
  if (socket?.readyState === WebSocket.OPEN) {
    socket.send(JSON.stringify({type, ...data}));
    return true;
  }
  notice('Connessione assente.');
  return false;
}
const room = id => rooms.find(r => r.id === id);
const user = id => users.find(u => u.id === id)?.name || 'Ospite';
const nameOf = r => r.kind === 'dm' ? user(r.members.find(id => id !== self)) : r.name;
function button(label, fn) {
  const node = el('button', label);
  node.onclick = fn;
  return node;
}
function showMenu(open) {
  browse = open;
  document.body.classList.toggle('browse', open);
}
function sidebar() {
  $('who').textContent = user(self);
  $('people').replaceChildren(...users.filter(u => u.id !== self).map(u =>
    button(u.name, () => send('create', {kind:'dm', members:[u.id]}))));
  $('rooms').replaceChildren(...rooms.map(r => {
    const b = button((r.kind === 'dm' ? '@ ' : '# ') + nameOf(r), () => openRoom(r.id));
    b.classList.toggle('active', r.id === selected);
    b.classList.toggle('unread', unread.has(r.id));
    b.classList.toggle('live', !!r.active.length);
    return b;
  }));
  $('new').disabled = users.length < 2;
  $('status').textContent = users.length + ' in linea · Locale';
}
function messages() {
  const entries = history.get(selected) || [];
  const nodes = entries.map(m => {
    const item = el('article');
    item.append(el('strong',m.author), el('small',new Date(m.at).toLocaleTimeString('it-IT',{hour:'2-digit',minute:'2-digit'})), el('p',m.text));
    return item;
  });
  const box = $('history');
  box.replaceChildren(...(nodes.length ? nodes : [el('p','Scrivi il primo messaggio.','hint')]));
  box.scrollTop = box.scrollHeight;
}
function openRoom(id) {
  if (!room(id)) return;
  if (selected) drafts.set(selected, $('draft').value);
  selected = id;
  unread.delete(id);
  $('draft').value = drafts.get(id) || '';
  showMenu(false);
  sidebar();
  messages();
  view();
}
function view() {
  const r = room(selected);
  $('welcome').hidden = !!r;
  $('conversation').hidden = !r;
  if (r) {
    $('subject').textContent = nameOf(r);
    $('members').textContent = r.members.map(user).join(' · ');
    $('join').hidden = active === selected;
    $('join').textContent = r.active.length ? 'Partecipa' : 'Chiama';
  }
  if (active && !popup) {
    if (!r) openRoom(active);
    if (stage.parentNode !== dock) dock.append(stage);
  }
  stage.hidden = !active;
  if (active) {
    $('topic').textContent = nameOf(room(active));
    drawTiles();
  }
}
function showCall(id, notify) {
  if (!room(id)) return;
  if (active && active !== id) {
    if (!confirm('Terminare la chiamata attuale e passare alla nuova?')) return;
    leave();
  }
  openRoom(id);
  if (active === id) return;
  target = id;
  send('join', {room:id});
  if (notify) send('ring', {room:id});
}
function reply(accepted) {
  const ring = incoming;
  clearTimeout(ringTimeout);
  $('incoming').hidden = true;
  $('caller').textContent = '';
  incoming = null;
  if (accepted && ring && room(ring.room)?.active.includes(ring.from)) showCall(ring.room,false);
}
function updateLobby(data) {
  users = data.users;
  rooms = data.rooms;
  for (const map of [history, drafts, unread, pendingMessages]) for (const key of map.keys()) if (!room(key)) map.delete(key);
  if (incoming && !room(incoming.room)?.active.includes(incoming.from)) reply(false);
  if (selected && !room(selected)) {
    selected = null;
    $('draft').value = '';
    $('history').replaceChildren();
    showMenu(true);
  }
  if (active && !room(active)?.active.includes(self)) cleanupCall();
  if (pendingOpen && room(pendingOpen)) {
    const id = pendingOpen;
    pendingOpen = null;
    openRoom(id);
  }
  const joined = room(target);
  if (joined?.active.includes(self)) {
    active = target;
    target = null;
    const current = active;
    const client = new CallMedia({
      send: (to,payload) => media === client && send('signal',{room:current,to,payload}),
      onStream(id,stream) {
        if (media !== client) return;
        if (id === self) {
          const live = kind => !!stream?.getTracks().some(t => t.kind === kind && t.readyState === 'live');
          setDeviceButton($('cam'), live('video'));
          setDeviceButton($('mic'), live('audio'));
        }
        stream ? streams.set(id,stream) : streams.delete(id);
        drawTiles();
      },
      onState(id,state) {
        if (media === client && state === 'failed') $('mediaNote').textContent = 'Connessione interrotta con ' + user(id) + '.';
      },
      onError() { if (media === client) $('mediaNote').textContent = 'Verifica i dispositivi e i permessi del browser.'; }
    });
    media = client;
    reply(false);
  }
  if (active) media.setPeers(self, room(active).active.filter(id => id !== self));
  sidebar();
  view();
}
function drawTiles() {
  const ids = room(active)?.active || [];
  if (!ids.includes(pinned)) pinned = null;
  $('grid').hidden = !pinned;
  tiles.classList.toggle('single', !!pinned || ids.length === 1);
  for (const old of [...tiles.children]) {
    if (!ids.includes(old.dataset.id)) {
      old.querySelector('video').srcObject = null;
      old.remove();
    }
  }
  for (const id of ids) {
    let tile = [...tiles.children].find(t => t.dataset.id === id);
    if (!tile) {
      tile = el('div',null,'tile');
      tile.dataset.id = id;
      const video = el('video');
      video.autoplay = true;
      video.playsInline = true;
      video.muted = id === self;
      const label = user(id) + (id === self ? ' · Tu' : '');
      const pin = button('Fissa', () => {pinned = id; drawTiles()});
      pin.setAttribute('aria-label','Fissa ' + user(id));
      tile.append(el('span', user(id).slice(0,1).toUpperCase(),'avatar'), video, el('span',label,'label'),pin);
      tiles.append(tile);
    }
    const video = tile.querySelector('video');
    const stream = streams.get(id) || null;
    if (video.srcObject !== stream) video.srcObject = stream;
    if (stream) video.play().catch(() => {
      if (active && video.srcObject === stream) $('mediaNote').textContent = 'Tocca il video per ascoltare.';
    });
    video.onclick = () => video.play().then(() => $('mediaNote').textContent = '').catch(() => {});
    tile.hidden = !!pinned && pinned !== id;
    tile.querySelector('button').hidden = !!pinned || ids.length === 1;
  }
}
function setDeviceButton(b, on) {
  b.setAttribute('aria-pressed',String(on));
  b.textContent = (on ? 'Spegni ' : 'Attiva ') + (b === $('mic') ? 'microfono' : 'webcam');
}
async function toggleDevice(btn, method) {
  if (!media || btn.disabled) return;
  const client = media;
  btn.disabled = true;
  $('mediaNote').textContent = '';
  try {
    const on = await client[method](btn.getAttribute('aria-pressed') !== 'true');
    if (client === media) setDeviceButton(btn,on);
  } finally { if (client === media) btn.disabled = false; }
}
function returnStage() {
  const away = popup;
  popup = null;
  dock.append(stage);
  $('pop').textContent = 'Stacca';
  $('full').textContent = 'Ingrandisci';
  if (away && !away.closed) away.close();
}
async function detach() {
  if (popup) return returnStage();
  const client = media;
  let away;
  try {
    away = window.documentPictureInPicture ?
      await window.documentPictureInPicture.requestWindow({width:740,height:520}) :
      window.open('', '_blank', 'popup,width=740,height=520,resizable=yes');
  } catch {
    away = window.open('', '_blank', 'popup,width=740,height=520,resizable=yes');
  }
  if (!away) return notice('Consenti la finestra della chiamata nel browser.');
  if (client !== media || !active) { away.close(); return; }
  popup = away;
  away.document.title = 'Oculum · ' + nameOf(room(active));
  // A blank window may not fetch subresources under the loopback origin
  // policy. Construct its sheet inside its own document before moving the call.
  try {
    const css = new away.CSSStyleSheet();
    css.replaceSync([...document.styleSheets[0].cssRules].map(r => r.cssText).join('\n'));
    away.document.adoptedStyleSheets = [css];
    if (!css.cssRules.length) throw new Error('Empty call stylesheet');
  } catch {
    popup = null;
    away.close();
    notice('La finestra separata non è disponibile in questo browser.');
    return;
  }
  away.document.body.className = 'detached';
  $('pop').textContent = 'Riaggancia finestra';
  away.document.body.append(stage);
  away.addEventListener('pagehide', () => {
    if (popup === away) {
      popup = null;
      dock.append(stage);
      $('full').textContent = 'Ingrandisci';
      $('pop').textContent = 'Stacca';
    }
  },{once:true});
}
function cleanupCall() {
  active = target = pinned = null;
  const previous = media;
  media = null;
  previous?.close();
  for (const video of tiles.querySelectorAll('video')) video.srcObject = null;
  tiles.replaceChildren();
  streams.clear();
  stage.hidden = true;
  if (popup) returnStage();
  for (const b of [$('mic'),$('cam')]) {
    b.disabled = false;
    setDeviceButton(b,false);
  }
  if (stage.ownerDocument.fullscreenElement) stage.ownerDocument.exitFullscreen().catch(() => {});
  $('mediaNote').textContent = '';
}
function leave() {
  if (active || target) send('leave',{room:active || target});
  cleanupCall();
  view();
}
function handle(m) {
  switch (m.type) {
    case 'welcome':
      self = m.self;
      $('signin').hidden = true;
      $('exit').hidden = $('invite').hidden = false;
      $('intro').textContent = 'Scegli una persona per scriverle in privato oppure crea un gruppo con il pulsante ＋.';
      showMenu(true);
      break;
    case 'created':
      if (room(m.room)) openRoom(m.room);
      else pendingOpen = m.room;
      break;
    case 'lobby': updateLobby(m); break;
    case 'message': {
      if (!room(m.room)) return;
      // Clear only the exact draft acknowledged by the relay. The author
      // may already be typing a follow-up or have switched conversations.
      const sent = pendingMessages.get(m.room);
      if (m.from === self && sent?.trim() === m.text) {
        pendingMessages.delete(m.room);
        if (drafts.get(m.room) === sent) drafts.delete(m.room);
        if (selected === m.room && $('draft').value === sent) $('draft').value = '';
      }
      const list = history.get(m.room) || [];
      list.push({...m,author:user(m.from)});
      if (list.length > 200) list.shift();
      history.set(m.room,list);
      if (m.room === selected && !browse) messages();
      else { unread.add(m.room);sidebar(); }
      break;
    }
    case 'ring':
      if (!room(m.room)?.active.includes(m.from) || active === m.room) return;
      reply(false);
      incoming = {room:m.room, from:m.from};
      $('caller').textContent = user(m.from) + ' ti chiama · ' + nameOf(room(m.room));
      $('incoming').hidden = false;
      ringTimeout = setTimeout(() => reply(false),30000);
      break;
    case 'signal':
      if (media && m.room === active && room(active)?.active.includes(m.from)) {
        Promise.resolve(media.receive(m.from,m.payload)).catch(() => notice('Collegamento multimediale interrotto.'));
      }
      break;
    case 'error':
      if (!self) endSession();
      if (m.room) pendingMessages.delete(m.room);
      notice(m.message);
      break;
  }
}
function endSession() {
  // Clear the page immediately, including when it enters the back-forward
  // cache. A late frame or close from this socket must not affect a new login.
  const previous = socket;
  socket = null;
  if (previous) {
    previous.onmessage = previous.onopen = previous.onclose = null;
    previous.close();
  }
  cleanupCall();
  reply(false);
  clearTimeout(timeout);
  $('notice').hidden = true;
  history.clear(); drafts.clear(); unread.clear(); pendingMessages.clear();
  rooms = [];users = [];self = selected = pendingOpen = null;
  for (const id of ['username','roomname','draft']) $(id).value = '';
  for (const id of ['who','subject','members','topic','notice']) $(id).textContent = '';
  for (const id of ['history','choices','people','rooms']) $(id).replaceChildren();
  $('group').close();
  $('exit').hidden = $('invite').hidden = true;
  $('signin').hidden = false;
  $('status').textContent = 'Disconnesso';
  $('intro').textContent = 'La sessione è terminata. Entra per ricominciare.';
  $('new').disabled = true;
  showMenu(false);
  view();
}
$('signin').onsubmit = e => {
  e.preventDefault();
  const name = $('username').value.trim();
  if (!name || socket) return;
  socket = new WebSocket('ws://' + location.host + '/socket');
  socket.onopen = () => send('hello',{name});
  socket.onmessage = e => handle(JSON.parse(e.data));
  socket.onclose = endSession;
};
$('compose').onsubmit = e => {
  e.preventDefault();
  const text = $('draft').value.trim();
  const draft = $('draft').value;
  if (!text || !selected || pendingMessages.has(selected)) return;
  if (send('message',{room:selected,text})) pendingMessages.set(selected, draft);
};
$('new').onclick = () => {
  $('roomname').value = '';
  $('choices').replaceChildren(...users.filter(u => u.id !== self).map(u => {
    const label = el('label'), box = el('input');
    box.type = 'checkbox';box.value = u.id;
    label.append(box,document.createTextNode(u.name));
    return label;
  }));
  $('group').showModal();
};
$('create').onsubmit = e => {
  e.preventDefault();
  const members = [...$('choices').querySelectorAll('input:checked')].map(c=>c.value);
  const name = $('roomname').value.trim();
  if (!name || !members.length || members.length > 5) {
    $('choices').querySelector('input').setCustomValidity('Scegli da una a cinque persone e inserisci un nome.');
    $('create').reportValidity();
    $('choices').querySelector('input').setCustomValidity('');
    return;
  }
  send('create',{kind:'group',members,name});
  $('group').close();
};
$('cancel').onclick = () => $('group').close();
$('invite').onclick = () => window.open('/','_blank','noopener');
$('exit').onclick = endSession;
$('back').onclick = () => showMenu(true);
$('join').onclick = () => showCall(selected, !room(selected).active.length);
$('accept').onclick = () => reply(true);
$('refuse').onclick = () => reply(false);
$('ring').onclick = () => send('ring',{room:active});
$('hang').onclick = leave;
$('mic').onclick = () => toggleDevice($('mic'),'setMic');
$('cam').onclick = () => toggleDevice($('cam'),'setCamera');
$('grid').onclick = () => {pinned = null;drawTiles()};
$('pop').onclick = detach;
$('full').onclick = async () => {
  const d = stage.ownerDocument;
  try {
    if (d.fullscreenElement) await d.exitFullscreen();
    else await stage.requestFullscreen();
  } catch { $('mediaNote').textContent = 'Ridimensiona la finestra trascinandone il bordo.'; }
};
stage.addEventListener('fullscreenchange', () => {
  $('full').textContent = stage.ownerDocument.fullscreenElement ? 'Riduci' : 'Ingrandisci';
});
window.addEventListener('pagehide', endSession);
