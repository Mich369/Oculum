// Run directly from the checkout with dart tools/oculum_calls/server_test.dart.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'server.dart';

typedef _Event = Map<String, dynamic>;

// Use a real local client so fragmentation is explicit, rather than relying
// on the platform WebSocket writer to choose message boundaries.
Future<Socket> _wire(HttpClient http, Uri url) async {
  final request = await http.getUrl(url.resolve('/socket'));
  request.headers
    ..set('Origin', url.origin)
    ..set('Connection', 'Upgrade')
    ..set('Upgrade', 'websocket')
    ..set('Sec-WebSocket-Version', '13')
    ..set('Sec-WebSocket-Key', base64Encode(List.generate(16, (i) => i)));
  final response = await request.close();
  expect(response.statusCode, HttpStatus.switchingProtocols);
  final wire = await response.detachSocket();
  addTearDown(wire.destroy);
  return wire;
}

Uint8List _fragment(int opcode, List<int> bytes) {
  final result = Uint8List(8 + bytes.length);
  result[0] = opcode;
  result[1] = 0xfe; // Client mask, followed by a 16-bit length.
  ByteData.sublistView(result).setUint16(2, bytes.length);
  result.setRange(4, 8, const [0x12, 0x34, 0x56, 0x78]);
  for (var i = 0; i < bytes.length; i++) {
    result[8 + i] = bytes[i] ^ result[4 + i % 4];
  }
  return result;
}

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
    server = await startPreview();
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

  test(
    'Duplicate display names cannot impersonate another local session',
    () async {
      final first = await add('Milo');
      final second = _Peer(await connect(server.url.origin));
      second.send('hello', {'name': ' mILo '});
      expect((await second.next('error'))['message'], contains('già in uso'));
      await second.close();
      await add('Mila');
      expect(first.lobby['users'], hasLength(2));
    },
  );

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
    'A fragmented hello at 64 KiB is accepted, one more byte closes it',
    () async {
      for (final n in [65536, 65537]) {
        final wire = await _wire(http, server.url);
        final hello = utf8.encode('{"type":"hello","name":"A"}'.padRight(n));
        final first = _fragment(0x01, hello.sublist(0, 32768));
        final last = _fragment(0x80, hello.sublist(32768));
        wire.add(first.sublist(0, 3));
        await wire.flush();
        wire.add(first.sublist(3));
        wire.add(last);
        final bytes = StreamIterator<int>(wire.expand<int>((chunk) => chunk));
        Future<int> readByte() async {
          if (!await bytes.moveNext().timeout(const Duration(seconds: 3))) {
            throw StateError('Incomplete WebSocket frame');
          }
          return bytes.current;
        }

        try {
          final firstByte = await readByte();
          final length = await readByte();
          expect(length, lessThan(126), reason: 'Short unmasked control reply');
          final payload = [for (var i = 0; i < length; i++) await readByte()];
          if (n == 65536) {
            expect(firstByte, 0x81);
            expect(jsonDecode(utf8.decode(payload))['type'], 'welcome');
          } else {
            expect(firstByte, 0x88);
            expect(
              payload[0] * 256 + payload[1],
              WebSocketStatus.messageTooBig,
            );
          }
        } finally {
          wire.destroy();
          await bytes.cancel();
        }
      }
      await add('Continua');
    },
  );

  test(
    'Oversized lengths close on the header without waiting for the payload',
    () async {
      for (final fragmented in [false, true]) {
        final wire = await _wire(http, server.url);
        if (fragmented) {
          wire.add(_fragment(0x01, Uint8List(32768)));
          wire.add(const [0x80, 0xfe, 0x80, 1]); // 32,769 more bytes.
        } else {
          final header = ByteData(10)
            ..setUint8(0, 0x81)
            ..setUint8(1, 0xff)
            ..setUint64(2, 65537);
          wire.add(header.buffer.asUint8List());
        }
        final reply = await wire
            .expand((chunk) => chunk)
            .take(4)
            .toList()
            .timeout(const Duration(seconds: 3));
        expect(reply.first & 15, 8);
        expect(reply[2] * 256 + reply[3], WebSocketStatus.messageTooBig);
        wire.destroy();
      }
    },
  );

  test(
    'Leave still clears active voice after rate limiting room changes',
    () async {
      final a = await add('A'), b = await add('B');
      final first = await create(b, 'dm', [a]);
      final second = await create(b, 'group', [a]);
      for (var i = 0; i < 16; i++) {
        await voice(a, i.isEven ? first : second);
      }
      a.send('join', {'room': first});
      await a.next('error');
      a.send('leave', {'room': first});
      a.send('join', {'room': second});
      a.send('message', {'room': second, 'text': 'In voce'});
      expect(await a.next('message'), await b.next('message'));
      expect(b.rooms.last['active'], [a.id]);
      await voice(a, second, leave: true);
      expect(b.rooms.last['active'], isEmpty);
      a.send('leave', {'room': second});
      a.send('message', {'room': second, 'text': 'Ok'});
      expect(await a.next('message'), await b.next('message'));
    },
  );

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
