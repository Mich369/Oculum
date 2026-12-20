import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/probe.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedPreferences extends FightSettings {
  final ready = Completer<void>();
  @override
  Future<void> load() async {
    await ready.future;
    await super.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final smooth = List.filled(60, 16667);
  final lowRate = List.filled(30, 33333);
  test('Compares both light layers and measures each promoted profile', () {
    final plan = FightProbePlan(allowFlame: true);
    expect((plan.detail, plan.flame), (Detail.light, false));
    expect(plan.record(smooth), isFalse);
    expect((plan.detail, plan.flame), (Detail.light, true));
    expect(plan.record(smooth), isFalse);
    expect(plan.detail, Detail.balanced);
    expect(plan.record(smooth), isFalse);
    expect(plan.detail, Detail.full);
    // The full profile misses its budget despite a smooth median.
    expect(plan.record([...smooth.take(56), 33000]), isTrue);
    expect(plan.detail, Detail.balanced);
    expect(plan.preferredFlame, isTrue);
    expect(plan.report, contains('p95 16.7 ms · p99 33.0 ms'));
  });

  test('Only a measured penalty on light selects Flutter automatically', () {
    final slow = FightProbePlan(allowFlame: true);
    expect(slow.record(smooth), isFalse);
    expect(slow.record(lowRate), isTrue);
    expect(slow.preferredFlame, isFalse);
    expect(slow.detail, Detail.light);
    final both = FightProbePlan(allowFlame: true);
    expect(both.record(lowRate), isFalse);
    expect(both.record(lowRate), isTrue);
    expect(both.preferredFlame, isTrue);
    expect(both.detail, Detail.light);
    final flutterOnly = FightProbePlan(allowFlame: false);
    for (final done in [false, false, true]) {
      expect(flutterOnly.record(smooth), done);
      expect(flutterOnly.flame, isFalse);
    }
    expect(flutterOnly.detail, Detail.full);
  });

  test('Rejects partial, stalled and invalid paints even on the last pass', () {
    for (final bad in [
      <int>[],
      List.filled(8, 120000),
      List.filled(52, 2000),
      [...smooth, 0],
      [...smooth, 250001],
    ]) {
      final plan = FightProbePlan(allowFlame: true);
      for (var i = 0; i < 3; i++) {
        expect(plan.record(smooth), isFalse);
      }
      expect(plan.record(bad), isTrue);
      expect(plan.detail, Detail.light);
      expect(plan.preferredFlame, isNull);
    }
  });

  test('An incomplete baseline still shows Flame but cannot promote it', () {
    final plan = FightProbePlan(allowFlame: true);
    expect(plan.record([120000, 160000]), isFalse);
    expect((plan.flame, plan.detail), (true, Detail.light));
    expect(plan.record(smooth), isTrue);
    expect(plan.preferredFlame, isNull);
    expect(plan.detail, Detail.light);
    expect(plan.report, contains('misura non affidabile'));
    expect(plan.report, contains('Flame · Leggero'));
  });

  test('An interrupted retry persists light before the first frame', () async {
    final s = FightSettings();
    await s.load();
    s.probeResult(Detail.full, 'precedente');
    s.beginProbe();
    await Future<void>.delayed(Duration.zero);
    final restored = FightSettings();
    await restored.load();
    expect(restored.needsProbe, isFalse);
    expect(restored.benchmark, 'Test interrotto');
    expect(restored.detail, Detail.light);
    expect((await SharedPreferences.getInstance()).getKeys(), {
      FightSettings.key,
    });
  });

  test(
    'An explicit Flame switch survives a new run and an app restart',
    () async {
      final s = FightSettings();
      await s.load();
      s.probeResult(Detail.light, 'Flutter', useFlame: false);
      expect(s.flame, isFalse);
      expect(s.mayProbeFlame, isTrue);
      s.probeResult(Detail.full, 'Flame', useFlame: true);
      expect(s.flame, isTrue);
      s.apply(() => s.flame = false);
      s.probeResult(Detail.full, 'Flame', useFlame: true);
      await Future<void>.delayed(Duration.zero);
      final restored = FightSettings();
      await restored.load();
      expect(restored.flame, isFalse);
      expect(restored.mayProbeFlame, isFalse);
      restored.select(Detail.balanced);
      restored.beginProbe();
      restored.probeResult(Detail.light, 'Test saltato');
      expect(restored.detail, Detail.balanced);
    },
  );

  test(
    'Old default-off flag retries once, explicit skips stay skipped',
    () async {
      for (final (label, retry) in [
        ('Test saltato · effetti disattivati', true),
        ('Test saltato', false),
        ('Test interrotto', false),
      ]) {
        SharedPreferences.setMockInitialValues({
          FightSettings.key: jsonEncode({'test': label, 'profile': 'full'}),
        });
        final s = FightSettings();
        await s.load();
        expect(s.needsProbe, retry);
        expect(s.detail, Detail.light);
        if (retry) {
          s.probeResult(Detail.light, label);
          await Future<void>.delayed(Duration.zero);
          final next = FightSettings();
          await next.load();
          expect(next.needsProbe, isFalse);
        }
      }
    },
  );

  test(
    'Unavailable local preferences are never replaced with defaults',
    () async {
      SharedPreferences.setMockInitialValues({FightSettings.key: '{invalid'});
      final s = FightSettings();
      await s.load();
      expect(s.detail, Detail.light);
      expect(s.temporary, isTrue);
      expect(s.needsProbe, isFalse);
      s.select(Detail.balanced);
      await Future<void>.delayed(Duration.zero);
      expect(
        (await SharedPreferences.getInstance()).getString(FightSettings.key),
        '{invalid',
      );
    },
  );

  Future<void> start(
    WidgetTester t,
    FightSettings s, {
    ValueNotifier<bool>? graphics,
    ValueNotifier<bool>? reducedMotion,
    VoidCallback? underneath,
  }) async {
    final enabled = graphics ?? ValueNotifier(true);
    final reduced = reducedMotion ?? ValueNotifier(false);
    addTearDown(enabled.dispose);
    addTearDown(reduced.dispose);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => ValueListenableBuilder<bool>(
          valueListenable: reduced,
          builder: (_, off, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: off),
            child: child!,
          ),
        ),
        home: Scaffold(
          body: Stack(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: underneath,
                child: const SizedBox.expand(),
              ),
              LocalFightProbe(graphics: enabled, settings: s),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
  }

  testWidgets('Skip leaves campaign controls responsive and does not repeat', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 570));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final s = FightSettings();
    var taps = 0;
    await start(t, s, underneath: () => taps++);
    expect(s.detail, Detail.light);
    expect(find.text('Salta'), findsOneWidget);
    expect(find.byType(CircleAvatar), findsNWidgets(3));
    expect(find.byIcon(Icons.casino_outlined), findsNWidgets(2));
    await t.tapAt(const Offset(120, 515));
    expect(taps, 1);
    await t.tap(find.text('Salta'));
    await t.pumpAndSettle();
    expect(taps, 1);
    expect(s.benchmark, 'Test saltato');
    await t.pumpWidget(const SizedBox.shrink());
    final reopened = FightSettings();
    await start(t, reopened);
    expect(find.text('Salta'), findsNothing);
    expect(reopened.benchmark, 'Test saltato');
    expect(reopened.detail, Detail.light);
  });

  testWidgets(
    'Synthetic 60 Hz paints reach full; a manual choice survives rerun',
    (t) async {
      final s = FightSettings();
      await start(t, s);
      for (var i = 0; i < 310 && s.probing; i++) {
        await t.pump(const Duration(microseconds: 16667));
      }
      expect(s.probing, isFalse);
      expect(s.benchmark, contains('Flame · Completo'));
      expect(s.detail, Detail.full, reason: s.benchmark);
      s.select(Detail.balanced);
      rerunFightProbe!();
      await t.pump();
      await t.tap(find.text('Salta'));
      await t.pumpAndSettle();
      expect(s.detail, Detail.balanced);
      expect(s.manual, isTrue);
      expect(find.byType(FlightLayer), findsNothing);
    },
  );

  testWidgets('A late final paint is not clipped to the clock duration', (
    t,
  ) async {
    final s = FightSettings();
    await s.load();
    s.apply(() => s.flame = false);
    await start(t, s);
    for (var i = 0; i < 69; i++) {
      await t.pump(const Duration(microseconds: 16667));
    }
    await t.pump(const Duration(milliseconds: 365));
    await t.pumpAndSettle();
    expect(s.probing, isFalse);
    expect(s.benchmark, contains('misura non affidabile'));
    expect(s.benchmark, isNot(contains('Flame')));
    expect(s.detail, Detail.light);
  });

  testWidgets('Choosing a manual setting during an automatic run stops it', (
    t,
  ) async {
    final s = FightSettings();
    await start(t, s);
    expect(s.probing, isTrue);
    s.select(Detail.full);
    await t.pumpAndSettle();
    expect(s.probing, isFalse);
    expect(s.benchmark, 'Test interrotto');
    final reopened = FightSettings();
    await reopened.load();
    expect(reopened.manual, isTrue);
    expect(reopened.detail, Detail.full);
  });

  testWidgets('Suspension stops the trial and resuming does not replay it', (
    t,
  ) async {
    final s = FightSettings();
    await start(t, s);
    expect(s.probing, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(s.probing, isFalse);
    expect(s.detail, Detail.light);
    expect(s.benchmark, 'Test interrotto');
    expect(find.text('Salta'), findsNothing);
  });

  testWidgets(
    'Disabling graphics, reduced motion and disposing cancel reruns',
    (t) async {
      final graphics = ValueNotifier(false);
      final reduced = ValueNotifier(false);
      final s = FightSettings();
      await start(t, s, graphics: graphics, reducedMotion: reduced);
      expect(find.text('Salta'), findsNothing);
      expect(s.benchmark, 'Test saltato · effetti disattivati');
      graphics.value = true;
      rerunFightProbe!();
      await t.pump();
      graphics.value = false;
      await t.pumpAndSettle();
      expect(s.probing, isFalse);
      graphics.value = true;
      rerunFightProbe!();
      await t.pump();
      reduced.value = true;
      await t.pumpAndSettle();
      expect(s.probing, isFalse);
      expect(s.benchmark, 'Test interrotto');
      reduced.value = false;
      await t.pump();
      rerunFightProbe!();
      await t.pump();
      expect(s.probing, isTrue);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
      expect(s.probing, isFalse);
      expect(s.detail, Detail.light);
      expect(rerunFightProbe, isNull);
    },
  );

  for (final lateStart in [false, true]) {
    testWidgets(
      'Automatic probe never blocks the guest palette, late load $lateStart',
      (t) async {
        await t.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final s = _DelayedPreferences();
        if (!lateStart) s.ready.complete();
        await start(t, s);
        expect(s.probing, !lateStart);
        final nav = t.state<NavigatorState>(find.byType(Navigator));
        final route = MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: EivaStage(
              actors: const [
                Fighter(
                  id: 'hero',
                  name: 'A',
                  team: 'one',
                  teamName: 'Alba',
                  color: mint,
                ),
                Fighter(
                  id: 'rival',
                  name: 'B',
                  team: 'two',
                  teamName: 'Notte',
                  color: coral,
                ),
              ],
              active: 'hero',
              round: 1,
              events: const [],
              actions: const SizedBox(height: 48),
              onTap: (_) {},
              onCue: (_) {},
            ),
          ),
        );
        nav.push(route);
        await t.pump();
        await t.pump(route.transitionDuration);
        await t.pump();
        if (lateStart) s.ready.complete();
        await t.pump();
        await t.pump();
        final palette = find.byTooltip('Colori del Fight');
        expect(palette.hitTestable(), findsOneWidget);
        expect(find.text('Salta'), findsNothing);
        expect(s.probing, isFalse);
        await t.tap(palette);
        await t.pump();
        expect(find.byKey(const ValueKey('ink_scene_Eclissi')), findsOneWidget);
        nav.removeRoute(route);
        await t.pump();
        await t.pump();
        if (lateStart) {
          expect(s.probing, isTrue);
          await t.tap(find.text('Salta'));
          await t.pumpAndSettle();
          expect(s.benchmark, 'Test saltato');
        } else {
          expect(s.benchmark, 'Test interrotto');
        }
      },
    );
  }

  testWidgets('A rerun requested above an opaque route remains skippable', (
    t,
  ) async {
    final s = FightSettings();
    await start(t, s);
    final navigator = t.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Fight')),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Fight'), findsOneWidget);
    expect(s.probing, isFalse);
    rerunFightProbe!();
    await t.pump();
    expect(find.text('Salta'), findsOneWidget);
    await t.tap(find.text('Salta'));
    await t.pumpAndSettle();
    expect(find.text('Fight'), findsOneWidget);
    expect(s.benchmark, 'Test saltato');
    expect(find.byType(FlightLayer), findsNothing);
  });
}
