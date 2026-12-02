import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/oculum_save_profile.dart';
import 'oculum_lite_alert_dialogue.dart';
import 'oculum_lite_run.dart';
import 'oculum_lite_soundtrack.dart';

export 'oculum_lite_soundtrack.dart';

enum _AlertAudioPriority { dialogue, spotting, boss }

class OculumLiteAudio {
  OculumLiteAudio({this.cooperative = false});

  final bool cooperative;
  double get musicOutput => muted ? 0 : musicVolume * (cooperative ? .75 : 1);
  double get effectsOutput =>
      muted ? 0 : effectsVolume * (cooperative ? .60 : 1);
  static const _prefix = 'oculum/lite/audio/';
  static const defaultMusicVolume = .35;
  static const defaultEffectsVolume = .50;
  AudioPlayer? _music;
  AudioPlayer? _outgoingMusic;
  double _musicMix = 1;
  double _cueGain = 1;
  double _playingGain = 1;
  double _outgoingGain = 1;
  Timer? _musicRetry;
  int _musicRequest = 0;
  int _musicRetries = 0;
  AudioPlayer? _merchantVoice;
  AudioPlayer? _alertVoice;
  AudioPlayer? _shadowRay;
  Future<void> _rayTransition = Future.value();
  bool _rayWanted = false;
  final _effects = <String, AudioPlayer>{};
  Future<void> _transition = Future.value();
  Future<void> _voiceTransition = Future.value();
  int _voiceRequest = 0;
  Future<void> _alertTransition = Future.value();
  int _alertRequest = 0;
  bool _alertPreparing = false;
  double _alertGain = 1;
  _AlertAudioPriority? _alertPriority;
  final _soundtrack = LiteAdaptiveSoundtrack();
  (int, String)? _audioArena;
  String? _wantedTrack;
  String? _loadedTrack;
  bool _closed = false;
  bool muted = false;
  double musicVolume = defaultMusicVolume;
  double effectsVolume = defaultEffectsVolume;
  LiteRun? _run;
  LiteCombatImpact? _lastImpact;
  double _lastEffectTime = -1;
  (int, int, double, LiteBurstKind)? _lastBurst;
  (int, String, int)? _spottingScope;
  final _lastSpotting = <LiteEnemyKind, double>{};
  double _spottingTime = 0;

  static String preferenceKey(String name) =>
      oculumProfiledStorageKey('oculum_lite_audio_$name');

  void restorePreferences(SharedPreferences? preferences) {
    double read(String name, double fallback) {
      final value = preferences?.get(preferenceKey(name));
      return value is num && value.isFinite
          ? value.toDouble().clamp(0.0, 1.0)
          : fallback;
    }

    musicVolume = read('musica', defaultMusicVolume);
    effectsVolume = read('effetti', defaultEffectsVolume);
    muted = preferences?.get(preferenceKey('muto')) == true;
    applyVolumes();
  }

  void update(
    LiteRun? run, {
    required bool playing,
    int viewerId = 0,
    bool shopping = false,
  }) {
    if (!identical(run, _run)) {
      _run = run;
      _lastImpact = null;
      _lastEffectTime = -1;
    }
    _updateRay(playing && run?.shadowRays.isNotEmpty == true);
    _useAudioArena(run == null ? null : (run.seed, run.inputArena));
    if (!playing || shopping) _stopEncounterClip();
    if (run == null) _soundtrack.reset();
    final cue = run != null && (playing || shopping)
        ? _soundtrack.cue(run, viewerId: viewerId, shopping: shopping)
        : null;
    final gainChanged = _cueGain != _soundtrack.gain;
    _cueGain = _soundtrack.gain;
    if (cue?.banditIntro == true) {
      _playAlertClip(
        () async => LiteBanditVoice.bossGranScostumato.asset,
        _AlertAudioPriority.boss,
      );
    }
    final wanted = muted || musicVolume == 0 ? null : cue?.track;
    if (wanted == _wantedTrack) {
      if (gainChanged) {
        _playingGain = _cueGain;
        unawaited(_try(_applyMusicVolumes));
      }
      return;
    }
    _wantedTrack = wanted;
    _musicRetry?.cancel();
    _musicRetries = 0;
    _queueTrack(wanted, ++_musicRequest);
  }

  void _useAudioArena((int, String)? arena) {
    if (arena == _audioArena) return;
    _audioArena = arena;
    _stopEncounterClip();
  }

  void _stopEncounterClip() {
    if (_alertPriority == _AlertAudioPriority.spotting ||
        _alertPriority == _AlertAudioPriority.boss) {
      _stopAlertChannel();
    }
  }

  void _queueTrack(String? track, int request) {
    _transition = _transition.then((_) => _applyTrack(track, request));
  }

  bool _currentTrackRequest(int request) =>
      !_closed && request == _musicRequest;

  Future<void> _applyMusicVolumes() async {
    await _music?.setVolume(musicOutput * _playingGain * _musicMix);
    await _outgoingMusic?.setVolume(
      musicOutput * _outgoingGain * (1 - _musicMix),
    );
  }

  Future<void> _applyTrack(String? track, int request) => _try(
    () async {
      if (!_currentTrackRequest(request)) return;
      final previous = _music;
      if (track == null) {
        await previous?.pause();
        return;
      }
      if (_loadedTrack == track && previous != null) {
        _playingGain = _cueGain;
        await _applyMusicVolumes();
        if (_currentTrackRequest(request)) await previous.resume();
        return;
      }
      final incoming = AudioPlayer();
      var adopted = false;
      try {
        await incoming.setReleaseMode(ReleaseMode.loop);
        if (!_currentTrackRequest(request)) return;
        await incoming.play(
          AssetSource('$_prefix$track.wav'),
          volume: previous == null ? musicOutput * _cueGain : 0,
        );
        if (!_currentTrackRequest(request)) return;
        _outgoingMusic = previous;
        _outgoingGain = _playingGain;
        _music = incoming;
        _loadedTrack = track;
        _playingGain = _cueGain;
        _musicMix = previous == null ? 1 : 0;
        adopted = true;
        if (previous != null) {
          for (var step = 1; step <= 8 && _currentTrackRequest(request); step++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            if (!_currentTrackRequest(request)) break;
            final progress = step / 8;
            _musicMix = progress * progress * (3 - 2 * progress);
            await _applyMusicVolumes();
          }
        }
      } finally {
        if (adopted) {
          _outgoingMusic = null;
          _musicMix = 1;
          await previous?.dispose();
          await _applyMusicVolumes();
        } else {
          await incoming.dispose();
        }
      }
    },
    onFailure: () {
      if (track == null ||
          !_currentTrackRequest(request) ||
          musicOutput == 0 ||
          _musicRetries >= 3) {
        return;
      }
      // A temporary output or decoding error must not leave this cue silent.
      final backoff = Duration(milliseconds: 250 << _musicRetries);
      _musicRetries++;
      _musicRetry = Timer(backoff, () => _queueTrack(track, request));
    },
  );

  void applyVolumes() {
    unawaited(_try(_applyMusicVolumes));
    for (final effect in _effects.values) {
      unawaited(_try(() => effect.setVolume(effectsOutput)));
    }
    final ray = _shadowRay;
    if (ray != null) {
      unawaited(_try(() => ray.setVolume(effectsOutput * .54)));
    }
    final voice = _merchantVoice;
    if (voice != null) {
      unawaited(_try(() => voice.setVolume(effectsOutput)));
    }
    final alert = _alertVoice;
    if (muted || effectsVolume == 0) {
      _stopAlertChannel();
    } else if (alert != null) {
      unawaited(_try(() => alert.setVolume(effectsOutput * .86 * _alertGain)));
    }
  }

  void _updateRay(bool active) {
    final wanted = active && !muted && effectsVolume > 0 && !_closed;
    if (wanted == _rayWanted) return;
    _rayWanted = wanted;
    _rayTransition = _rayTransition.then(
      (_) => _try(() async {
        if (_closed || wanted != _rayWanted) return;
        if (!wanted) {
          await _shadowRay?.stop();
          return;
        }
        final player = _shadowRay ??= AudioPlayer();
        await player.setReleaseMode(ReleaseMode.loop);
        if (_closed || !_rayWanted) return;
        await player.play(
          AssetSource('${_prefix}filo-ombra.wav'),
          volume: effectsOutput * .54,
        );
      }),
    );
  }

  void combatSounds(LiteRun run) {
    _updateRay(run.shadowRays.isNotEmpty);
    String? sound;
    var highest = 0;
    final impacts = run.combatImpacts;
    final previous = _lastImpact;
    final hasPrevious = previous != null && impacts.contains(previous);
    var afterPrevious = !hasPrevious;
    for (final impact in impacts) {
      if (identical(impact, previous)) {
        afterPrevious = true;
      } else if (afterPrevious &&
          !impact.silent &&
          run.time - impact.time <= .1) {
        final (name, priority) = switch (impact.target) {
          LiteImpactTarget.clash => ('clash', 5),
          LiteImpactTarget.verdict => ('sentenza', 4),
          LiteImpactTarget.fissure => ('colpo', 2),
          LiteImpactTarget.explosion => ('clash', 4),
          LiteImpactTarget.emberRebirth => ('sentenza', 4),
          LiteImpactTarget.artCast => ('colpo', 2),
          LiteImpactTarget.chamberStrike ||
          LiteImpactTarget.stormRelease => ('sentenza', 4),
          LiteImpactTarget.stormRebirth => ('scatto-arcano', 5),
          LiteImpactTarget.bunnysHeal ||
          LiteImpactTarget.irideHeal => ('', 0),
          LiteImpactTarget.bellResonance => ('sentenza', 3),
          LiteImpactTarget.materiaDodge => ('scatto-arcano', 2),
          LiteImpactTarget.bestiaryCast when impact.life == 1 => (
            'sentenza',
            2,
          ),
          LiteImpactTarget.bestiaryCast
              when impact.life == LiteBestiaryCue.turrisSpark.index + 1 => ('sentenza', 4),
          LiteImpactTarget.bestiaryCast => ('scatto-inchiostro', 2),
          LiteImpactTarget.frontierCast when impact.life == 5 => ('scudo', 2),
          LiteImpactTarget.frontierCast => ('scatto-arcano', 2),
          LiteImpactTarget.player when impact.life > 0 => ('ferita', 3),
          _ when impact.shield > 0 => ('scudo', 2),
          _ when impact.life > 0 => ('colpo', 1),
          _ => ('', 0),
        };
        if (priority > highest) {
          sound = name;
          highest = priority;
        }
      }
    }
    if (impacts.isNotEmpty) _lastImpact = impacts.last;
    if (sound != null && (highest >= 4 || run.time - _lastEffectTime >= .075)) {
      _lastEffectTime = run.time;
      playEffect(sound);
    }
  }

  void burstSound(LiteRun run, int fighterId) {
    final trace = run.burstTraceFor(fighterId);
    // World time accelerates with the floor, but co-op frames arrive on real time.
    if (trace == null || run.time - trace.startedAt > .24 * run.arenaSpeed) {
      return;
    }
    final key = (run.seed, fighterId, trace.startedAt, trace.kind);
    if (_lastBurst == key) return;
    _lastBurst = key;
    switch (trace.kind) {
      case LiteBurstKind.dash:
        playEffect('scatto-inchiostro');
      case LiteBurstKind.phase || LiteBurstKind.open || LiteBurstKind.veil:
        playEffect('scatto-arcano');
      case LiteBurstKind.clash:
        break;
    }
  }

  void banditSpottingSound(LiteRun run, int fighterId) {
    if (run.finished) return;
    final arena = run.inputArena;
    _useAudioArena((run.seed, arena));
    final scope = (run.seed, arena, fighterId);
    if (_spottingScope != scope || run.time < _spottingTime) {
      _spottingScope = scope;
      _lastSpotting.clear();
    }
    _spottingTime = run.time;
    for (final impact in run.combatImpacts) {
      if (impact.target != LiteImpactTarget.banditSpotted ||
          impact.subjectId != fighterId ||
          run.time - impact.time > .36 * run.arenaSpeed) {
        continue;
      }
      final kind = impact.enemyKind;
      final file = switch (kind) {
        LiteEnemyKind.scostubandito => LiteBanditVoice.scostubandito.asset,
        LiteEnemyKind.granScostumato => LiteBanditVoice.granScostumato.asset,
        _ => null,
      };
      if (kind == null ||
          file == null ||
          impact.time <= (_lastSpotting[kind] ?? -1)) {
        continue;
      }
      _lastSpotting[kind] = impact.time;
      _playAlertClip(() async => file, _AlertAudioPriority.spotting);
    }
  }

  void playEffect(String name) => _playEffect(name);

  void _playEffect(String name) {
    if (_closed || muted || effectsVolume == 0) return;
    unawaited(
      _try(() async {
        final player = _effects.putIfAbsent(name, AudioPlayer.new);
        await player.stop();
        if (_closed || effectsOutput == 0) return;
        await player.play(
          AssetSource('$_prefix$name.wav'),
          volume: effectsOutput,
        );
      }),
    );
  }

  bool get alertSpeaking =>
      !_closed &&
      !muted &&
      effectsVolume > 0 &&
      (_alertPreparing || _alertVoice?.state == PlayerState.playing);

  void playAlert(LiteAlertDialogue line) => _playAlertClip(
    () async => line.voice?.asset ?? '${line.sound.asset}.wav',
    _AlertAudioPriority.dialogue,
  );

  void playSpatialAlert(LiteAlertDialogue line, double gain, double pan) =>
      _playAlertClip(
        () async => line.voice?.asset ?? '${line.sound.asset}.wav',
        _AlertAudioPriority.dialogue,
        gain: gain,
        pan: pan,
      );

  void _playAlertClip(
    Future<String> Function() resolveAsset,
    _AlertAudioPriority priority, {
    double gain = 1,
    double pan = 0,
  }) {
    if (_closed ||
        muted ||
        effectsVolume == 0 ||
        alertSpeaking && (_alertPriority?.index ?? -1) > priority.index) {
      return;
    }
    final request = ++_alertRequest;
    _alertPriority = priority;
    _alertGain = gain;
    _alertPreparing = true;
    _alertTransition = _alertTransition.then((_) async {
      try {
        await _try(() async {
          if (!_acceptAlert(request)) return;
          final asset = await resolveAsset();
          if (!_acceptAlert(request)) return;
          final player = _alertVoice ??= AudioPlayer();
          await player.stop();
          if (!_acceptAlert(request)) return;
          await _try(() => player.setBalance(pan));
          if (!_acceptAlert(request)) return;
          await player.play(
            AssetSource('$_prefix$asset'),
            volume: effectsOutput * .86 * gain,
          );
        });
      } finally {
        if (request == _alertRequest) _alertPreparing = false;
      }
    });
  }

  bool _acceptAlert(int request) =>
      !_closed && !muted && effectsVolume > 0 && request == _alertRequest;

  void stopAlert() {
    if (_alertPriority == _AlertAudioPriority.dialogue) _stopAlertChannel();
  }

  void _stopAlertChannel() {
    _alertRequest++;
    _alertPriority = null;
    _alertPreparing = false;
    if (_alertVoice != null) {
      _alertTransition = _alertTransition.then(
        (_) => _try(() async => _alertVoice?.stop()),
      );
    }
  }

  void playMerchantGreeting(String name) {
    final request = ++_voiceRequest;
    if (_closed || muted || effectsVolume == 0) return;
    _voiceTransition = _voiceTransition.then(
      (_) => _try(() async {
        if (_closed || request != _voiceRequest) return;
        final voice = _merchantVoice ??= AudioPlayer();
        await voice.stop();
        if (_closed ||
            request != _voiceRequest ||
            muted ||
            effectsVolume == 0) {
          return;
        }
        await voice.play(
          AssetSource('$_prefix$name.wav'),
          volume: effectsOutput,
        );
      }),
    );
  }

  void stopMerchantGreeting() {
    _voiceRequest++;
    _voiceTransition = _voiceTransition.then(
      (_) => _try(() async => _merchantVoice?.stop()),
    );
  }

  void dispose() {
    _closed = true;
    _musicRetry?.cancel();
    unawaited(
      _alertTransition.then((_) => _try(() async => _alertVoice?.dispose())),
    );
    unawaited(
      _rayTransition.then(
        (_) => _try(() async {
          await _shadowRay?.dispose();
        }),
      ),
    );
    unawaited(
      _voiceTransition.then(
        (_) => _try(() async {
          await _merchantVoice?.dispose();
        }),
      ),
    );
    unawaited(
      _transition.then(
        (_) => _try(() async {
          await _music?.dispose();
          for (final effect in _effects.values) {
            await effect.dispose();
          }
        }),
      ),
    );
  }

  static Future<void> _try(
    Future<void> Function() operation, {
    void Function()? onFailure,
  }) async {
    try {
      await operation();
    } on MissingPluginException {
      // The combat loop remains usable on hosts without an audio output.
    } on Exception {
      onFailure?.call();
    } on StateError {
      // The page can close while a platform player is still preparing.
      onFailure?.call();
    }
  }
}
