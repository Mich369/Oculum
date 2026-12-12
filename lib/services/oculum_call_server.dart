// Isolated R16 prototype. Local browser sessions only, no accounts or history.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha1.dart';

class CallServer {
  CallServer._(this._http, this._load);
  final Future<Uint8List?> Function(String) _load;

  static Iterable<String> get assetNames =>
      _assets.values.map((entry) => entry.$1);

  static Future<CallServer> start({
    required Future<Uint8List?> Function(String) load,
  }) async {
    final server = CallServer._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      load,
    );
    server._http.idleTimeout = const Duration(seconds: 15);
    server._http.listen(server._handle);
    return server;
  }

  static const _assets = {
    '/': ('index.html', 'text/html'),
    '/style.css': ('style.css', 'text/css'),
    '/app.js': ('app.js', 'text/javascript'),
    '/media.js': ('media.js', 'text/javascript'),
  };
  final HttpServer _http;
  final _clients = <String, _Client>{};
  final _rooms = <String, _Room>{};
  int _nextClient = 0, _nextRoom = 0, _pending = 0;
  bool _closed = false;
  Uri get url => Uri.http('127.0.0.1:${_http.port}', '/');

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _http.close(force: true);
    await Future.wait(_clients.values.toList().map((c) => c.socket.close()));
  }

  bool _header(HttpRequest req, String name, String expected) {
    final values = req.headers[name];
    return values != null && values.length == 1 && values.single == expected;
  }

  bool _isUpgrade(HttpRequest req) {
    final keys = req.headers['Sec-WebSocket-Key'];
    return keys != null &&
        keys.length == 1 &&
        RegExp(r'^[A-Za-z0-9+/]{22}==$').hasMatch(keys.single) &&
        (req.headers['Sec-WebSocket-Extensions']?.length ?? 0) <= 1 &&
        WebSocketTransformer.isUpgradeRequest(req);
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    res.headers
      ..set('Cache-Control', 'no-store')
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Cross-Origin-Resource-Policy', 'same-origin')
      ..set('Referrer-Policy', 'no-referrer')
      ..set(
        'Content-Security-Policy',
        "default-src 'none'; script-src 'self'; style-src 'self'; "
            "connect-src ws://${url.authority}; media-src 'self' blob:; "
            "img-src 'self' data:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
      );
    try {
      final socket = req.uri.path == '/socket';
      if (!_header(req, HttpHeaders.hostHeader, url.authority) ||
          ((socket || req.headers['origin'] != null) &&
              !_header(req, 'origin', url.origin)) ||
          (req.headers['sec-fetch-site'] != null &&
              !_header(req, 'sec-fetch-site', 'same-origin') &&
              !_header(req, 'sec-fetch-site', 'none'))) {
        res.statusCode = HttpStatus.forbidden;
      } else if (req.method != 'GET') {
        res.statusCode = HttpStatus.methodNotAllowed;
      } else if (socket) {
        if (!_isUpgrade(req)) {
          res.statusCode = HttpStatus.badRequest;
        } else if (_closed || _clients.length + _pending >= 24) {
          res.statusCode = HttpStatus.serviceUnavailable;
        } else {
          _pending++;
          try {
            final ws = await _upgrade(req);
            if (_closed) {
              await ws.close();
            } else {
              _connect(ws);
            }
          } finally {
            _pending--;
          }
          return;
        }
      } else {
        final asset = _assets[req.uri.path];
        if (asset == null) {
          res.statusCode = HttpStatus.notFound;
        } else {
          final body = await _load(asset.$1);
          if (body == null) {
            res.statusCode = HttpStatus.notFound;
          } else {
            res.headers.contentType = ContentType.parse(
              '${asset.$2}; charset=utf-8',
            );
            res.add(body);
          }
        }
      }
      await res.close();
    } on FileSystemException {
      res.statusCode = HttpStatus.notFound;
      await res.close();
    } on FormatException {
      res.statusCode = HttpStatus.badRequest;
      await res.close();
    } on HttpException {
      // HttpHeaders.value rejects ambiguous handshake headers.
      res.statusCode = HttpStatus.badRequest;
      await res.close();
    } on SocketException {
      // The browser interrupted the response.
    }
  }

  void _connect(WebSocket socket) {
    final client = _Client('u${++_nextClient}', socket);
    _clients[client.id] = client;
    socket.pingInterval = const Duration(seconds: 15);
    final deadline = Timer(const Duration(seconds: 15), () {
      if (client.name == null) socket.close(WebSocketStatus.policyViolation);
    });
    void disconnect() {
      deadline.cancel();
      if (_clients.remove(client.id) == null ||
          client.name == null ||
          _closed) {
        return;
      }
      _rooms.removeWhere((_, room) {
        room.members.remove(client);
        return room.members.length < 2;
      });
      _lobbies();
    }

    socket.listen(
      (raw) {
        if (!_clients.containsKey(client.id)) return;
        if (!client.frames.allow()) {
          client.error('Troppi eventi. Riconnettiti tra qualche secondo.');
          disconnect();
          socket.close(WebSocketStatus.policyViolation);
          return;
        }
        try {
          if (raw is! String) throw const FormatException();
          final data = jsonDecode(raw);
          if (data is! Map<String, dynamic>) throw const FormatException();
          _receive(client, data);
          if (client.name != null) deadline.cancel();
        } on FormatException {
          client.error('Messaggio non valido.');
        }
      },
      onDone: disconnect,
      onError: (Object _) => disconnect(),
      cancelOnError: true,
    );
  }

  void _lobbies() {
    final users = _clients.values.where((c) => c.name != null);
    final roster = [
      for (final c in users) {'id': c.id, 'name': c.name},
    ];
    for (final c in users) {
      if (!_rooms.containsKey(c.voice)) c.voice = null;
      c.send({
        'type': 'lobby',
        'users': roster,
        'rooms': [
          for (final room in _rooms.values)
            if (room.members.contains(c)) room.snapshot(),
        ],
      });
    }
  }

  String _text(Object? value, int limit, {bool multiline = false}) {
    if (value is! String ||
        value.length > limit ||
        value.trim().isEmpty ||
        RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]').hasMatch(value) ||
        (!multiline && value.contains(RegExp(r'[\r\n\t]')))) {
      throw const FormatException();
    }
    return value.trim();
  }

  void _create(_Client client, Map<String, dynamic> data) {
    final kind = data['kind'];
    final ids = data['members'];
    if ((kind != 'dm' && kind != 'group') || ids is! List || ids.length > 6) {
      throw const FormatException();
    }
    final members = {client};
    for (final id in ids) {
      final invited = _clients[id];
      if (invited == null || invited.name == null) {
        return client.error('Partecipante non disponibile.');
      }
      members.add(invited);
    }
    if (members.length < 2 ||
        members.length > 6 ||
        (kind == 'dm' && members.length != 2)) {
      return client.error(
        'Servono due persone in privato o da due a sei in gruppo.',
      );
    }
    if (kind == 'dm') {
      for (final room in _rooms.values) {
        if (room.kind == 'dm' && room.members.containsAll(members)) {
          client.send({'type': 'created', 'room': room.id});
          _lobbies();
          return;
        }
      }
    }
    if (_rooms.length >= 64) return client.error('Limite di stanze raggiunto.');
    final name = kind == 'dm' && (data['name'] == null || data['name'] == '')
        ? 'Messaggio diretto'
        : _text(data['name'], 36);
    final room = _Room('r${++_nextRoom}', name, kind, members);
    _rooms[room.id] = room;
    client.send({'type': 'created', 'room': room.id});
    _lobbies();
  }

  void _receive(_Client client, Map<String, dynamic> data) {
    final type = data['type'];
    if (client.name == null) {
      if (type != 'hello') return client.error('Inserisci prima il nome.');
      final name = _text(data['name'], 24);
      if (_clients.values.any(
        (other) => other.name?.toLowerCase() == name.toLowerCase(),
      )) {
        client.error('Nome già in uso su questo PC. Scegline un altro.');
        unawaited(client.socket.close(WebSocketStatus.policyViolation));
        return;
      }
      client.name = name;
      client.send({'type': 'welcome', 'self': client.id});
      _lobbies();
      return;
    }
    if (type == 'create') {
      if (!client.changes.allow()) {
        return client.error('Attendi qualche secondo.');
      }
      return _create(client, data);
    }
    final room = _rooms[data['room']];
    if (room == null || !room.members.contains(client)) {
      return client.error('Stanza non disponibile.');
    }
    final event = {'type': type, 'room': room.id, 'from': client.id};
    switch (type) {
      case 'join':
        if (client.voice == room.id) return;
        if (!client.changes.allow()) {
          return client.error('Attendi qualche secondo.');
        }
        client.voice = room.id;
        _lobbies();
      case 'leave':
        if (client.voice != room.id) return;
        client.voice = null;
        _lobbies();
      case 'message':
        if (!client.messages.allow()) {
          return client.error(
            'Troppi messaggi. Riprova tra poco.',
            room: room.id,
          );
        }
        final String text;
        try {
          text = _text(data['text'], 1500, multiline: true);
        } on FormatException {
          return client.error('Messaggio non valido.', room: room.id);
        }
        final now = DateTime.now().millisecondsSinceEpoch;
        for (final c in room.members) {
          c.send({...event, 'text': text, 'at': now});
        }
      case 'signal':
        final to = _clients[data['to']];
        final payload = data['payload'];
        if (client.voice != room.id ||
            to == null ||
            to == client ||
            !room.members.contains(to) ||
            to.voice != room.id) {
          return client.error('Destinatario non presente nella chiamata.');
        }
        if (payload is! Map<String, dynamic> ||
            payload.isEmpty ||
            !_validSignal(payload)) {
          throw const FormatException();
        }
        to.send({...event, 'payload': payload});
      case 'ring':
        if (client.voice != room.id) {
          return client.error('Entra prima nella chiamata.');
        }
        if (!room.rings.allow()) {
          return client.error('Chiamata appena inviata.');
        }
        for (final c in room.members) {
          if (c.voice != room.id) c.send(event);
        }
      default:
        client.error('Azione sconosciuta.');
    }
  }

  // Forward only JSON values that can be safely re-encoded for a peer.
  bool _validSignal(Object? value, [int depth = 0]) {
    if (depth > 12) return false;
    if (value is num) return value.isFinite;
    if (value is List) {
      return value.every((item) => _validSignal(item, depth + 1));
    }
    if (value is Map) {
      return value.values.every((item) => _validSignal(item, depth + 1));
    }
    return true;
  }
}

// Dart 3.11 cannot bound WebSocket frames during upgrade. Check incoming wire
// lengths before dart:io assembles a message, including continuation frames.
Future<WebSocket> _upgrade(HttpRequest request) async {
  const guid = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
  final key = request.headers.value('Sec-WebSocket-Key')!;
  final accept = SHA1Digest().process(utf8.encode('$key$guid'));
  final response = request.response;
  response.statusCode = HttpStatus.switchingProtocols;
  response.headers
    ..set(HttpHeaders.connectionHeader, 'Upgrade')
    ..set(HttpHeaders.upgradeHeader, 'websocket')
    ..set('Sec-WebSocket-Accept', base64Encode(accept))
    ..contentLength = 0;
  final raw = await response.detachSocket();
  late final WebSocket ws;
  final input = _guardFrames(raw, (code) => ws.close(code));
  ws = WebSocket.fromUpgradedSocket(
    _GuardedSocket(raw, input),
    serverSide: true,
    compression: CompressionOptions.compressionOff,
  );
  return ws;
}

Stream<Uint8List> _guardFrames(Socket raw, void Function(int) reject) {
  const limit = 64 * 1024;
  final header = ByteData(10);
  var cursor = 0, needed = 2, remaining = 0, messageBytes = 0;
  return raw.takeWhile((bytes) {
    var i = 0;
    while (i < bytes.length) {
      if (remaining > 0) {
        final count = remaining.clamp(0, bytes.length - i);
        i += count;
        remaining -= count;
        continue;
      }
      header.setUint8(cursor++, bytes[i++]);
      if (cursor < needed) continue;
      final first = header.getUint8(0);
      final second = header.getUint8(1);
      final lengthCode = second & 127;
      if (cursor == 2) {
        // No extensions were negotiated, and clients must mask each frame.
        if (first & 0x70 != 0 || second & 0x80 == 0) {
          reject(WebSocketStatus.protocolError);
          return false;
        }
        needed = switch (lengthCode) {
          126 => 4,
          127 => 10,
          _ => 2,
        };
        if (cursor < needed) continue;
      }
      final length = switch (lengthCode) {
        126 => header.getUint16(2),
        127 => header.getInt64(2),
        _ => lengthCode,
      };
      final control = first & 8 != 0;
      if (length < 0 || (control && length > 125)) {
        reject(WebSocketStatus.protocolError);
        return false;
      }
      if (!control) {
        if (length > limit - messageBytes) {
          reject(WebSocketStatus.messageTooBig);
          return false;
        }
        messageBytes += length;
        if (first & 0x80 != 0) messageBytes = 0;
      }
      remaining = 4 + length; // Masking key and payload.
      cursor = 0;
      needed = 2;
    }
    return true;
  });
}

// Keep the SDK WebSocket codec and socket backpressure. Only the input stream
// is filtered. Writes, connection lifetime and socket options use the real IO.
class _GuardedSocket extends StreamView<Uint8List> implements Socket {
  _GuardedSocket(this._raw, Stream<Uint8List> input) : super(input);
  final Socket _raw;
  @override
  void add(List<int> data) => _raw.add(data);
  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _raw.addError(error, stackTrace);
  @override
  Future<void> addStream(Stream<List<int>> stream) => _raw.addStream(stream);
  @override
  Future<void> flush() => _raw.flush();
  @override
  Future close() => _raw.close();
  @override
  Future get done => _raw.done;
  @override
  void destroy() => _raw.destroy();
  @override
  Encoding get encoding => _raw.encoding;
  @override
  set encoding(Encoding value) => _raw.encoding = value;
  @override
  void write(Object? object) => _raw.write(object);
  @override
  void writeAll(Iterable objects, [String separator = '']) =>
      _raw.writeAll(objects, separator);
  @override
  void writeCharCode(int charCode) => _raw.writeCharCode(charCode);
  @override
  void writeln([Object? object = '']) => _raw.writeln(object);
  @override
  InternetAddress get address => _raw.address;
  @override
  InternetAddress get remoteAddress => _raw.remoteAddress;
  @override
  int get port => _raw.port;
  @override
  int get remotePort => _raw.remotePort;
  @override
  bool setOption(SocketOption option, bool enabled) =>
      _raw.setOption(option, enabled);
  @override
  Uint8List getRawOption(RawSocketOption option) => _raw.getRawOption(option);
  @override
  void setRawOption(RawSocketOption option) => _raw.setRawOption(option);
}

class _Client {
  _Client(this.id, this.socket);
  final String id;
  final WebSocket socket;
  final frames = _Limit(240);
  final messages = _Limit(20);
  final changes = _Limit(16);
  String? name, voice;

  void send(Map<String, dynamic> event) {
    if (socket.readyState == WebSocket.open) socket.add(jsonEncode(event));
  }

  void error(String message, {String? room}) =>
      send({'type': 'error', 'message': message, 'room': ?room});
}

class _Room {
  _Room(this.id, this.name, this.kind, this.members);
  final String id, name, kind;
  final Set<_Client> members;
  final rings = _Limit(1);

  Map<String, dynamic> snapshot() => {
    'id': id,
    'name': name,
    'kind': kind,
    'owner': members.first.id,
    'members': [for (final c in members) c.id],
    'active': [
      for (final c in members)
        if (c.voice == id) c.id,
    ],
  };
}

class _Limit {
  _Limit(this.count);
  final int count;
  final _window = Stopwatch()..start();
  int _used = 0;
  bool allow() {
    if (_window.elapsed.inSeconds >= 10) {
      _window.reset();
      _used = 0;
    }
    return ++_used <= count;
  }
}
