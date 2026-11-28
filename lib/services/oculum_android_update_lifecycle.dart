import 'dart:async';

import 'package:flutter/widgets.dart';

/// Android may keep a requested download alive while the app is hidden.
/// Handing the APK to the system installer always requires a visible app.
class OculumAndroidUpdateLifecycle with WidgetsBindingObserver {
  OculumAndroidUpdateLifecycle({
    required WidgetsBinding binding,
    required Future<bool> Function() backgroundServiceRunning,
  }) : _binding = binding,
       _backgroundServiceRunning = backgroundServiceRunning,
       _foreground = _isForeground(binding.lifecycleState) {
    _binding.addObserver(this);
  }

  final WidgetsBinding _binding;
  final Future<bool> Function() _backgroundServiceRunning;
  bool _foreground;
  bool _closed = false;
  bool backgroundEnabled = false;
  Completer<void>? _nextLifecycleChange;

  bool get foreground => _foreground;

  static bool _isForeground(AppLifecycleState? state) =>
      state == null || state == AppLifecycleState.resumed;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = _isForeground(state);
    _wakeWaiters();
  }

  void _wakeWaiters() {
    _nextLifecycleChange?.complete();
    _nextLifecycleChange = null;
  }

  Future<void> beforeNetwork() => _wait(allowBackground: true);

  Future<void> beforeInstaller() => _wait(allowBackground: false);

  Future<void> _wait({required bool allowBackground}) async {
    while (!_closed && !_foreground) {
      if (allowBackground && backgroundEnabled) {
        final running = await _backgroundServiceRunning();
        if (_closed) break;
        if (running || _foreground) return;
      }
      await (_nextLifecycleChange ??= Completer<void>()).future;
    }
    if (_closed) throw StateError('Aggiornamento Android terminato.');
  }

  void dispose() {
    if (_closed) return;
    _closed = true;
    _binding.removeObserver(this);
    _wakeWaiters();
  }
}
