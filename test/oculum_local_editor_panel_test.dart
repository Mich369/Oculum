import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/review/local_editor_memory.dart';
import 'package:oculum/review/local_editor_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

Future<(dynamic, OculumPerformanceProbe)> _page(
  WidgetTester tester, {
  List<CharacterSkill> skills = const [],
  List<CharacterArt>? arts,
}) async {
  final state = await mountSheet(tester, const Size(320, 680));
  final probe = OculumPerformanceProbe(state);
  // The shared fixture edited Volontà on the initial sheet. Its pending
  // autosave must not replace the synthetic sheet bound to this review.
  probe.cancelPendingSave();
  final sheet = probe.snapshot()
    ..['sheetTag'] = 'LOCAL'
    ..['id'] = 'LOCAL';
  state.updateOculumHomeUi(() {
    state.schedePersonaggio
      ..clear()
      ..add(sheet);
    state.schedaCorrente = 0;
    state.modalitaMaster = false;
    state.modalitaDesktop = false;
    state.temiOldSchool = false;
    state.nuovoDesignOculum = 'cattedrale';
    state.arti
      ..clear()
      ..addAll(arts ?? <CharacterArt>[]);
    state.skills
      ..clear()
      ..addAll(skills);
    state.paginaCorrente = arts == null ? 4 : 3;
  });
  await tester.pumpAndSettle();
  expect(state.schedePersonaggio.single, same(sheet));
  return (state, probe);
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

List<String> _clipboard(WidgetTester tester) {
  final writes = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        writes.add(call.arguments['text'] as String);
      }
      return null;
    },
  );
  return writes;
}

Finder _button(String key) => find.byKey(ValueKey('review.$key'));
Future<void> _press(WidgetTester tester, String key) async {
  final target = _button(key);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

const _text =
    'infligi 2d6 + 4 danni al bersalio per una durata di 2 turni. costo 3 oculum.';
LocalReviewSource _source(Object owner, {String text = _text}) => (
  owner: owner,
  group: 'skill',
  label: 'Skill 1',
  name: 'Lama privata',
  kind: 'skill',
  description: text,
  minimum: 3,
  maximum: 3,
  cooldown: 2,
);

void main() {
  testWidgets(
    '320 px · revisione del proprietario, forme negate, copia e revoca',
    (tester) async {
      final writes = _clipboard(tester);
      final public = CharacterSkillForm(nome: 'Affondo', descrizione: _text);
      final hidden = CharacterSkillForm(
        nome: 'Sigillo nascosto',
        descrizione: 'Descrizione nascosta',
        unlockRequirements: {'value': 1},
      );
      final skill = CharacterSkill(
        nome: 'Lama',
        tipo: 'Attacco',
        costo: '',
        cooldown: '',
        descrizione: '',
        forme: [public, hidden],
      );
      final (state, p) = await _page(tester, skills: [skill]);
      try {
        final revision = state.salvataggioMutazioneRevisione;
        await _tap(tester, 'Revisione');
        await _press(tester, 'toggle');
        expect(
          find.descendant(
            of: find.byType(LocalEditorPanel),
            matching: find.textContaining('nascost'),
          ),
          findsNothing,
        );
        expect(_button('pick.2'), findsNothing);
        await _press(tester, 'pick.1');
        await _press(tester, 'run');
        expect(writes, isEmpty);
        expect(_button('preferred'), findsOneWidget);
        await _press(tester, 'preferred.copy');
        expect(writes, [
          'Infliggi 2d6 + 4 danni al bersaglio per 2 turni. Costo 3 Oculum.',
        ]);
        final stale = tester
            .widget<OutlinedButton>(_button('preferred.copy'))
            .onPressed!;
        public.descrizione = 'Nuova descrizione';
        stale();
        await tester.pumpAndSettle();
        expect(writes.length, 1);
        expect(_button('preferred'), findsNothing);
        expect(state.salvataggioMutazioneRevisione, revision);
        state.schedePersonaggio.first['realtimeRestrictedByMaster'] = true;
        state.onlinePermissionRevision.value++;
        await tester.pumpAndSettle();
        expect(find.byType(LocalEditorPanel), findsNothing);
        stale();
        await tester.pump();
        expect(writes.length, 1);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'Art · nessuna lettura di livelli futuri, bloccati, incorporati o della campagna precedente',
    (tester) async {
      final unlocked = ArtSkill(
        nome: 'Luce',
        livello: 1,
        evo1: _text,
        evo2: 'Futuro nascosto',
      );
      final locked = ArtSkill(
        nome: 'Ramo nascosto',
        livello: 1,
        evo1: 'Valore nascosto',
        unlockRequirementsPerLevel: [
          {'gate': true},
        ],
      );
      CharacterArt art(String name, {bool stored = false}) => CharacterArt(
        nome: name,
        tipo: 'Oculum Art',
        descrizione: 'cura 3 Vita',
        skills: [unlocked, locked],
        incorporata: stored,
        sbloccata: true,
      );
      final (state, p) = await _page(
        tester,
        arts: [art('Scintilla'), art('Archivio nascosto', stored: true)],
      );
      try {
        await _tap(tester, 'Revisione');
        await _press(tester, 'toggle');
        final panel = tester.widget<LocalEditorPanel>(
          find.byType(LocalEditorPanel),
        );
        expect(panel.sources().map((s) => s.name), ['Scintilla', 'Luce']);
        expect(panel.sources().last.description, _text);
        await _press(tester, 'pick.0');
        await _press(tester, 'name');
        expect(tester.widget<Text>(_button('before')).data, 'Scintilla');
        state.activeCampaignId = 'nuova';
        state.activeSheetSummaryRevision.value++;
        await tester.pumpAndSettle();
        expect(panel.authorized(), isFalse);
        expect(_button('before'), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets('Explicit memory, role isolation, reset and no raw text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final owner = Object();
    final key = localReviewStorageKey([
      'private-account',
      'camp-A',
      'master',
      'sheet-a',
    ]);
    final other = localReviewStorageKey([
      'private-account',
      'camp-A',
      'player',
      'sheet-a',
    ]);
    Future<void> open(String storage) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: Scaffold(
            body: SingleChildScrollView(
              child: LocalEditorPanel(
                english: true,
                storageKey: storage,
                authorized: () => true,
                sources: () => [_source(owner)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _press(tester, 'toggle');
      await _press(tester, 'memory');
    }

    await open(key);
    expect(prefs.getKeys(), isEmpty);
    await _press(tester, 'consent');
    await _press(tester, 'full');
    await _press(tester, 'priority.cost');
    await _press(tester, 'pick.0');
    await _press(tester, 'it');
    await _press(tester, 'run');
    await _press(tester, 'preferred.true');
    expect(prefs.getKeys(), {key});
    expect(key, isNot(contains('private-account')));
    final raw = prefs.getString(key)!;
    final saved = jsonDecode(raw) as Map;
    expect(saved['priorities'], ['cost']);
    // Giving priority to a cost selects the line-by-line view.
    expect(saved['acceptedStyle'], 'structured');
    expect(saved['detail'], 'full');
    expect(raw, isNot(contains('Lama')));
    expect(raw, isNot(contains('2d6')));
    await open(other);
    expect(_button('consent'), findsOneWidget);
    expect(_button('erase'), findsNothing);
    expect(_button('before'), findsNothing);
    await open(key);
    expect(_button('erase'), findsOneWidget);
    final stale = tester.widget<OutlinedButton>(_button('short')).onPressed!;
    await _press(tester, 'erase');
    stale();
    await tester.pumpAndSettle();
    expect(prefs.getKeys(), isEmpty);
    expect(_button('consent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test(
    'Memory handles delayed revocation and rejects invalid settings',
    () async {
      SharedPreferences.setMockInitialValues({});
      final key = localReviewStorageKey(['local', 'A', 'master', 'pg']);
      final other = localReviewStorageKey(['local', 'B', 'master', 'pg']);
      expect(other, isNot(key));
      final memory = LocalEditorMemory()
        ..accepted = 'secret'
        ..priorities.add('raw');
      await LocalEditorMemory.save(key, memory, () => false);
      expect(await LocalEditorMemory.load(key), isNull);
      await LocalEditorMemory.save(key, memory, () => true);
      expect((await LocalEditorMemory.load(key))!.accepted, isNull);
      expect((await LocalEditorMemory.load(key))!.priorities, isEmpty);
      await LocalEditorMemory.save(key, null, () => false);
      expect(await LocalEditorMemory.load(key), isNull);
      expect(LocalEditorMemory.decode('{"detail":"full"}'), isNull);
      expect(
        () => LocalEditorMemory.save('unrelated', memory, () => true),
        throwsArgumentError,
      );
    },
  );
}
