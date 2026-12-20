import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/demo.dart' hide main;
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/formation.dart';
import 'package:oculum/fight/probe.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Riflessi evita nomi, alleati e risultato sul telefono', () {
    const field = Rect.fromLTWH(0, 106, 390, 599);
    final formation = FightFormation(
      field: field,
      compact: true,
      groups: [
        ['Seahold', 'Polpo', 'Vitribryn'],
        ['Ossivelum', 'Squaletto'],
        ['Voragill', 'Perlatore'],
        ['Palloryn'],
      ],
    );
    final result = Rect.fromCenter(
      center: const Offset(195, 418),
      width: 140,
      height: 96,
    );
    final shift = formation.evade('Voragill', 'Polpo', result);
    expect(shift.distance, greaterThan(8));
    Rect token(String id) {
      final r = formation.radii[id]!;
      return Rect.fromCenter(
        center: formation.centers[id]! + Offset(0, r * .31),
        width: r * 2.52,
        height: r * 2.62,
      );
    }

    final moved = token('Polpo').shift(shift);
    expect(moved.overlaps(result), false);
    for (final id in formation.centers.keys.where((id) => id != 'Polpo')) {
      expect(moved.overlaps(token(id)), false, reason: id);
    }
    for (final header in formation.headers) {
      expect(moved.overlaps(header), isFalse);
    }
  });

  final request = <String, dynamic>{
    'id': 'first',
    'sourceTag': 'a',
    'targetTag': 'b',
    'status': 'resolved',
    'attack': 18,
    'natural': 12,
    'defense': 21,
    'defenseChoice': 'riflessi',
    'defenseNatural': 15,
    'outcome': 'avoided',
  };
  FightBeat? read(Map<String, dynamic> update) =>
      FightBeat.read({...request, ...update});
  test('Riflessi requires a confirmed roll and actual avoidance', () {
    expect(read({})!.contact, Contact.dodge);
    for (final update in [
      {'defenseChoice': 'cm'},
      {'defenseChoice': 'resistenza'},
      {'defenseChoice': 'other'},
      {'defenseNatural': null},
      {'defenseNatural': 21},
      {'defense': 17},
      {'immune': true},
      {'resisted': true},
      {'goblinGuardianIntercepted': 'guard'},
      {'difficulty': 'oculum', 'defense': 19},
    ]) {
      expect(read(update)!.contact, isNot(Contact.dodge), reason: '$update');
    }
    expect(read({'defenseChoice': 'cm'})!.contact, Contact.parry);
    expect(read({'defenseChoice': 'resistenza'})!.contact, Contact.resist);
    expect(
      read({
        'damageReceipt': {'hpLost': 2},
      })!.contact,
      Contact.hit,
    );
    expect(read({'status': 'cancelled'}), isNull);
    expect(read({'historicalFx': true}), isNull);
    expect(read({'outcome': 'full'}), isNull);
  });
  test('Confirmed display matches damage log, no guessed shatter', () {
    final x = read({
      'damageReceipt': {'hpLost': 19, 'shieldLost': 9},
      'damageDisplayImpact': {
        'hpLost': 0,
        'oculumShieldLost': 12,
        'oculumShieldBroken': true,
        'shieldLost': 7,
      },
    })!;
    expect(x.contact, Contact.absorbed);
    expect(x.hp, 0);
    expect(x.wards.first.broken, isTrue);
    expect(x.wards.last.broken, isFalse);
    expect(x.result, contains('PV intatti'));
    expect(soundCues(x).map((s) => s.file), [
      'blade',
      'ward',
      'break',
      'shield',
    ]);
    final restored = read({
      'damageReceipt': {},
      'damageDisplayImpact': {'hpGained': 6},
    })!;
    expect(restored.kind, Strike.heal);
    expect(restored.healed, 6);
  });
  test(
    'Simulated Master and two clients converge across dropped and reordered packets',
    () {
      final clients = List.generate(3, (_) => FightLedger()..diff([]));
      final pending = read({'status': 'pending'})!;
      final resolved = read({
        'damageReceipt': {'shieldLost': 14, 'hpLost': 1},
      })!;
      final old = FightLedger()..diff([resolved]);
      expect(old.diff([pending, resolved]), isEmpty);
      for (final (i, client) in clients.indexed) {
        final played = <FightBeat>[];
        for (final event in [
          [pending, pending, resolved, resolved],
          [resolved, pending, resolved],
          [pending, resolved, pending],
        ][i]) {
          played.addAll(client.diff([event]));
        }
        expect(played.where((b) => !b.pending).single.hp, 1);
        expect(played.last.contact, Contact.hit);
      }
      expect(pending.length, lessThan(pending.impact));
    },
  );
  test('Shield surface faces the origin, including rotated shots', () {
    for (final a in [
      const Offset(0, 200),
      const Offset(600, 150),
      const Offset(300, 600),
    ]) {
      const b = Offset(300, 200);
      final g = ImpactGeometry(a, b, 40);
      expect((g.surface - b).distance, closeTo(45.6, .01));
      expect((g.surface - a).distance, lessThan((b - a).distance));
    }
  });
  test('Rare long frame or unreliable data stays light', () {
    expect(suggestedProfile([]), Detail.light);
    expect(suggestedProfile(List.filled(90, 16666)), Detail.full);
    expect(suggestedProfile(List.filled(75, 22000)), Detail.balanced);
    expect(suggestedProfile([...List.filled(90, 16666), 97000]), Detail.light);
  });
  testWidgets('Probe remains interruptible and preserves a manual choice', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await fightSettings.load();
    final graphics = ValueNotifier(true);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(children: [LocalFightProbe(graphics: graphics)]),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('Salta'), findsOneWidget);
    await t.tap(find.text('Salta'));
    await t.pump();
    expect(fightSettings.detail, Detail.light);
    fightSettings.select(Detail.full);
    rerunFightProbe!();
    await t.pump();
    await t.pump(const Duration(milliseconds: 2700));
    await t.pump();
    expect(fightSettings.detail, Detail.full);
    await t.pumpWidget(const SizedBox.shrink());
    expect(rerunFightProbe, isNull);
    graphics.dispose();
  });
  for (final flame in [true, false]) {
    testWidgets(
      'Controller and receipt invariance at 320px with Flame $flame',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        await fightSettings.load();
        fightSettings.motion = true;
        fightSettings.flame = flame;
        t.view.physicalSize = const Size(320, 590);
        t.view.devicePixelRatio = 1;
        final cues = <String>[];
        final script = sequence;
        Widget home(int step) => MaterialApp(
          home: Rehearsal(
            script: script,
            step: step,
            landed: true,
            three: true,
            onCue: cues.add,
          ),
        );
        await t.pumpWidget(home(-1));
        for (int i = 0; i < script.length; i++) {
          await t.pumpWidget(home(i));
          for (final time in [90, 235, 300, 215, 295, 437, 1390, 320]) {
            await t.pump(Duration(milliseconds: time));
            expect(t.takeException(), isNull);
          }
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('eiva_result')),
              matching: find.text(script[i].result),
            ),
            findsOneWidget,
          );
          expect(find.byType(FlightLayer), findsNothing);
        }
        expect(cues.where((c) => c == 'dodge').length, 1);
        expect(cues.where((c) => c == 'shatter').length, 3);
        expect(cues.where((c) => c == 'break').length, 1);
        expect(cues.where((c) => c == 'open').length, 1);
        expect(cues.where((c) => c == 'eye').length, 1);
        await t.pumpWidget(const SizedBox.shrink());
        expect(t.binding.transientCallbackCount, 0);
      },
    );
  }
  for (final size in [
    const Size(320, 590),
    const Size(390, 844),
    const Size(1280, 720),
    const Size(844, 390),
  ]) {
    testWidgets('Triangolo per gruppi, esagoni per tutti a $size', (t) async {
      SharedPreferences.setMockInitialValues({});
      await fightSettings.load();
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final party = cast([], three: true);
      final taps = <String>[];
      Future<void> display(
        String? viewer,
        String active, {
        bool neutral = true,
      }) async {
        await t.pumpWidget(
          MaterialApp(
            home: EivaStage(
              actors: party.where((a) => neutral || !a.neutral).toList(),
              active: active,
              viewerTeam: viewer,
              round: 2,
              events: const [],
              onTap: (a) => taps.add(a.id),
              onCue: (_) {},
            ),
          ),
        );
        await t.pump();
        expect(t.takeException(), isNull);
      }

      Finder token(String id) => find.byWidgetPredicate(
        (w) => w is Positioned && w.key == ValueKey(id),
      );
      Offset center(String id) => t.getCenter(token(id));
      await display('A', '5');
      final first = {for (final f in party) f.id: center(f.id)};
      void checkFlanks(String viewer, {bool neutral = true}) {
        for (final f in party.where((a) => neutral || !a.neutral)) {
          final rect = t.getRect(token(f.id));
          expect(
            f.team == viewer
                ? rect.right < size.width * .5
                : rect.left > size.width * .5,
            isTrue,
            reason: '$size · $viewer · ${f.id} ${f.team} · $rect',
          );
        }
      }

      checkFlanks('A');
      expect(center('5').dy, lessThan(center('6').dy));
      expect(center('6').dy, lessThan(center('4').dy));
      for (final f in party) {
        final key = token(f.id);
        final bounds = t.getRect(key);
        for (final other in party.where((a) => a.id != f.id)) {
          expect(bounds.overlaps(t.getRect(token(other.id))), isFalse);
        }
        // Verify geometry, including the neutral character.
        final outer = t.widget<ClipPath>(
          find.descendant(of: key, matching: find.byType(ClipPath)).first,
        );
        const box = Size.square(100);
        expect(
          outer.clipper!.getClip(box).contains(const Offset(15, 35)),
          isTrue,
        );
        await t.tap(key);
        expect(taps.last, f.id);
      }
      await display('A', '1');
      expect({for (final f in party) f.id: center(f.id)}, first);
      await display('B', '1');
      checkFlanks('B');
      await display('N', '0');
      checkFlanks('N');
      await display('C', '0', neutral: false);
      checkFlanks('C', neutral: false);
      expect(token('6'), findsNothing);
      await display(null, '0');
      expect(find.textContaining('LA TUA SQUADRA'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
