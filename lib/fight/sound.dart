import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import 'element_sound.dart';
import 'resolution.dart';
import 'settings.dart';

final _effects = {
  ...elementSounds,
  for (final strike in Strike.values) strike.name,
  'counter',
  'dodge',
  'parry',
  'resist',
  'miss',
  'shield',
  'ward',
  'shatter',
  'break',
  'hit',
  'turn',
  'finish_cut',
  'finish_crush',
  'finish_pierce',
  'finish_ash',
  'finish_fade',
  'finish_frost',
  'finish_lightning',
};

/// One instance per Fight route. Playback is unlocked by a user gesture.
/// No position polling. Pause music and discard effects in the background.
class FightSound with WidgetsBindingObserver {
  FightSound({FightSettings? settings, AudioPlayer Function()? createPlayer})
    : _settings = settings ?? fightSettings,
      _create = createPlayer ?? _createNative;

  static AudioPlayer _createNative() => AudioPlayer()..positionUpdater = null;
  final AudioPlayer Function() _create;
  final FightSettings _settings;
  late final _Voice _music = _Voice(_create, loop: true);
  final _voices = <_Voice>[];
  static const _limit = 4;
  int _next = 0;
  bool _enabled = false, _disposed = false;
  bool _visible = true, _foreground = true;
  bool get _paused => !_visible || !_foreground;
  double get _level => _settings.volume * _settings.fx;

  void enable() {
    if (_enabled || _disposed) return;
    _enabled = true;
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _settings.addListener(_sync);
    final state = binding.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _sync();
  }

  void play(String track, {String? eventId}) {
    if (!_enabled ||
        _paused ||
        _disposed ||
        _level <= 0 ||
        !_effects.contains(track)) {
      return;
    }
    if (_voices.length < _limit) _voices.add(_Voice(_create));
    _voices[_next].cue(track, _level, eventId: eventId);
    _next = (_next + 1) % _limit;
  }

  /// Cancel the current cues for one action, or all effects when skipping
  /// the scene. The soundtrack runs on a separate channel.
  void stopEffects({String? eventId}) {
    if (_disposed) return;
    for (final voice in _voices) {
      voice.silence(eventId: eventId);
    }
  }

  void _sync() {
    if (_disposed || !_enabled) return;
    final level = _paused ? 0.0 : _settings.volume * _settings.music;
    final track = _settings.track;
    if (level > 0 && fightTracks.containsKey(track)) {
      _music.cue(track, level);
    } else {
      _music.silence();
    }
    for (final voice in _voices) {
      if (_paused || _level <= 0) {
        voice.silence();
      } else {
        voice.setLevel(_level);
      }
    }
  }

  /// A covered route stays silent even if the application itself resumes.
  /// This can be set before the first user gesture.
  void setVisible(bool value) {
    if (_disposed || _visible == value) return;
    _visible = value;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_enabled) {
      WidgetsBinding.instance.removeObserver(this);
      _settings.removeListener(_sync);
      _music.close();
      for (final voice in _voices) {
        voice.close();
      }
    }
  }
}

/// One in-flight operation and one latest intent per channel. If several
/// actions arrive during an asynchronous decode, discard superseded cues.
class _Voice {
  _Voice(this.create, {this.loop = false});
  final AudioPlayer Function() create;
  final bool loop;
  AudioPlayer? _player;
  bool _closed = false;
  bool _busy = false, _playingOrStarting = false;
  Future<void>? _interrupt;
  int _revision = 0, _cue = 0, _loadedCue = -1, _started = -1;
  String? _wanted, _loaded, _eventId;
  double _gain = 0;

  void cue(String track, double level, {String? eventId}) {
    if (loop && track == _wanted) {
      setLevel(level);
      return;
    }
    _eventId = eventId;
    _wanted = track;
    _cue++;
    _gain = level;
    _changed();
  }

  void setLevel(double value) {
    if (_wanted == null || value == _gain) return;
    _gain = value;
    _changed();
  }

  void silence({String? eventId}) {
    if (_wanted == null || (eventId != null && eventId != _eventId)) return;
    // Invalidate pending setSource/setVolume before they can resume this cue.
    _eventId = null;
    _wanted = null;
    _changed();
  }

  void close() {
    _closed = true;
    _changed();
  }

  void _changed() {
    _revision++;
    if (!_busy) {
      unawaited(_drain());
    } else if ((_closed || _wanted == null) && _playingOrStarting) {
      // Playback may already be audible while resume() is still awaiting
      // acknowledgement. Interrupt now, before another action can reuse it.
      _interrupt ??= _interruptPlayback();
    }
  }

  Future<void> _interruptPlayback() async {
    try {
      if (loop) {
        await _player?.pause();
      } else {
        await _player?.stop();
      }
    } catch (_) {
      // The serialized transport retries after the in-flight call finishes.
    }
  }

  Future<void> _release() async {
    final player = _player;
    _player = null;
    _playingOrStarting = false;
    _loaded = null;
    _started = -1;
    try {
      await _interrupt;
      await player?.dispose();
    } catch (_) {
      // An unavailable native audio device must not block a turn.
    }
  }

  Future<void> _drain() async {
    _busy = true;
    while (true) {
      if (_interrupt != null) {
        await _interrupt;
        _interrupt = null;
      }
      if (_closed) {
        await _release();
        return;
      }
      final revision = _revision;
      try {
        final track = _wanted;
        if (track == null) {
          _playingOrStarting = false;
          if (loop) {
            await _player?.pause();
          } else {
            await _player?.stop();
            _loaded = null;
          }
        } else {
          final p = _player ??= create();
          final cue = _cue;
          if (track != _loaded || (!loop && cue != _loadedCue)) {
            await p.setReleaseMode(
              loop ? ReleaseMode.loop : ReleaseMode.release,
            );
            if (revision != _revision) continue;
            _playingOrStarting = false;
            if (_loaded != null) await p.stop();
            if (revision != _revision) continue;
            _loaded = null;
            // AudioCache fetches the whole MP3 before HTMLAudioElement
            // issues its own range request. The browser can stream the same
            // allowlisted asset relative to <base> in a single request.
            final path = 'fight/$track.mp3';
            await p.setSource(
              kIsWeb ? UrlSource('assets/assets/$path') : AssetSource(path),
            );
            // A gain adjustment is a new revision of the same cue. Keep
            // its decoded source instead of starting a second load.
            _loaded = track;
            _loadedCue = cue;
            if (revision != _revision) continue;
          }
          await p.setVolume(_gain);
          if (revision != _revision) continue;
          if ((loop && p.state != PlayerState.playing) || cue != _started) {
            _playingOrStarting = true;
            await p.resume();
            _started = cue;
          }
        }
      } catch (_) {
        // A failed volume change can leave a native loop playing even
        // after we forget the track. Release it and recreate lazily.
        if (revision == _revision) _wanted = null;
        await _release();
      }
      if (revision == _revision) break;
    }
    _busy = false;
  }
}
