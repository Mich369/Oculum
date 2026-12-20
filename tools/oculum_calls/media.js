// One peer connection per member. The relay authenticates the sender and
// supplies the membership list. Session IDs only disambiguate reconnects.
export class CallMedia {
  #peers = new Map();
  #opening = new Map();
  #local = null;
  #self = null;
  #closed = false;
  #send;
  #onStream;
  #onState;
  #onError;

  constructor({send, onStream, onState, onError}) {
    this.#send = send;
    this.#onStream = onStream;
    this.#onState = onState;
    this.#onError = onError;
  }

  setPeers(selfId, ids) {
    if (this.#closed) return;
    if (this.#self !== null && selfId !== this.#self) this.#reset();
    this.#self = selfId;
    if (!selfId) return;
    const members = new Set(ids);
    members.delete(selfId);
    for (const peer of this.#peers.values()) {
      if (!members.has(peer.id)) this.#drop(peer);
    }
    for (const id of members) {
      if (typeof id !== 'string' || !id || this.#peers.has(id)) continue;
      try {
        const peer = {
          id, caller: selfId < id, session: crypto.randomUUID(), remote: null,
          pc: new RTCPeerConnection({iceServers: []}),
          stream: new MediaStream(), media: {}, ice: [], chain: Promise.resolve(),
        };
        this.#peers.set(id, peer);
        const {pc} = peer;
        pc.onicecandidate = ({candidate}) => {
          if (candidate) this.#signal(peer, {candidate: candidate.toJSON()});
        };
        pc.onconnectionstatechange = () => {
          if (this.#current(peer)) this.#onState(id, pc.connectionState);
        };
        pc.ontrack = ({track}) => {
          track.onended = () => this.#render(peer);
          this.#render(peer);
        };
        // Either endpoint can learn about membership first. A hello from
        // either side starts a challenge bound to this pair of sessions.
        this.#signal(peer, {hello: true});
      } catch (error) {
        this.#onError(error);
      }
    }
  }

  #current(peer) {
    return !this.#closed && this.#peers.get(peer.id) === peer;
  }

  #signal(peer, message) {
    if (!this.#current(peer)) return;
    const payload = {session: peer.session, target: peer.remote, ...message};
    try {
      // Never hold the negotiation queue waiting for the other peer.
      Promise.resolve(this.#send(peer.id, payload)).catch(error => {
        if (this.#current(peer)) this.#onError(error);
      });
    } catch (error) {
      this.#onError(error);
    }
  }

  #enqueue(peer, task) {
    peer.chain = peer.chain.then(() => {
      if (this.#current(peer)) return task();
    }).catch(error => {
      if (this.#current(peer)) this.#onError(error);
    });
    return peer.chain;
  }

  async receive(from, payload) {
    const peer = this.#peers.get(from);
    if (!peer || !payload || typeof payload.session !== 'string') return;
    const {session, target, description, candidate, media} = payload;
    return this.#enqueue(peer, async () => {
      const {pc, caller} = peer;
      if (peer.remote && session !== peer.remote) return;
      if (payload.hello === true && !peer.remote) {
        this.#signal(peer, caller ? {hello: true} : {ready: true, target: session});
        return;
      }
      if (target !== peer.session) return;
      // Only the lexicographically first member offers. Both media slots
      // exist from the start, even with no permission or attached device.
      if (payload.ready === true && caller && !peer.remote) {
        peer.remote = session;
        pc.addTransceiver('audio', {direction: 'sendrecv'});
        pc.addTransceiver('video', {direction: 'sendrecv'});
        await this.#attach(peer);
        await this.#describe(peer, await pc.createOffer());
        return;
      }
      if (candidate && typeof candidate.candidate === 'string') {
        if (!pc.remoteDescription) {
          if (peer.ice.length < 128) peer.ice.push({session, candidate});
        } else {
          await pc.addIceCandidate(candidate);
        }
        return;
      }
      if (description) {
        if (pc.remoteDescription || description.type !== (caller ? 'answer' : 'offer')) return;
        if (caller && !peer.remote) return;
        peer.remote = session;
        await pc.setRemoteDescription(description);
        if (!this.#current(peer)) return;
        if (!caller) {
          // Reuse the two transceivers created by setRemoteDescription.
          for (const slot of pc.getTransceivers()) slot.direction = 'sendrecv';
          await this.#attach(peer);
          await this.#describe(peer, await pc.createAnswer());
        }
        for (const item of peer.ice.splice(0)) {
          if (item.session !== session || !this.#current(peer)) continue;
          try {
            await pc.addIceCandidate(item.candidate);
          } catch (error) {
            if (this.#current(peer)) this.#onError(error);
          }
        }
      }
      if (media && peer.remote === session && media.revision > (peer.media.revision ?? -1)) {
        peer.media = media;
        this.#render(peer);
      }
    });
  }

  async #describe(peer, description) {
    await peer.pc.setLocalDescription(description);
    this.#signal(peer, {description: peer.pc.localDescription.toJSON(), media: this.#media()});
  }

  #render(peer) {
    if (!this.#current(peer)) return;
    // replaceTrack(null) leaves the remote receiver alive. Detach it from
    // the preview immediately so a stopped camera cannot leave a frozen frame.
    let changed = false;
    for (const {track} of peer.pc.getReceivers()) {
      const active = peer.media[track.kind] === true && track.readyState === 'live';
      const shown = peer.stream.getTracks().includes(track);
      if (active === shown) continue;
      if (active) peer.stream.addTrack(track);
      else peer.stream.removeTrack(track);
      changed = true;
    }
    if (changed) this.#onStream(peer.id, peer.stream.active ? peer.stream : null);
  }

  #track(kind) {
    return this.#local?.getTracks().find(track => track.kind === kind && track.readyState === 'live') ?? null;
  }

  #revision = 0;
  #media() {
    return {revision: this.#revision, audio: !!this.#track('audio'), video: !!this.#track('video')};
  }

  async #attach(peer) {
    for (const {sender, receiver} of peer.pc.getTransceivers()) {
      const track = this.#track(receiver.track.kind);
      if (sender.track === track) continue;
      try {
        await sender.replaceTrack(track);
      } catch (error) {
        if (!this.#current(peer)) return;
        this.#onError(error);
        if (!track || this.#track(track.kind) !== track) continue;
        // A partial broadcast is not a successful activation. Stop this
        // capture immediately, then clear it on all senders. Do not await
        // the repair inside the very peer queue that must execute it.
        track.onended = null;
        track.stop();
        this.#local.removeTrack(track);
        void this.#publish();
      }
    }
  }

  async #publish() {
    this.#revision++;
    this.#onStream(this.#self, this.#local?.active ? this.#local : null);
    await Promise.all([...this.#peers.values()].map(peer => this.#enqueue(peer, async () => {
      if (!peer.pc.localDescription) return;
      await this.#attach(peer);
      this.#signal(peer, {media: this.#media()});
    })));
  }

  async setMic(enabled) {
    return this.#setDevice('audio', enabled);
  }

  async setCamera(enabled) {
    return this.#setDevice('video', enabled);
  }

  async #setDevice(kind, enabled) {
    if (this.#closed || !this.#self) return false;
    const active = this.#track(kind);
    if (!enabled) {
      this.#opening.delete(kind);
      if (active) {
        active.onended = null;
        active.stop();
        this.#local.removeTrack(active);
        await this.#publish();
      }
      return false;
    }
    if (active) return true;
    if (this.#opening.has(kind)) return this.#opening.get(kind);
    // Closing or disabling while the permission prompt is open invalidates
    // this specific capture, even if a new request starts before it resolves.
    const pending = Promise.resolve().then(async () => {
      if (this.#opening.get(kind) !== pending) return false;
      const stream = await navigator.mediaDevices.getUserMedia({[kind]: true});
      const valid = this.#opening.get(kind) === pending;
      const track = valid && stream.getTracks().find(t => t.kind === kind);
      for (const t of stream.getTracks()) if (t !== track) t.stop();
      if (!track) return false;
      this.#local ??= new MediaStream();
      this.#local.addTrack(track);
      track.onended = () => {
        if (!this.#local?.getTracks().includes(track)) return;
        this.#local.removeTrack(track);
        void this.#publish();
      };
      await this.#publish();
      return this.#track(kind) === track;
    }).catch(error => {
      if (this.#opening.get(kind) === pending) this.#onError(error);
      return false;
    }).finally(() => {
      if (this.#opening.get(kind) === pending) this.#opening.delete(kind);
    });
    this.#opening.set(kind, pending);
    return pending;
  }

  #drop(peer) {
    this.#peers.delete(peer.id);
    peer.ice.length = 0;
    const {pc} = peer;
    pc.ontrack = pc.onicecandidate = pc.onconnectionstatechange = null;
    for (const {track} of pc.getReceivers()) {
      track.onended = null;
      track.stop();
    }
    pc.close();
    this.#onStream(peer.id, null);
    this.#onState(peer.id, 'closed');
  }

  #reset() {
    this.#opening.clear();
    for (const track of this.#local?.getTracks() ?? []) {
      track.onended = null;
      track.stop();
    }
    if (this.#local) this.#onStream(this.#self, null);
    this.#local = null;
    for (const peer of this.#peers.values()) this.#drop(peer);
    this.#self = null;
  }

  close() {
    if (this.#closed) return;
    this.#closed = true;
    this.#reset();
  }
}
