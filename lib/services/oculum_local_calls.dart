import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'oculum_call_server.dart';

/// Opt-in Windows preview. No account data, campaign events or saved settings.
class OculumLocalCalls extends ChangeNotifier {
  OculumLocalCalls({Future<bool> Function(Uri)? launch, AssetBundle? assets})
    : _launch = launch ?? _browser,
      _assets = assets ?? rootBundle;

  final Future<bool> Function(Uri) _launch;
  final AssetBundle _assets;
  CallServer? _server;
  bool _busy = false;
  bool _failed = false;
  bool _disposed = false;
  int _revision = 0;
  bool get running => _server != null;
  bool get busy => _busy;
  bool get failed => _failed;

  static Future<bool> _browser(Uri uri) async {
    if (kIsWeb || !Platform.isWindows) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<CallServer> _start() async {
    final files = <String, Uint8List>{};
    for (final name in CallServer.assetNames) {
      final data = await _assets.load('tools/oculum_calls/$name');
      files[name] = Uint8List.sublistView(data);
    }
    return CallServer.start(load: (name) async => files[name]);
  }

  Future<void> open() async {
    if (_disposed || _busy) return;
    final revision = ++_revision;
    _failed = false;
    _busy = true;
    notifyListeners();
    final created = _server == null;
    try {
      final server = _server ?? await _start();
      if (_disposed || revision != _revision) {
        await server.close();
        return;
      }
      _server = server;
      if (!await _launch(server.url)) throw StateError('Browser unavailable');
    } catch (_) {
      if (revision == _revision && !_disposed) {
        _failed = true;
        if (created) await _shutdown();
      }
    } finally {
      if (revision == _revision && !_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> _shutdown() async {
    final previous = _server;
    _server = null;
    try {
      await previous?.close();
    } catch (_) {
      _failed = true;
    }
  }

  Future<void> stop() async {
    if (_disposed) return;
    final revision = ++_revision;
    _busy = true;
    _failed = false;
    notifyListeners();
    await _shutdown();
    if (!_disposed && revision == _revision) {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    unawaited(_shutdown());
    super.dispose();
  }
}
