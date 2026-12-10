import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _start = Point<double>(14, 11);
const _aim = Point<double>(20, 11);

LiteRun _scene(LiteWeapon item, {int players = 1}) =>
    LiteRun(
        seed: 251,
        hero: LiteHero.evasore,
        weapon: item,
        playerCount: players,
      )
      ..obstacles.clear()
      ..enemies.clear()
      ..fauna.clear()
      ..position = _start
      ..obser = 500;

List<LiteWeapon?> _inFlight(LiteRun run) =>
    run.projectiles.map((shot) => shot.relicWeapon).toList();

LiteRun _roundTrip(LiteRun run, {bool compact = true}) => LiteRun.fromJson(
  jsonDecode(
    jsonEncode(
      run.toJson(includeEffects: compact, shortProjectileOrigins: compact),
    ),
  ) as Map<String, dynamic>,
);

void main() {
  test(
    'Lama Orbita keeps its form in flight after switching quick weapons',
    () {
      final run = _scene(LiteWeapon.orbita5);
      run.ownedWeapons.add(LiteWeapon.spadaScudo);

      expect(run.attack(_aim), isTrue);
      expect(run.switchCombatWeapon(1), isTrue);
      expect(run.weapon, LiteWeapon.spadaScudo);

      for (final copy in [
        run,
        _roundTrip(run),
        _roundTrip(run, compact: false),
      ]) {
        expect(_inFlight(copy), [LiteWeapon.orbita5]);
        expect(copy.projectiles.single.boomerang, isTrue);
      }

      final oldFrame = run.toJson(includeEffects: true);
      final oldShot = (oldFrame['projectiles'] as List).single as Map;
      oldShot.remove('relicWeapon');
      final restored = LiteRun.fromJson(oldFrame);
      expect(restored.projectiles.single.boomerang, isTrue);
      expect(_inFlight(restored), [null]);

      oldShot['relicWeapon'] = LiteWeapon.spadaScudo.name;
      expect(_inFlight(LiteRun.fromJson(oldFrame)), [null]);

      final wooden = _scene(LiteWeapon.boomerang);
      expect(wooden.attack(_aim), isTrue);
      final current = wooden.toJson(includeEffects: true);
      expect(
        (current['projectiles'] as List).single,
        isNot(contains('relicWeapon')),
      );
    },
  );

  test(
    'four fused Segugio rings retain both forms on an actual guest turn',
    () {
      const guestId = 'guest';
      final run = _scene(LiteWeapon.spadaScudo, players: 2)..restHub = true;
      expect(
        run.addCoopFighter(
          guestId,
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.segugio2,
        ),
        isTrue,
      );
      final guest = run.coopFighter(guestId)!
        ..obser = 500
        ..position = _start
        ..cooldown = 0;
      guest.ownedWeapons.addAll([LiteWeapon.segugio5, LiteWeapon.spadaScudo]);
      expect(
        run.fuseWeapons(LiteWeapon.segugio2, LiteWeapon.segugio5, guest),
        isTrue,
      );
      run.restHub = false;
      expect(
        run.setCoopControls(guestId, const Point(0, 0), _aim, attack: true),
        isTrue,
      );
      run.step(.016);
      expect(
        run.setCoopControls(guestId, const Point(0, 0), _aim, attack: false),
        isTrue,
      );
      expect(run.switchCombatWeapon(-1, guest), isTrue);
      expect(guest.weapon, LiteWeapon.spadaScudo);

      final copy = _roundTrip(run);
      final shots = copy.projectiles;
      expect(_inFlight(copy), [
        LiteWeapon.segugio2,
        LiteWeapon.segugio2,
        LiteWeapon.segugio5,
        LiteWeapon.segugio5,
      ]);
      expect(shots.map((shot) => shot.sourceCloneId), everyElement(guest.id));
      expect(shots.map((shot) => shot.chakramSide), [1, -1, 1, -1]);
      expect(shots.map((shot) => shot.chakramOrbit), everyElement(true));
      for (var i = 0; i < 13; i++) {
        copy.step(.032);
      }
      expect(shots[0].position.distanceTo(shots[2].position), greaterThan(.35));
      expect(shots[1].position.distanceTo(shots[3].position), greaterThan(.35));
    },
  );

  test('only the equipped chakram already in flight leaves the hand empty', () {
    final run = _scene(LiteWeapon.segugio2);
    run.ownedWeapons.add(LiteWeapon.segugio5);
    expect(run.attack(_aim), isTrue);
    expect(run.chakramInFlight(), isTrue);
    expect(run.switchCombatWeapon(1), isTrue);
    expect(run.weapon, LiteWeapon.segugio5);
    final copy = _roundTrip(run);
    expect(copy.chakramInFlight(), isFalse);
    expect(copy.attack(_aim), isFalse);
    expect(copy.switchCombatWeapon(-1), isTrue);
    expect(copy.weapon, LiteWeapon.segugio2);
    expect(copy.chakramInFlight(), isTrue);
  });

  test('techniques keep a thrown form or their original elemental wave', () {
    for (final (item, kind, count, relic) in const [
      (LiteWeapon.orbita2, LiteProjectileKind.chakram, 2, LiteWeapon.orbita2),
      (LiteWeapon.orbita4, LiteProjectileKind.chakram, 3, LiteWeapon.orbita4),
      (LiteWeapon.orbita5, LiteProjectileKind.frostBolt, 3, null),
      (LiteWeapon.segugio5, LiteProjectileKind.plasma, 2, null),
    ]) {
      final run = _scene(item);
      expect(run.useWeaponArt(_aim), isTrue);
      final copy = _roundTrip(run);
      expect(copy.projectiles, hasLength(count));
      expect(copy.projectiles.map((shot) => shot.kind), everyElement(kind));
      expect(_inFlight(copy), everyElement(relic));
    }
  });

  testWidgets('the arena draws each loaded Segugio ring and Orbita blade', (
    tester,
  ) async {
    final run = _scene(LiteWeapon.segugio2)..restHub = true;
    run.ownedWeapons.add(LiteWeapon.segugio5);
    expect(run.fuseWeapons(LiteWeapon.segugio2, LiteWeapon.segugio5), isTrue);
    run.restHub = false;
    expect(run.attack(_aim), isTrue);
    final orbita = _scene(LiteWeapon.orbita4);
    expect(orbita.attack(_aim), isTrue);
    run.projectiles.add(orbita.projectiles.single);
    // Look only at the weapons in flight after changing the held weapon.
    run.weapon = LiteWeapon.spadaScudo;
    final copy = _roundTrip(run);
    for (var i = 0; i < 13; i++) {
      copy.step(.032);
    }
    await tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: copy)));
    final context = tester.element(find.byType(OculumLiteArena));
    const visibleWeapons = [
      LiteWeapon.orbita4,
      LiteWeapon.segugio2,
      LiteWeapon.segugio5,
    ];
    final textures = <LiteWeapon, ImageInfo>{};
    final loads = <(ImageStream, ImageStreamListener)>[];
    addTearDown(() {
      for (final (stream, listener) in loads) {
        stream.removeListener(listener);
      }
      for (final info in textures.values) {
        info.dispose();
      }
    });
    await tester.runAsync(() async {
      for (final item in visibleWeapons) {
        final asset = OculumLiteArena.weaponArt(item)!;
        await precacheImage(asset, context);
        final stream = asset.resolve(createLocalImageConfiguration(context));
        final listener = ImageStreamListener((info, _) {
          textures[item]?.dispose();
          textures[item] = info;
        });
        stream.addListener(listener);
        loads.add((stream, listener));
      }
    });
    await tester.pump();
    expect(textures.length, visibleWeapons.length);
    final canvas = _FlightCanvas();
    tester
        .widget<CustomPaint>(
          find
              .descendant(
                of: find.byType(OculumLiteArena),
                matching: find.byType(CustomPaint),
              )
              .first,
        )
        .painter!
        .paint(canvas, const Size(800, 600));
    final draws = canvas.invocations
        .where((call) => call.invocation.memberName == #drawImageRect)
        .map((call) => call.invocation.positionalArguments)
        .toList();
    for (final (item, count) in const [
      (LiteWeapon.orbita4, 1),
      (LiteWeapon.segugio2, 2),
      (LiteWeapon.segugio5, 2),
    ]) {
      final art = textures[item]!.image;
      final matching = draws.where(
        (args) => art.isCloneOf(args[0] as ui.Image),
      );
      expect(matching, hasLength(count), reason: item.label);
      for (final args in matching) {
        expect(
          args[1],
          Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
        );
      }
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

class _FlightCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}
