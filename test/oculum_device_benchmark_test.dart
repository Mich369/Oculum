import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/device_benchmark.dart';
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _LocalStore extends InMemorySharedPreferencesStore {
  _LocalStore() : super.empty();
  int reads = 0, writes = 0;
  @override
  Future<Map<String, Object>> getAll() {
    reads++;
    return super.getAll();
  }

  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    writes++;
    return super.setValue(valueType, key, value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _LocalStore store;
  setUp(() {
    final old = SharedPreferencesStorePlatform.instance;
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = store = _LocalStore();
    addTearDown(() {
      SharedPreferences.resetStatic();
      SharedPreferencesStorePlatform.instance = old;
      expect((store.reads, store.writes), (0, 0));
    });
  });
  const button = ValueKey('device_run');
  EivaStage stage(WidgetTester t) =>
      t.widget<EivaStage>(find.byType(EivaStage));
  Future<void> start(WidgetTester t) async {
    await t.tap(find.byKey(button));
    await t.pump();
    await t.pump();
  }

  test(
    'Frame percentiles retain slow intervals and actual elapsed duration',
    () {
      final input = [
        ...List.filled(570, 20000),
        ...List.filled(29, 40000),
        120000,
      ];
      final report = DeviceFrameReport(input);
      expect((report.p50, report.p95, report.p99), (20000, 20000, 40000));
      expect((report.peak, report.stalls), (120000, 1));
      expect(report.count, 600);
      expect(report.durationUs, 12680000);
      expect(report.fps, closeTo(600 / 12.68, 0.001));
      expect(report.comparable, isTrue);
      expect(DeviceFrameReport([12000000]).comparable, isFalse);
      expect(() => DeviceFrameReport([]), throwsArgumentError);
      expect(() => DeviceFrameReport([16667, -12]), throwsArgumentError);
    },
  );

  testWidgets(
    'Real stage, offline free ray and stop on narrow touch displays',
    (t) async {
      addTearDown(() => t.binding.setSurfaceSize(null));
      for (final size in [
        const Size(320, 568),
        const Size(568, 320),
        const Size(390, 844),
      ]) {
        await t.binding.setSurfaceSize(size);
        await t.pumpWidget(const EivaDeviceBenchmark());
        await t.pumpAndSettle();
        final field = stage(t);
        expect(field.actors.length, 8);
        expect(field.actors.map((a) => a.team).toSet().length, 3);
        expect(field.previewSettings!.flame, isFalse);
        expect(field.previewSettings!.detail, Detail.light);
        expect(find.byTooltip('Grafica e suoni'), findsNothing);
        await t.tap(find.byKey(const ValueKey('0')));
        await t.pump();
        expect(stage(t).events.single.id, startsWith('libero-'));
        await start(t);
        expect(find.text('Interrompi'), findsOneWidget);
        expect(stage(t).events.single.id, 'marea');
        await t.tapAt(t.getCenter(find.byKey(const ValueKey('4'))));
        await t.pump();
        expect(stage(t).events.single.id, 'marea');
        expect(find.text('Interrompi'), findsOneWidget);
        await t.pump(const Duration(milliseconds: 2800));
        expect(stage(t).events.last.id, 'luce');
        await t.pump(const Duration(milliseconds: 4800));
        final hits = stage(t).events.where((b) => b.groupId == 'sale').toList();
        expect(hits.length, 3);
        expect(hits.every((b) => b.sharesCast(hits.first)), isTrue);
        expect(hits.map((b) => b.to).toSet().length, 3);
        expect(hits.first.wards.single.broken, isTrue);
        expect(hits.first.hp, 0);
        expect(stage(t).events.any((b) => b.contact == Contact.dodge), isTrue);
        await t.tap(find.byKey(button));
        await t.pumpAndSettle();
        expect(find.text('Avvia'), findsOneWidget);
        expect(find.text('p95'), findsNothing);
        expect(find.byType(FlightLayer), findsNothing);
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets('A completed run excludes warmup and a partial retry', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 860);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const EivaDeviceBenchmark());
    await start(t);
    await t.pump(const Duration(milliseconds: 2800));
    for (var frame = 0; frame < 60; frame++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.pumpAndSettle();
    expect(find.text('Prova conclusa'), findsOneWidget);
    expect(find.text('5,0 FPS'), findsOneWidget);
    expect(find.textContaining('60 intervalli in 12,0 s'), findsOneWidget);
    expect(find.text('200,0 ms'), findsNWidgets(4));
    await start(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('5,0 FPS'), findsOneWidget);
    expect(find.textContaining('interrotta in pausa'), findsOneWidget);
    await start(t);
    t.view.physicalSize = const Size(390, 844);
    await t.pumpAndSettle();
    expect(find.text('Avvia'), findsOneWidget);
    expect(find.text('p95'), findsNothing);
  });

  testWidgets('Comparison warms up and restarts the script for every profile', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(1180, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const EivaDeviceBenchmark());
    await t.tap(find.byKey(const ValueKey('device_mode')));
    await t.pumpAndSettle();
    await t.tap(find.text('Confronta tutti').last);
    await t.pumpAndSettle();
    await start(t);
    for (final (flame, detail) in [
      (false, Detail.light),
      (true, Detail.light),
      (true, Detail.balanced),
      (true, Detail.full),
    ]) {
      final field = stage(t);
      expect(
        (field.previewSettings!.flame, field.previewSettings!.detail),
        (flame, detail),
      );
      expect(field.events.single.id, 'marea');
      await t.pump(const Duration(milliseconds: 2800));
      expect(stage(t).events.last.id, 'luce');
      for (var second = 0; second < 12; second++) {
        await t.pump(const Duration(seconds: 1));
      }
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('Prova conclusa'), findsOneWidget);
    expect(find.text('Avvia'), findsOneWidget);
    expect(find.textContaining('Troppo pochi frame'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
