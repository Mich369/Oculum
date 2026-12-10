import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_room_heroes.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_progress.dart';

const _empty = OculumLiteProgress();
const _brigante = OculumLiteProgress(unlockedHeroes: {LiteHero.brigantePet});
const _other = OculumLiteProgress(scostubanditoUnlocked: true);

List<dynamic> _wire(Iterable<LiteHero> heroes) =>
    jsonDecode(jsonEncode(LiteRoomHeroes.write(heroes))) as List<dynamic>;

void main() {
  test('the guest sees the host Brigante before ready without gaining it', () {
    final host = LiteRoomHeroes();
    final now = DateTime.utc(2026, 12, 2);
    final guestData = _wire(LiteRoomHeroes.available(_other));
    expect(host.update('guest', 'device', guestData, now), isTrue);
    final lobbyData = _wire(
      LiteRoomHeroes.available(_brigante, shared: host.shared),
    );
    final guestPicker = LiteRoomHeroes.available(
      _other,
      shared: LiteRoomHeroes.read(lobbyData),
    );
    expect(guestPicker, contains(LiteHero.brigantePet));
    expect(lobbyData, contains(LiteHero.scostubandito.name));
    expect(_other.canPlay(LiteHero.brigantePet), isFalse);
    expect(
      LiteRoomHeroes.available(_other),
      isNot(contains(LiteHero.brigantePet)),
    );
    expect(
      LiteRoomHeroes.available(_brigante),
      isNot(contains(LiteHero.scostubandito)),
    );
  });

  test('replacement save, departure and room reset withdraw the old share', () {
    final host = LiteRoomHeroes();
    final now = DateTime.utc(2026, 12, 2);
    final brigante = _wire(LiteRoomHeroes.available(_brigante));
    final empty = _wire(LiteRoomHeroes.available(_empty));
    host.update('guest', 'old-device', brigante, now);
    expect(host.shared, {LiteHero.brigantePet});
    host.update('guest', 'new-device', brigante, now);
    expect(host.update('guest', 'old-device', null, now), isFalse);
    expect(host.shared, {LiteHero.brigantePet});
    expect(host.update('guest', 'new-device', empty, now), isTrue);
    expect(host.shared, isEmpty);
    host.update('guest', 'new-device', brigante, now);
    expect(host.update('guest', 'new-device', null, now), isTrue);
    expect(host.shared, isEmpty);
    host.update('guest', 'another-device', brigante, now);
    host.clear();
    expect(host.shared, isEmpty);
  });

  test('a heartbeat refreshes expiry and unknown names are ignored', () {
    final host = LiteRoomHeroes();
    final start = DateTime.utc(2026, 12, 2);
    final heroes = [LiteHero.brigantePet.name, 'unknown', 123];
    expect(host.update('guest', 'device', heroes, start), isTrue);
    expect(host.shared, {LiteHero.brigantePet});
    expect(
      host.update(
        'guest',
        'device',
        heroes,
        start.add(const Duration(seconds: 60)),
      ),
      isFalse,
    );
    expect(host.expire(start.add(const Duration(seconds: 91))), isFalse);
    expect(host.expire(start.add(const Duration(seconds: 151))), isTrue);
    expect(host.shared, isEmpty);
    expect(LiteRoomHeroes.read(null), isEmpty);
    expect(
      LiteRoomHeroes.read(List.filled(LiteHero.values.length + 1, 'a')),
      isEmpty,
    );
  });
}
