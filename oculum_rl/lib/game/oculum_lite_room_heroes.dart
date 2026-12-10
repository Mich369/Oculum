import '../services/oculum_lite_progress.dart';
import 'oculum_lite_run.dart';

/// Hero availability published by the owner of the room. A contribution
/// never changes a save and is replaced when the same account reconnects.
class LiteRoomHeroes {
  final _guests = <String, (String, Set<LiteHero>, DateTime)>{};

  Set<LiteHero> get shared => {
    for (final (_, heroes, _) in _guests.values) ...heroes,
  };

  static Iterable<LiteHero> available(
    OculumLiteProgress progress, {
    Set<LiteHero> shared = const {},
    Set<LiteHero> retry = const {},
  }) => LiteHero.values.where(
    (hero) =>
        progress.canPlay(hero) || shared.contains(hero) || retry.contains(hero),
  );

  static List<String> write(Iterable<LiteHero> heroes) => [
    for (final hero in heroes)
      if (hero.unlockHint != null) hero.name,
  ];

  static Set<LiteHero> read(Object? data) => {
    if (data is List && data.length <= LiteHero.values.length)
      for (final hero in LiteHero.values)
        if (hero.unlockHint != null && data.contains(hero.name)) hero,
  };

  bool update(String account, String session, Object? data, DateTime now) {
    final old = _guests[account];
    if (data == null) {
      if (old?.$1 != session) return false;
      _guests.remove(account);
      return true;
    }
    if (data is! List || data.length > LiteHero.values.length) return false;
    final heroes = read(data);
    _guests[account] = (session, heroes, now);
    return old == null ||
        old.$2.length != heroes.length ||
        !old.$2.containsAll(heroes);
  }

  bool expire(DateTime now) {
    final count = _guests.length;
    _guests.removeWhere(
      (_, entry) => now.difference(entry.$3) > const Duration(seconds: 90),
    );
    return _guests.length != count;
  }

  void clear() => _guests.clear();
}
