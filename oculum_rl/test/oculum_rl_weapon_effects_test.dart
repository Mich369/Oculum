import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

LiteRun _scene(LiteWeapon item) =>
    LiteRun(seed: 251, hero: LiteHero.evasore, weapon: item)
      ..enemies.clear()
      ..obstacles.clear()
      ..fauna.clear()
      ..stageClear = true
      ..position = const Point(10, 11);

void _attack(LiteRun run) {
  expect(run.attack(run.position + const Point<double>(6, 0)), isTrue);
  for (var i = 0; i < 20 && run.weaponReleaseAge(run.time) == null; i++) {
    run.step(.037);
  }
  expect(run.weaponReleaseAge(run.time), isNotNull);
}

Iterable<LiteCombatImpact> _fusionEffects(LiteRun run) => run.combatImpacts
    .where((impact) => impact.target == LiteImpactTarget.fusionStrike);

LiteRun _fusedScene(LiteWeapon secondary) {
  final run = _scene(LiteWeapon.spadaScudo)
    ..restHub = true
    ..obser = 500;
  run.ownedWeapons.add(secondary);
  expect(run.fuseWeapons(run.weapon, secondary), isTrue);
  run.restHub = false;
  _attack(run);
  return run;
}

void main() {
  test(
    'the fusion cue carries the emitted secondary and reads older frames',
    () {
      final run = _fusedScene(LiteWeapon.piccaVaitern);
      final effect = _fusionEffects(run).single;
      expect(effect.fusionWeapon, LiteWeapon.piccaVaitern);
      expect(effect.position, run.position);

      final payload = jsonDecode(
        jsonEncode(run.toJson(includeEffects: true)),
      ) as Map<String, dynamic>;
      final restored = LiteRun.fromJson(payload);
      expect(
        _fusionEffects(restored).single.fusionWeapon,
        LiteWeapon.piccaVaitern,
      );
      expect(_fusionEffects(restored).single.end, effect.end);

      final row = (payload['impacts'] as List).whereType<List>().singleWhere(
        (row) => row.first == LiteImpactTarget.fusionStrike.index,
      );
      expect(row.last, {'fusionWeapon': LiteWeapon.piccaVaitern.name});
      row.removeLast();
      final legacy = _fusionEffects(LiteRun.fromJson(payload)).single;
      expect(legacy.fusionWeapon, isNull);
      expect(legacy.end, effect.end);
    },
  );

  test('the close rifle strike emits no bullet', () {
    final open = _scene(LiteWeapon.fucileScostubandito);
    _attack(open);
    expect(open.projectiles.single.kind, LiteProjectileKind.rifleBullet);
    final nearby = _scene(LiteWeapon.fucileScostubandito);
    nearby.enemies.add(
      LiteEnemy(999, LiteEnemyKind.gablyn, const Point(11.5, 11), 200),
    );
    _attack(nearby);
    expect(nearby.projectiles, isEmpty);
    expect(nearby.enemies.single.hp, lessThan(200));
  });

  test('an empty secondary pistol produces no fusion cue', () {
    final run = _fusedScene(LiteWeapon.pistolaRicognitore);
    final target = run.position + const Point<double>(6, 0);
    for (var shot = 1; shot < run.pistolCapacity(); shot++) {
      while (run.attackCooldown > 0) {
        run.step(.037);
      }
      expect(run.attack(target), isTrue);
    }
    expect(run.pistolRounds(), 0);
    expect(
      _fusionEffects(run).last.fusionWeapon,
      LiteWeapon.pistolaRicognitore,
    );
    while (run.attackCooldown > 0) {
      run.step(.037);
    }
    expect(run.pistolReloading(), isTrue);
    expect(run.attack(target), isTrue);
    expect(
      _fusionEffects(run).any((effect) => effect.time == run.time),
      isFalse,
    );
  });

  testWidgets(
    'signature attacks and the exact secondary reach the arena painter',
    (tester) async {
      Future<Set<int>> combatColours(LiteRun run) async {
        await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
        final painter = tester
            .widget<CustomPaint>(
              find
                  .descendant(
                    of: find.byType(OculumLiteArena),
                    matching: find.byType(CustomPaint),
                  )
                  .first,
            )
            .painter!;
        final canvas = _ColourCanvas();
        painter.paint(canvas, const Size(800, 600));
        return canvas.colours;
      }

      const weapons = {
        LiteWeapon.stareyes: 0xd98fbc,
        LiteWeapon.spadoneHires: 0xf0c687,
        LiteWeapon.spadoneBrigante: 0xa4a8f3,
        LiteWeapon.cheleRasvyr: 0xcf9a70,
        LiteWeapon.vergaCorvina: 0xb199b7,
        LiteWeapon.piccaVaitern: 0xb3d3ee,
        LiteWeapon.canna3: 0x89cabe,
        LiteWeapon.orbita5: 0xe6c187,
        LiteWeapon.segugio2: 0x79ded2,
        LiteWeapon.terramaul4: 0xbca0a6,
        LiteWeapon.mazzaGuardiano5: 0xdfaa64,
        LiteWeapon.spadaLusier2: 0xebcc8c,
      };
      for (final MapEntry(key: item, value: colour) in weapons.entries) {
        final run = _scene(item);
        _attack(run);
        expect(await combatColours(run), contains(colour), reason: item.label);
      }
      final fused = _fusedScene(LiteWeapon.vergaCorvina);
      expect(await combatColours(fused), containsAll([0xe6d4b3, 0xb199b7]));
      await tester.pumpWidget(const SizedBox());
    },
  );
}

class _ColourCanvas implements Canvas {
  final colours = <int>{};
  void _watch(Paint paint) => colours.add(paint.color.toARGB32() & 0xFFFFFF);

  @override
  void drawPath(Path path, Paint paint) => _watch(paint);

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) => _watch(paint);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
