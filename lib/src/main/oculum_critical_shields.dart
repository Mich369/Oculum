part of '../../main.dart';

int _criticalCount(Object? raw, [int limit = oculumMaxCriticalShields]) {
  if (raw is num) return raw.isFinite ? raw.clamp(0, limit).toInt() : 0;
  if (raw is! String) return 0;
  final text = raw.trim();
  final n = int.tryParse(text);
  if (n != null) return n.clamp(0, limit);
  // A pasted decimal integer can overflow the platform's int parser.
  return text.length > 15 && RegExp(r'^\+?[0-9]+$').hasMatch(text) ? limit : 0;
}

bool _isLunarOrderId(Object? id) =>
    id == 'mostro_lunare' || id == 'mostro_lunare_demoniaco';

int _linkedCriticalShieldsForSheet(Map sheet) {
  final id = sheet['monsterBookSourceId'];
  if (!_isLunarOrderId(id)) return 0;
  final runtime = sheet['planarRuntime'];
  final rules = monsterBookEntryById(id as String)?.encounterRules;
  int rule(String key, int fallback) => readIntValue(
    runtime is Map ? runtime[key] : null,
    fallback: readIntValue(rules?[key], fallback: fallback),
  );
  final crystals = runtime is Map ? runtime['lunarCrystals'] : null;
  final intact = crystals is Map
      ? oculumLunarCrystalIds.where((k) => readIntValue(crystals[k]) > 0).length
      : rule('crystalHits', 3) > 0
      ? oculumLunarCrystalIds.length
      : 0;
  final perCrystal = _criticalCount(rule('criticalShieldsPerCrystal', 1));
  return _criticalCount(intact * perCrystal);
}

int _sheetPersonalCriticalShields(Map sheet) => _criticalCount(
  sheet['scudoCritico'],
  oculumMaxCriticalShields - _linkedCriticalShieldsForSheet(sheet),
);

/// Limit a mutable sheet or a merged copy. Partial payloads that deliberately
/// omit the field stay private. Never create crystal state while reading.
void oculumClampSheetCriticalShields(Map sheet) {
  if (!sheet.containsKey('scudoCritico')) return;
  final prior = sheet['scudoCritico'];
  final bounded = _sheetPersonalCriticalShields(sheet);
  if (prior == bounded || prior == '$bounded') return;
  sheet['scudoCritico'] = prior is num ? bounded : '$bounded';
}

Map<String, dynamic> _copySheetWithShieldLimit(Map raw) {
  final copy = Map<String, dynamic>.from(raw);
  oculumClampSheetCriticalShields(copy);
  return copy;
}

// A campaign may remain closed for several sessions. Preserve fields from
// old and future versions without opening its sheets or rewriting its file.
Map<String, dynamic> _copyCampaignWithShieldLimit(Map raw) {
  final copy = Map<String, dynamic>.from(raw);
  final sheets = raw['schedePersonaggio'];
  if (sheets is List) {
    copy['schedePersonaggio'] = [
      for (final s in sheets) s is Map ? _copySheetWithShieldLimit(s) : s,
    ];
  }
  return copy;
}

/// The sheet, quick eye and keyboard shortcuts all edit this controller.
/// Clamp before notifying listeners so autosave never sees extra charges.
class _CriticalShieldController extends TextEditingController {
  _CriticalShieldController(this.capacity) : super(text: '0');
  final int Function() capacity;

  @override
  set value(TextEditingValue next) {
    if (next.text.isEmpty) {
      super.value = next;
      return;
    }
    final fixed = '${_criticalCount(next.text, capacity())}';
    super.value = next.text == fixed
        ? next
        : TextEditingValue(
            text: fixed,
            selection: TextSelection.collapsed(offset: fixed.length),
          );
  }
}

extension _OculumCriticalShields on _OculumHomePageState {
  int get _personalShieldCapacity =>
      oculumMaxCriticalShields - lunarLinkedCriticalShields;
  int get _personalCriticalShields =>
      _criticalCount(scudoCriticoController.text, _personalShieldCapacity);
  int scudoCritico() {
    final linked = lunarLinkedCriticalShields;
    return linked +
        _criticalCount(
          scudoCriticoController.text,
          oculumMaxCriticalShields - linked,
        );
  }

  /// Return the actual change, so the log cannot promise a fourth charge.
  int _changeCriticalShields(int amount) {
    final before = _personalCriticalShields;
    final after =
        (before +
                amount.clamp(
                  -oculumMaxCriticalShields,
                  oculumMaxCriticalShields,
                ))
            .clamp(0, _personalShieldCapacity);
    scudoCriticoController.text = '$after';
    return after - before;
  }

  String get _criticalShieldFieldLabel {
    final linked = lunarLinkedCriticalShields;
    return linked == 0
        ? t('Scudo Critico', 'Critical Shield')
        : t(
            'Personali · $linked ${linked == 1 ? 'collegato' : 'collegati'}',
            'Personal · $linked linked',
          );
  }
}
