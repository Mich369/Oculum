// Isolated R16 prototype. Local browser sessions only, no accounts or history.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  final server = await CallServer.start();
  stdout.writeln(server.url);
}

class CallServer {
  CallServer._(this._http);

  static Future<CallServer> start() async {
    final server = CallServer._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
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
            final ws = await WebSocketTransformer.upgrade(
              req,
              compression: CompressionOptions.compressionOff,
              maxPayloadLength: 65536,
            );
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
          final file = File.fromUri(Platform.script.resolve(asset.$1));
          if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file) {
            res.statusCode = HttpStatus.notFound;
          } else {
            final body = await file.readAsBytes();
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
      client.name = _text(data['name'], 24);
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
      case 'leave':
        if (!client.changes.allow()) {
          return client.error('Attendi qualche secondo.');
        }
        if (type == 'join') {
          client.voice = room.id;
        } else if (client.voice == room.id) {
          client.voice = null;
        }
        _lobbies();
      case 'message':
        if (!client.messages.allow()) {
          return client.error('Troppi messaggi. Riprova tra poco.');
        }
        final text = _text(data['text'], 1500, multiline: true);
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

  void error(String message) => send({'type': 'error', 'message': message});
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
