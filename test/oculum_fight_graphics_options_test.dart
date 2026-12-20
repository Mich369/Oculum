import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/probe.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/main.dart'
    show
        OculumGraphicsOptions,
        loadOculumGraphicsPreference,
        setOculumGraphicsPreference,
        oculumGraphicsEnabled,
        oculumFightGraphicsEnabled;
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'oculum.graphicsEnabled';

Widget _host(FightSettings settings, {bool reduced = false}) {
  Widget read(String name) => Builder(
    builder: (context) => Text(
      '$name ${MediaQuery.disableAnimationsOf(context) ? "statico" : "animato"}',
    ),
  );
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: ValueListenableBuilder<bool>(
        valueListenable: oculumGraphicsEnabled,
        builder: (_, sheet, _) => FightMotionScope(
          sheetGraphics: sheet,
          fightGraphics: oculumFightGraphicsEnabled,
          child: child!,
        ),
      ),
    ),
    home: Scaffold(
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              children: [
                read('Foglio'),
                Builder(
                  builder: (context) => fightMotion(context, read('Fight')),
                ),
                const OculumGraphicsOptions(english: false),
              ],
            ),
          ),
          LocalFightProbe(
            graphics: oculumFightGraphicsEnabled,
            settings: settings,
          ),
        ],
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final sheet = oculumGraphicsEnabled.value;
    final fight = oculumFightGraphicsEnabled.value;
    addTearDown(() {
      oculumGraphicsEnabled.value = sheet;
      oculumFightGraphicsEnabled.value = fight;
    });
  });

  test(
    'Missing, saved, malformed and cleared choices stay device-local',
    () async {
      for (final (raw, sheet, fight) in [
        (null, false, true),
        (true, true, true),
        (false, false, false),
        ('invalid', false, false),
      ]) {
        SharedPreferences.setMockInitialValues({_key: ?raw});
        await loadOculumGraphicsPreference();
        expect(oculumGraphicsEnabled.value, sheet);
        expect(oculumFightGraphicsEnabled.value, fight);
        expect((await SharedPreferences.getInstance()).get(_key), raw);
      }
      await setOculumGraphicsPreference(null);
      expect(
        (await SharedPreferences.getInstance()).containsKey(_key),
        isFalse,
      );
      await loadOculumGraphicsPreference();
      expect(oculumGraphicsEnabled.value, isFalse);
      expect(oculumFightGraphicsEnabled.value, isTrue);
    },
  );

  test(
    'A delayed preference read cannot undo a new explicit opt-out',
    () async {
      SharedPreferences.setMockInitialValues({_key: true});
      final startup = loadOculumGraphicsPreference();
      final update = setOculumGraphicsPreference(false);
      await startup;
      expect(await update, isTrue);
      expect(oculumGraphicsEnabled.value, isFalse);
      expect(oculumFightGraphicsEnabled.value, isFalse);
      expect((await SharedPreferences.getInstance()).getBool(_key), isFalse);
    },
  );

  testWidgets(
    'Fresh install keeps sheet static and runs a skippable Fight probe',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 600);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await loadOculumGraphicsPreference();
      final s = FightSettings();
      await t.pumpWidget(_host(s));
      await t.pump();
      await t.pump();
      expect(find.text('Foglio statico'), findsOneWidget);
      expect(find.text('Fight animato'), findsOneWidget);
      expect(find.text('Salta'), findsOneWidget);
      expect(s.probing, isTrue);
      await t.tap(find.text('Salta'));
      await t.pumpAndSettle();
      expect(s.benchmark, 'Test saltato');
      for (final (label, saved, sheet, fight) in [
        ('Disattivati', false, 'statico', 'statico'),
        ('Scheda e Fight', true, 'animato', 'animato'),
        ('Solo Fight', null, 'statico', 'animato'),
      ]) {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
        expect(find.text('Foglio $sheet'), findsOneWidget);
        expect(find.text('Fight $fight'), findsOneWidget);
        expect((await SharedPreferences.getInstance()).get(_key), saved);
        expect(
          t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label)).selected,
          isTrue,
        );
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('OS reduced motion has priority at launch and during a retry', (
    t,
  ) async {
    await loadOculumGraphicsPreference();
    final s = FightSettings();
    await t.pumpWidget(_host(s, reduced: true));
    await t.pumpAndSettle();
    expect(find.text('Fight statico'), findsOneWidget);
    expect(find.text('Salta'), findsNothing);
    expect(s.detail, Detail.light);
    rerunFightProbe!();
    await t.pumpAndSettle();
    expect(
      find.textContaining('Test non avviato. È attiva la riduzione'),
      findsOneWidget,
    );
    await t.pumpWidget(_host(s));
    await t.pump();
    rerunFightProbe!();
    await t.pump();
    expect(s.probing, isTrue);
    await t.pumpWidget(_host(s, reduced: true));
    await t.pumpAndSettle();
    expect(s.benchmark, 'Test interrotto');
    expect(s.probing, isFalse);
  });

  testWidgets(
    'A blocked retry explains the cause and preserves the last result',
    (t) async {
      SharedPreferences.setMockInitialValues({_key: false});
      await loadOculumGraphicsPreference();
      final s = fightSettings;
      await s.load();
      s.select(Detail.balanced);
      s.probeResult(Detail.full, 'Ultima misura');
      await t.pumpWidget(_host(s));
      await t.pumpAndSettle();
      Future<void> retry() async {
        await t.tap(find.text('Grafica e suoni del Fight'));
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Rifai il test'));
        await t.tap(find.text('Rifai il test'));
        await t.pumpAndSettle();
        expect(s.probing, isFalse);
        expect(s.benchmark, 'Ultima misura');
        expect(s.detail, Detail.balanced);
        expect(s.manual, isTrue);
      }

      await retry();
      expect(
        find.textContaining('Test non avviato. In Impostazioni'),
        findsOneWidget,
      );
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      await setOculumGraphicsPreference(null);
      s.apply(() => s.motion = false);
      // The callback still belongs to the home route when a full-screen
      // battle opens its settings sheet. The explanation must be visible.
      t
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  const Scaffold(body: OculumGraphicsOptions(english: false)),
            ),
          );
      await t.pumpAndSettle();
      await retry();
      expect(
        find.textContaining('Test non avviato. Attiva «Animazioni»'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );
}
