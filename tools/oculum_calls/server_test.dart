// Run directly from the checkout with dart tools/oculum_calls/server_test.dart.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'server.dart';

typedef _Event = Map<String, dynamic>;

class _Peer {
  _Peer(this.ws) : _events = StreamIterator(ws);
  final WebSocket ws;
  final StreamIterator<dynamic> _events;
  late String id;
  late _Event lobby;

  void send(String type, [_Event data = const {}]) {
    ws.add(jsonEncode({'type': type, ...data}));
  }

  Future<_Event> next(String type) async {
    expect(
      await _events.moveNext().timeout(const Duration(seconds: 3)),
      isTrue,
    );
    final event = jsonDecode(_events.current as String) as _Event;
    expect(event['type'], type, reason: event.toString());
    if (type == 'lobby') lobby = event;
    if (type == 'error') expect(event['message'], isNotEmpty);
    return event;
  }

  Future<void> close() async {
    await ws.close();
    await _events.cancel();
  }

  List<dynamic> get rooms => lobby['rooms'] as List;
}

void main() {
  late CallServer server;
  late HttpClient http;
  late Uri socket;
  late List<_Peer> peers;

  setUp(() async {
    server = await CallServer.start();
    socket = server.url.replace(scheme: 'ws', path: '/socket');
    http = HttpClient()..findProxy = (_) => 'DIRECT';
    peers = [];
  });
  tearDown(() async {
    await Future.wait(peers.map((c) => c.close()));
    http.close(force: true);
    await server.close();
  });

  Future<WebSocket> connect(String? origin) => WebSocket.connect(
    socket.toString(),
    customClient: http,
    headers: {'Origin': ?origin},
  );
  Future<void> lobbies() async {
    for (final peer in peers) {
      await peer.next('lobby');
    }
  }

  Future<_Peer> add(String name) async {
    final peer = _Peer(await connect(server.url.origin));
    peers.add(peer);
    peer.send('hello', {'name': name});
    peer.id = (await peer.next('welcome'))['self'] as String;
    await lobbies();
    expect(peer.lobby['users'], hasLength(peers.length));
    return peer;
  }

  Future<String> create(_Peer owner, String kind, List<_Peer> invitees) async {
    owner.send('create', {
      'kind': kind,
      'name': 'Il gruppo',
      'members': [for (final peer in invitees) peer.id],
    });
    final room = (await owner.next('created'))['room'] as String;
    await lobbies();
    return room;
  }

  Future<void> voice(_Peer peer, String room, {bool leave = false}) async {
    peer.send(leave ? 'leave' : 'join', {'room': room});
    await lobbies();
  }

  test(
    'HTTP serves only local UI assets, without caching or external origins',
    () async {
      expect(server.url.host, '127.0.0.1');
      expect(server.url.port, greaterThan(0));
      Future<void> check(
        String path,
        int status, {
        String method = 'GET',
        String? host,
        String? origin,
      }) async {
        final req = await http.openUrl(method, server.url.resolve(path));
        if (host != null) req.headers.set('Host', host);
        if (origin != null) req.headers.set('Origin', origin);
        final res = await req.close();
        expect(res.statusCode, status, reason: path);
        expect(res.headers.value('Cache-Control'), 'no-store');
        expect(res.headers.value('Access-Control-Allow-Origin'), isNull);
        expect(
          res.headers.value('Content-Security-Policy'),
          contains("default-src 'none'"),
        );
        final body = await res.transform(utf8.decoder).join();
        if (status == 200) expect(body, isNotEmpty);
      }

      await check('/server.dart', 404);
      await check('/index.html', 404);
      await check('/app.js', 405, method: 'POST');
      await check('/socket', 403, host: 'localhost', origin: server.url.origin);
      await check('/style.css', 403, origin: 'https://example.invalid');
      await check('/socket', 400, origin: server.url.origin);
      for (final origin in [
        null,
        'null',
        'https://example.invalid',
        'http://127.0.0.1',
      ]) {
        await expectLater(connect(origin), throwsA(isA<WebSocketException>()));
      }
      await add('Dopo gli errori');
      for (final path in ['/', '/media.js', '/style.css', '/app.js']) {
        await check(path, 200);
      }
    },
  );

  test(
    'DMs are unique, contents private and sender identity server-assigned',
    () async {
      final a = await add('A'), b = await add('B'), outsider = await add('C');
      final room = await create(a, 'dm', [b]);
      expect(await create(b, 'dm', [a]), room);
      expect(a.rooms.single['members'], [a.id, b.id]);
      expect(b.rooms.single['owner'], a.id);
      expect(outsider.rooms, isEmpty);
      for (final action in ['message', 'join', 'leave', 'signal', 'ring']) {
        outsider.send(action, {
          'room': room,
          'text': 'No',
          'to': b.id,
          'payload': {'hello': true},
        });
        await outsider.next('error');
      }
      a.send('message', {
        'room': room,
        'from': outsider.id,
        'at': 1,
        'text': 'Ciao\nB',
      });
      final event = await a.next('message');
      expect(await b.next('message'), event);
      expect(event['from'], a.id);
      expect(event['text'], 'Ciao\nB');
      expect(event['at'], greaterThan(1));
      // The following roster is an ordered barrier for the outsider's socket.
      await voice(b, room);
      expect(outsider.rooms, isEmpty);
      await voice(b, room, leave: true);
      expect(b.rooms.single['active'], isEmpty);
      b.send('message', {'room': room, 'text': 'Ancora qui'});
      expect(await a.next('message'), await b.next('message'));
    },
  );

  test(
    'Only active peers exchange signals, rings skip active peers, voice is exclusive',
    () async {
      final a = await add('A'), b = await add('B'), c = await add('C');
      final outsider = await add('D');
      final group = await create(a, 'group', [b, c]);
      final dm = await create(a, 'dm', [b]);
      final signal = {
        'room': group,
        'to': b.id,
        'payload': {'hello': true},
      };
      a.send('ring', {'room': group});
      await a.next('error');
      await voice(a, group);
      a.send('signal', signal);
      await a.next('error');
      await voice(b, group);
      a.send('ring', {'room': group});
      expect(await c.next('ring'), {
        'type': 'ring',
        'room': group,
        'from': a.id,
      });
      a.send('ring', {'room': group});
      await a.next('error');
      a.send('signal', signal);
      expect(await b.next('signal'), {
        'type': 'signal',
        'room': group,
        'from': a.id,
        'payload': signal['payload'],
      });
      a.send('signal', {...signal, 'to': a.id});
      await a.next('error');
      await voice(b, dm);
      expect(a.rooms.first['active'], [a.id]);
      expect(a.rooms.last['active'], [b.id]);
      expect(outsider.rooms, isEmpty);
      b.send('signal', {...signal, 'to': a.id});
      await b.next('error');
      a.send('signal', signal);
      await a.next('error');
      peers.remove(a);
      await a.close();
      await lobbies();
      expect(b.rooms.single['id'], group);
      expect(c.rooms.single['owner'], b.id);
      expect(c.rooms.single['members'], [b.id, c.id]);
      expect(c.rooms.single['active'], isEmpty);
      expect(c.lobby['users'], hasLength(3));
    },
  );

  test(
    'Invalid signal values stay local and a valid exchange still succeeds',
    () async {
      final a = await add('A'), b = await add('B');
      final room = await create(a, 'dm', [b]);
      await voice(a, room);
      await voice(b, room);
      final signal = {'room': room, 'to': b.id};
      Object nested = true;
      for (var depth = 0; depth < 16; depth++) {
        nested = [nested];
      }
      for (final payload in [
        null,
        {},
        {'nested': nested},
      ]) {
        a.send('signal', {...signal, 'payload': payload});
        await a.next('error');
      }
      // The decoder can represent an out-of-range exponent as Infinity.
      final value = jsonEncode({
        'type': 'signal',
        ...signal,
        'payload': {'n': 'invalid'},
      });
      a.ws.add(value.replaceFirst('"invalid"', '1e999'));
      await a.next('error');
      final payload = {'session': 'A', 'hello': true, 'target': null};
      a.send('signal', {...signal, 'payload': payload});
      expect((await b.next('signal'))['payload'], payload);
    },
  );

  test(
    'Malformed frames, invalid groups and spam are rejected without breaking other sessions',
    () async {
      final a = _Peer(await connect(server.url.origin));
      peers.add(a);
      for (final bad in [
        '{',
        '[]',
        [1, 2],
        '{"type":"create"}',
        '{"type":"hello","name":" "}',
      ]) {
        a.ws.add(bad);
        await a.next('error');
      }
      a.send('hello', {'name': 'A'});
      a.id = (await a.next('welcome'))['self'] as String;
      await lobbies();
      for (final name in ['B', 'C', 'D', 'E', 'F', 'G']) {
        await add(name);
      }
      for (final members in [
        [],
        [a.id],
        ['missing'],
        peers.skip(1).map((p) => p.id).toList(),
      ]) {
        a.send('create', {
          'kind': 'group',
          'name': 'Gruppo',
          'members': members,
        });
        await a.next('error');
      }
      final room = await create(a, 'group', peers.take(6).toList());
      expect(a.rooms.single['members'], hasLength(6));
      expect(peers.last.rooms, isEmpty);
      a.send('message', {'room': room, 'text': 'x' * 1501});
      await a.next('error');
      for (var i = 0; i < 19; i++) {
        a.send('message', {'room': room, 'text': 'ok'});
        await a.next('message');
      }
      a.send('message', {'room': room, 'text': 'spam'});
      await a.next('error');
      peers.last.send('create', {
        'kind': 'dm',
        'members': [a.id],
      });
      await peers.last.next('created');
    },
  );
}
