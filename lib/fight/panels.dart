import 'package:flutter/material.dart';

/// Owns only the routes opened by one fight view or one local editor.
/// A network update can end a fight before a modal's first build or leave
/// another, unrelated route above it. Never pop the navigator blindly.
final class FightPanels {
  final _routes = <ModalRoute<dynamic>>{};
  bool _closed = false;
  bool get closed => _closed;

  bool track(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == null) return !_closed;
    if (_closed) {
      _dismiss(route);
      return false;
    }
    if (_routes.add(route)) {
      route.popped.whenComplete(() => _routes.remove(route));
    }
    return true;
  }

  void _dismiss(ModalRoute<dynamic> route) {
    // The owner can be invalidated during build, dispose or a navigator push.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive) route.navigator?.removeRoute(route);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    for (final route in _routes) {
      _dismiss(route);
    }
    _routes.clear();
  }
}
