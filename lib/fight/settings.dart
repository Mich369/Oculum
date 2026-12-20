import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'motion.dart';
import 'field_ink.dart';
import 'panels.dart';
export 'panels.dart';

final fightSettings = FightSettings();
VoidCallback? rerunFightProbe;

const fightTracks = {
  'eiva': 'La chiusa di Eiva',
  'rame': 'Rame fatato',
  'ombra': 'Ombra',
  'assedio': 'Assedio',
};
const _fields = {
  'master': 'Scelta del Master',
  'monster': 'Mostro più forte',
  'colour': 'Colore',
};
const fightProfiles = {
  Detail.light: 'Leggero',
  Detail.balanced: 'Bilanciato',
  Detail.full: 'Completo',
};
const _speeds = [1.0, 1.5, 2.0, 3.0];

/// Device preferences only. The campaign serializer never receives this object.
class FightSettings extends ChangeNotifier {
  static const key = 'oculum.fight.visual.v1';
  Detail detail = Detail.light;
  Detail _measured = Detail.light;
  bool flame = true;
  bool _manualFlame = false;
  bool _measuredFlame = true;
  bool get mayProbeFlame => !_manualFlame || flame;
  bool motion = true;
  double speed = 1;
  String field = 'master';
  Color tint = const Color(0xff13444b);
  final _looks = <String, FieldInk>{};
  String _savedInks = '{}';
  FieldInk look(String key) => _looks[key] ?? const FieldInk();

  void _editLook(String key, FieldInk ink) {
    _looks.remove(key);
    if (!ink.empty && key.isNotEmpty && key.length <= 96) _looks[key] = ink;
    while (_looks.length > 64) {
      _looks.remove(_looks.keys.first);
    }
    _savedInks = jsonEncode({
      for (final e in _looks.entries) e.key: e.value.encode(),
    });
  }

  /// In-game callers wait for load before editing. The standalone sample
  /// shares the rendering path without touching storage, even on Apply.
  void setLook(String key, FieldInk ink, {bool inMemory = false}) {
    if (inMemory) {
      _editLook(key, ink);
      notifyListeners();
    } else {
      apply(() => _editLook(key, ink));
    }
  }

  String track = 'eiva';
  double volume = .75, music = .35, fx = .9;
  bool manual = false;
  String benchmark = '';
  bool _probing = false;
  bool get probing => _probing;
  bool get needsProbe => !manual && benchmark.isEmpty;
  bool temporary = false;
  bool _readFailed = false;

  Future<void>? _loading;
  bool _loaded = false;
  final _pending = <String, Object>{};
  bool _saving = false, _dirty = false;

  Map<String, Object> _snapshot() => {
    'profile': detail.name,
    'measured': _measured.name,
    'manual': manual,
    'test': benchmark,
    'motion': motion,
    'flame': flame,
    'manualFlame': _manualFlame,
    'measuredFlame': _measuredFlame,
    'speed': speed,
    'field': field,
    'tint': tint.toARGB32(),
    'inks': _savedInks,
    'track': track,
    'volume': volume,
    'music': music,
    'fx': fx,
  };

  Future<void> load() =>
      _loaded ? Future<void>.value() : (_loading ??= _read());

  Future<void> _read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.get(key);
      final item = data is String ? jsonDecode(data) : null;
      if (item is Map) {
        final map = {...item, ..._pending};
        Detail profile(String key) => Detail.values.firstWhere(
          (d) => d.name == map[key],
          orElse: () => Detail.light,
        );
        double level(String key, double fallback) {
          final d = map[key];
          return d is num && d.isFinite ? d.clamp(0, 1).toDouble() : fallback;
        }

        manual = map['manual'] == true;
        if (map['test'] is String) benchmark = (map['test'] as String).trim();
        // The old first-run gate treated a missing app preference as "off".
        // Retry only that case, never a user's skip or a manual profile.
        if (!manual &&
            !map.containsKey('manualFlame') &&
            map['motion'] != false &&
            map['flame'] != false &&
            benchmark == 'Test saltato · effetti disattivati') {
          benchmark = '';
        }
        _measured = benchmark.isEmpty ? Detail.light : profile('measured');
        detail = manual ? profile('profile') : _measured;
        // Prior versions only disabled Flame on an explicit user action.
        _manualFlame =
            map['manualFlame'] == true ||
            (!map.containsKey('manualFlame') && map['flame'] == false);
        _measuredFlame = map['measuredFlame'] != false;
        flame = manual || _manualFlame ? map['flame'] != false : _measuredFlame;
        motion = map['motion'] != false;
        if (_speeds.contains(map['speed'])) {
          speed = (map['speed'] as num).toDouble();
        }
        if (_fields.containsKey(map['field'])) field = map['field'];
        if (fightTracks.containsKey(map['track'])) track = map['track'];
        if (map['tint'] is int) tint = Color(map['tint'] as int).withAlpha(255);
        final stored = map['inks'];
        if (stored is String && stored.length < 512 * 1024) {
          try {
            final raw = jsonDecode(stored);
            if (raw is Map) {
              for (final e in raw.entries.take(64)) {
                if (e.key is String && e.key.length <= 96 && e.key.isNotEmpty) {
                  final look = FieldInk.read(e.value);
                  if (!look.empty) _looks[e.key] = look;
                }
              }
              _savedInks = jsonEncode({
                for (final e in _looks.entries) e.key: e.value.encode(),
              });
            }
          } on FormatException {
            // Damage to a colour preset never invalidates sound or graphics.
          }
        }
        volume = level('volume', volume);
        music = level('music', music);
        fx = level('fx', fx);
      }
    } catch (_) {
      _readFailed = true;
      temporary = true;
      benchmark = 'Test non disponibile · preferenze locali non leggibili';
    } finally {
      _loaded = true;
      _pending.clear();
      notifyListeners();
    }
  }

  /// Changes made before the first read finishes take precedence per key.
  void apply(VoidCallback callback) {
    final old = _snapshot();
    callback();
    if (old['profile'] != detail.name) manual = true;
    if (old['flame'] != flame) _manualFlame = true;
    _changed(old);
  }

  void select(Detail? choice) {
    final old = _snapshot();
    manual = choice != null;
    detail = choice ?? _measured;
    if (!_loaded) _pending['manual'] = manual;
    if (!manual && !_manualFlame) flame = _measuredFlame;
    _changed(old);
  }

  /// Save a safe result before the first frame. Even termination without a
  /// lifecycle notification cannot restore a previous high automatic setting.
  void beginProbe() {
    final old = _snapshot();
    _probing = true;
    _measured = Detail.light;
    benchmark = 'Test interrotto';
    if (!manual) detail = Detail.light;
    _changed(old);
  }

  void probeResult(Detail chosen, String result, {bool? useFlame}) {
    // An unusually quick probe may finish before a stored manual preference
    // has been read. Resolve the saved preference before applying a result.
    if (!_loaded) {
      unawaited(
        load().then((_) => probeResult(chosen, result, useFlame: useFlame)),
      );
      return;
    }
    final old = _snapshot();
    _probing = false;
    _measured = chosen;
    benchmark = result;
    if (useFlame != null) _measuredFlame = useFlame;
    if (!manual) {
      detail = chosen;
      if (!_manualFlame) flame = _measuredFlame;
    }
    _changed(old);
  }

  void _changed(Map<String, Object> old) {
    if (!_loaded) {
      final current = _snapshot();
      for (final entry in current.entries) {
        if (entry.value != old[entry.key]) _pending[entry.key] = entry.value;
      }
      if (manual) _pending['profile'] = detail.name;
    }
    notifyListeners();
    _dirty = true;
    if (!_saving) unawaited(_persist());
  }

  Future<void> _persist() async {
    _saving = true;
    try {
      await load();
      // Never replace a manual setting we could not read.
      if (_readFailed) return;
      final prefs = await SharedPreferences.getInstance();
      while (_dirty) {
        _dirty = false;
        final wasTemporary = temporary;
        temporary = !await prefs.setString(key, jsonEncode(_snapshot()));
        if (wasTemporary != temporary) notifyListeners();
      }
    } catch (_) {
      temporary = true;
      notifyListeners();
    } finally {
      _saving = false;
    }
  }
}

Future<void> showFightSettings(
  BuildContext context, {
  VoidCallback? editInk,
  String? scope,
  String? Function()? readInkScope,
  FightPanels? panels,
}) async {
  final s = fightSettings;
  final personal = scope ?? readInkScope?.call();
  bool current() =>
      context.mounted &&
      panels?.closed != true &&
      (readInkScope == null || readInkScope() == personal);
  await s.load();
  if (!current() || !context.mounted) return;
  // Settings can also be opened from the sheet, outside the Eiva route.
  // Stop accepting input if its profile changes while the sheet is open.
  ModalRoute<dynamic>? owner;
  void check(Duration _) {
    final route = owner;
    if (route == null || !route.isActive) return;
    if (!current()) {
      route.navigator?.removeRoute(route);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback(check);
  }

  final run = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xff091d25),
    constraints: const BoxConstraints(maxWidth: 620),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: Color(0xff386065)),
    ),
    builder: (context) {
      if (panels?.track(context) == false) return const SizedBox.shrink();
      if (readInkScope != null && owner == null) {
        owner = ModalRoute.of(context);
        WidgetsBinding.instance.addPostFrameCallback(check);
      }
      return Theme(
        data: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: mint,
            brightness: Brightness.dark,
            primary: mint,
            surface: const Color(0xff091d25),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .87,
            child: ListenableBuilder(
              listenable: s,
              builder: (context, _) =>
                  _panel(context, s, editInk, personal, current),
            ),
          ),
        ),
      );
    },
  );
  owner = null;
  if (!current()) return;
  if (run == true) rerunFightProbe?.call();
  if (run == false && context.mounted) editInk?.call();
}

Widget _panel(
  BuildContext context,
  FightSettings s,
  VoidCallback? editInk,
  String? scope,
  bool Function() current,
) {
  final view = scope == null || scope.isEmpty ? null : s.look(scope);
  final source = view?.source ?? s.field;
  void chooseField(String mode) {
    if (view == null || !current()) return;
    final active = s.look(scope!);
    s.setLook(scope, active.switchSource(mode, fallback: s.field));
  }

  void chooseSwatch(Color color) {
    if (view == null || !current()) return;
    final active = s.look(scope!);
    s.setLook(
      scope,
      active.field(InkRamp(color, color, strength: 1), 'colour'),
    );
  }

  bool picked(Color c) => view?.base == null
      ? c == s.tint
      : view!.base!.first == c && view.base!.last == c;
  Widget heading(String label) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      label.toUpperCase(),
      style: const TextStyle(
        color: gold,
        fontWeight: FontWeight.w700,
        fontSize: 13,
        letterSpacing: 1.4,
      ),
    ),
  );
  Widget options<T>(Map<T, String> labels, T chosen, ValueChanged<T> change) =>
      Wrap(
        spacing: 8,
        children: [
          for (final option in labels.entries)
            ChoiceChip(
              selected: chosen == option.key,
              label: Text(option.value),
              onSelected: (_) => change(option.key),
            ),
        ],
      );
  Widget level(String label, double value, ValueChanged<double> setter) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label  ·  ${(value * 100).round()}%'),
          Semantics(
            label: label,
            child: Slider(
              value: value,
              divisions: 20,
              onChanged: (v) => s.apply(() => setter(v)),
            ),
          ),
        ],
      );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ListTile(
        contentPadding: const EdgeInsets.only(left: 20, right: 6),
        title: const Text(
          'Grafica e suoni',
          style: TextStyle(
            color: ivory,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          s.temporary
              ? 'Memoria locale non disponibile. Modifiche temporanee.'
              : 'Fight  /  Solo su questo dispositivo',
        ),
        trailing: IconButton(
          tooltip: 'Chiudi',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close),
        ),
      ),
      const Divider(height: 1),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (editInk != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.palette_outlined, color: gold),
                  title: const Text('Colori del Fight'),
                  subtitle: const Text('Squadre e campo · solo per te'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, false),
                ),
              heading('Qualità · ${fightProfiles[s.detail]}'),
              options<Detail?>(
                {null: 'Automatica', ...fightProfiles},
                s.manual ? s.detail : null,
                s.select,
              ),
              const SizedBox(height: 4),
              Text(
                s.probing
                    ? 'Test locale in corso'
                    : s.benchmark.isEmpty
                    ? 'Test locale ancora da eseguire'
                    : s.benchmark,
              ),
              if (rerunFightProbe != null)
                TextButton.icon(
                  icon: const Icon(Icons.speed),
                  label: const Text('Rifai il test'),
                  onPressed: s.probing
                      ? null
                      : () => Navigator.pop(context, true),
                ),
              if (s.manual)
                const Text('Il test mantiene la tua scelta manuale.'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Effetti con Flame'),
                subtitle: Text(
                  !s.flame && s.mayProbeFlame
                      ? 'Il test ha scelto Flutter per rendere più fluidi gli effetti.'
                      : 'Se disattivato, disegna gli effetti con Flutter.',
                ),
                value: s.flame,
                onChanged: (v) => s.apply(() => s.flame = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Animazioni'),
                subtitle: const Text(
                  'Il risultato dei tiri resta sempre visibile.',
                ),
                value: s.motion,
                onChanged: (v) => s.apply(() => s.motion = v),
              ),
              if (s.motion)
                options(
                  {1.0: '1×', 1.5: '1,5×', 2.0: '2×', 3.0: '3×'},
                  s.speed,
                  (v) => s.apply(() => s.speed = v),
                ),
              if (view != null) ...[
                heading('Sfondo del campo · solo per te'),
                options(_fields, source, chooseField),
                if (source == 'colour')
                  Wrap(
                    children: [
                      for (final entry in const {
                        0xff13444b: 'Laguna',
                        0xff14335d: 'Oceano',
                        0xff204433: 'Bosco',
                        0xff603628: 'Rame',
                        0xff67253c: 'Granato',
                        0xff402d58: 'Ametista',
                        0xff18252d: 'Antracite',
                      }.entries)
                        IconButton(
                          tooltip: entry.value,
                          isSelected: picked(Color(entry.key)),
                          onPressed: () => chooseSwatch(Color(entry.key)),
                          icon: CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(entry.key),
                            child: picked(Color(entry.key))
                                ? const Icon(
                                    Icons.check,
                                    color: ivory,
                                    size: 20,
                                  )
                                : null,
                          ),
                        ),
                    ],
                  ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 18),
                  child: Text(
                    'Apri una scheda in una campagna per scegliere il tuo sfondo del Fight.',
                  ),
                ),
              heading('Musica'),
              options(fightTracks, s.track, (v) => s.apply(() => s.track = v)),
              heading('Livelli audio'),
              level('Volume generale', s.volume, (v) => s.volume = v),
              level('Musica', s.music, (v) => s.music = v),
              level('Effetti', s.fx, (v) => s.fx = v),
            ],
          ),
        ),
      ),
    ],
  );
}
