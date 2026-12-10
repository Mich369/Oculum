import 'dart:async';

/// Confirms a new campaign's Ready accounts through authenticated lobby frames.
class LiteCampaignReadyCheck {
  LiteCampaignReadyCheck({
    required this.token,
    required this.epoch,
    required Map<String, String?> sessions,
  }) : _sessions = Map.unmodifiable(sessions);

  final String token;
  final int epoch;
  final Map<String, String?> _sessions;
  final _received = <String>{};
  final _confirmed = Completer<void>();
  bool _closed = false;

  bool acknowledge({
    required String account,
    required String session,
    required String role,
    required Object? token,
    required Object? epoch,
  }) {
    if (_closed ||
        role != 'player' ||
        token != this.token ||
        epoch != this.epoch ||
        _sessions[account] != session ||
        !_received.add(account)) {
      return false;
    }
    if (_received.length == _sessions.length) _confirmed.complete();
    return true;
  }

  Future<Set<String>> missingAfter(Duration timeout) async {
    if (_sessions.length > _received.length) {
      await _confirmed.future.timeout(timeout, onTimeout: () {});
    }
    _closed = true;
    return _sessions.keys
        .where((account) => !_received.contains(account))
        .toSet();
  }
}
