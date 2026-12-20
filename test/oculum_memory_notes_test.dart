import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/pages/oculum_eye_memory_page.dart';
import 'package:oculum/services/oculum_diary_knowledge_sync.dart';
import 'package:oculum/services/oculum_diary_memory.dart';
import 'package:oculum/services/oculum_memory_notes.dart';

void main() {
  late List<Map<String, dynamic>> sheets;
  setUp(() {
    sheets = [
      {'sheetTag': 'PG', 'nome': 'Luce'},
      {'sheetTag': 'PET', 'alchemyPet': 'p', 'alchemyPetOwnerTag': 'PG'},
      {
        'sheetTag': 'BOT',
        'monsterBookSourceId': 'meccanio_elite',
        'meccanioOwnerTag': 'PG',
      },
      {'sheetTag': 'OTHER', 'nome': 'Luce'},
      {
        'sheetTag': 'COPY',
        'alchemyPet': 'p',
        'alchemyPetOwnerTag': 'PG',
        'realtimeSharedSheet': true,
      },
      {'sheetTag': 'OLD', 'alchemyPet': 'p'},
    ];
  });
  const draft = (
    campaign: 'alpha',
    tag: 'PG',
    id: 'note:01',
    text: '',
    revision: 0,
  );
  bool write(EyeNote note, String text, {bool manage = false}) => saveEyeNote(
    sheets: sheets,
    activeTag: 'PG',
    manageCampaign: manage,
    campaign: 'alpha',
    original: note,
    text: text,
  );
  test('only own local PG and pets linked by owner tag are writable', () {
    final visible = eyeTargets(
      sheets: sheets,
      activeTag: 'PG',
      manageCampaign: false,
    );
    expect(visible.map((row) => row.tag), ['PG', 'PET', 'BOT']);
    for (final tag in ['PG', 'PET', 'BOT', 'OTHER', 'COPY', 'OLD']) {
      final original = (
        campaign: 'alpha',
        tag: tag,
        id: 'note:01',
        text: '',
        revision: 0,
      );
      final allowed = ['PG', 'PET', 'BOT'].contains(tag);
      expect(write(original, 'Avvistato'), allowed);
      if (!allowed) expect(write(original, 'Master', manage: true), isTrue);
    }
    expect(
      eyeTargets(sheets: sheets, activeTag: 'COPY', manageCampaign: false),
      isEmpty,
    );
    sheets.add({'sheetTag': 'PG'});
    expect(
      eyeTargets(sheets: sheets, activeTag: 'PG', manageCampaign: false),
      isEmpty,
    );
  });

  test(
    're-check read-only and restricted flags on owner and pet at submit',
    () {
      const pet = (
        campaign: 'alpha',
        tag: 'PET',
        id: 'note:02',
        text: '',
        revision: 0,
      );
      sheets[1]['realtimeReadOnlyByMaster'] = true;
      expect(write(pet, 'Prova'), isFalse);
      sheets[1].remove('realtimeReadOnlyByMaster');
      sheets.first['realtimeRestrictedByMaster'] = 'SI';
      expect(write(pet, 'Prova'), isFalse);
      expect(write(draft, 'Prova'), isFalse);
      sheets.first.remove('realtimeRestrictedByMaster');
      sheets[1]['alchemyPetOwnerTag'] = 'OTHER';
      expect(write(pet, 'Prova'), isFalse);
    },
  );

  test('selecting a pet directly cannot bypass a locked owner', () {
    for (final tag in ['PET', 'BOT']) {
      final original = (
        campaign: 'alpha',
        tag: tag,
        id: 'note:direct',
        text: '',
        revision: 0,
      );
      bool edit({bool staff = false}) => saveEyeNote(
        sheets: sheets,
        activeTag: tag,
        manageCampaign: staff,
        campaign: 'alpha',
        original: original,
        text: 'Appunto',
      );
      for (final flag in [
        'realtimeReadOnlyByMaster',
        'realtimeRestrictedByMaster',
      ]) {
        sheets.first[flag] = true;
        expect(edit(), isFalse, reason: '$tag under $flag');
        sheets.first.remove(flag);
      }
      sheets.first['realtimeSharedSheet'] = true;
      expect(edit(), isFalse);
      sheets.first.remove('realtimeSharedSheet');
      expect(edit(), isTrue);
    }
    sheets.first['realtimeRestrictedByMaster'] = true;
    final master = eyeTargets(
      sheets: sheets,
      activeTag: 'PET',
      manageCampaign: true,
    );
    expect(master.singleWhere((t) => t.tag == 'PET').editable, isTrue);
  });

  test('server approval of a pet alone cannot assert ownership of its PG', () {
    List<EyeTarget> petVisible(Set<String> accepted) => eyeTargets(
      sheets: sheets,
      activeTag: 'PET',
      manageCampaign: false,
      verifiedTags: accepted,
    );
    expect(petVisible({'PET'}), isEmpty);
    expect(petVisible({'PG'}), isEmpty);
    expect(petVisible({'PG', 'PET'}).single.editable, isTrue);
    sheets.add({'sheetTag': 'pg'});
    expect(petVisible({'PG', 'PET'}), isEmpty);
  });

  testWidgets(
    'open selector drops revoked sheets without discarding the draft',
    (tester) async {
      final changes = ValueNotifier<int>(0);
      addTearDown(changes.dispose);
      final owners = {'PG': 'Luce', 'PET': 'Falena'};
      EyeNote? submitted;
      String? submittedText;
      await tester.pumpWidget(
        MaterialApp(
          home: OculumMemoryNotesPage(
            campaign: 'alpha',
            changes: changes,
            readBook: () => (
              owners: Map.of(owners),
              writable: owners.keys.toSet(),
              notes: const <EyeNote>[],
              receipts: const <DiaryDocument>[],
            ),
            save: (record, text) async {
              submitted = record;
              submittedText = text;
              return true;
            },
          ),
        ),
      );
      await tester.tap(find.byTooltip('Aggiungi ricordo'));
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'La chiave');
      owners.remove('PET');
      changes.value++;
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.text('La chiave'), findsOneWidget);
      await tester.tap(find.text('Salva'));
      await tester.pumpAndSettle();
      expect(submitted?.tag, 'PG');
      expect(submittedText, 'La chiave');
    },
  );

  test(
    'lossless save, campaign isolation, stale revisions and duplicate IDs',
    () {
      final sheet = sheets.first;
      sheet['eyeMemoryNotes'] = [
        null,
        {'opaque': 'legacy'},
      ];
      expect(write(draft, '   '), isFalse);
      expect(write(draft, 'x' * 241), isFalse);
      expect(write(draft, '🎲' * 240), isTrue);
      expect(write(draft, 'Duplicate'), isFalse);
      final old = readEyeNotes(sheet, 'alpha').single;
      expect(readEyeNotes(sheet, 'beta'), isEmpty);
      expect(
        saveEyeNote(
          sheets: sheets,
          activeTag: 'PG',
          manageCampaign: true,
          campaign: 'beta',
          original: old,
          text: 'Changed',
        ),
        isFalse,
      );
      sheets = (jsonDecode(jsonEncode(sheets)) as List)
          .cast<Map<String, dynamic>>()
          .reversed
          .toList();
      expect(write(old, ' Correzione '), isTrue);
      expect(write(old, 'Modifica obsoleta'), isFalse);
      final saved = sheets.last;
      final row = readEyeNotes(saved, 'alpha').single;
      expect(row.text, 'Correzione');
      expect(row.revision, 2);
      expect(saved['eyeMemoryNotes'][1]['opaque'], 'legacy');
      saved['eyeMemoryNotes'].add(saved['eyeMemoryNotes'].last);
      expect(write(row, 'Ambiguo'), isFalse);
      saved['eyeMemoryNotes'] = 'unrecognized';
      expect(write(draft, 'Sovrascrivi'), isFalse);
      expect(saved['eyeMemoryNotes'], 'unrecognized');
    },
  );

  test('local notes and pet links never leave via shared sheets', () {
    expect(write(draft, 'Confidenziale'), isTrue);
    expect(diaryPublicSheet(sheets.first), isNot(contains('eyeMemoryNotes')));
    expect(diaryPublicSheet(sheets[1]), isNot(contains('alchemyPetOwnerTag')));
    expect(readEyeNotes(sheets.first, 'alpha').single.text, 'Confidenziale');
  });

  test('co-Master requires explicit grant from the single active writer', () {
    final users = <Map<String, dynamic>>[
      {
        'role': 'master',
        'campaignId': 'alpha',
        'memoryEditors': ['A'],
      },
      {'role': 'coMaster', 'sessionId': 'A'},
      {'role': 'coMaster', 'sessionId': 'B'},
    ];
    bool granted({
      String role = 'coMaster',
      String session = 'A',
      String campaign = 'alpha',
    }) => eyeDelegationConfirmed(
      authenticatedRole: role,
      session: session,
      campaign: campaign,
      presence: users,
    );
    expect(granted(), isTrue);
    expect(granted(role: 'player'), isFalse);
    expect(granted(session: 'B'), isFalse);
    expect(granted(campaign: 'beta'), isFalse);
    users.add({'role': 'master', 'campaignId': 'alpha'});
    expect(granted(), isFalse);
    users.last['masterWriterCapable'] = false;
    expect(granted(), isTrue);
    users.first.remove('memoryEditors');
    users[1]['memoryEditors'] = ['A'];
    expect(granted(), isFalse);
  });
  test(
    'only verified owner keys can receive or acknowledge private updates',
    () {
      final users = <Map<String, dynamic>>[
        {
          'knowledgeSenderTag': 'OWNER',
          'knowledgePublicKey': 'wrong',
          'role': 'player',
          'userId': 'other',
          'sessionId': 'fake',
          'localSheetTags': ['OTHER'],
        },
        {
          'knowledgePublicKey': 'verified',
          'role': 'master',
          'userId': 'uid',
          'sessionId': 'A',
          'localSheetTags': ['OWNER'],
        },
      ];
      expect(diaryVerifiedKey(users, 'Owner'), 'verified');
      expect(diaryVerifiedKey(users, 'OWNER', userId: 'other'), isNull);
      expect(diaryVerifiedKey(users, 'OWNER', sessionId: 'fake'), isNull);
      expect(diaryVerifiedKey(users, 'OTHER', masterOnly: true), isNull);
      expect(
        diaryVerifiedKey(
          users,
          'owner',
          userId: 'uid',
          sessionId: 'A',
          masterOnly: true,
        ),
        'verified',
      );
      users.add({
        ...users.last,
        'sessionId': 'B',
        'knowledgePublicKey': 'ambiguous',
      });
      expect(diaryVerifiedKey(users, 'OWNER'), isNull);
    },
  );
  test(
    'canonical server tags preserve legacy encrypted delivery and acknowledgements',
    () {
      final sender = DiaryKnowledgeSync()
        ..enqueue(
          room: 'room',
          senderTag: 'Master',
          recipients: ['Player'],
          entity: const DiaryEntity('id', 'Gatto', 'creature'),
          originalName: 'Gatto',
          role: 'dead',
        );
      final target = DiaryKnowledgeSync();
      final sealed = sender.seal(sender.outbox.single, target.publicKey);
      sealed['senderTag'] = 'MASTER';
      final message = target.open(sealed, sender.publicKey);
      expect(target.accept(message!), isTrue);
      expect(target.documentsFor('room', 'PLAYER'), hasLength(1));
      expect(sender.acknowledge(message['id'], 'PLAYER'), isTrue);
    },
  );

  for (final width in [340.0, 1366.0]) {
    testWidgets(
      'annotate a confirmed event without rewriting it, search and revoke at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 690);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final changes = ValueNotifier<int>(0);
        addTearDown(changes.dispose);
        final memory = DiaryMemory({}, [])
          ..addCombatDeaths(const [
            DiaryCombatDeath(
              id: 'fight-9',
              killerName: 'Luce',
              ownerTag: 'PG',
              victimTag: 'V',
              victimName: 'Ombra',
            ),
          ]);
        final receipt = memory.relations.single.evidence.document;
        expect(receipt.ownerTag, 'PG');
        final fact = receipt.text;
        await tester.pumpWidget(
          MaterialApp(
            home: OculumMemoryNotesPage(
              campaign: 'alpha',
              readBook: () => changes.value > 0
                  ? null
                  : (
                      owners: {'PG': 'Luce', 'PET': 'Pet'},
                      writable: {'PG', 'PET'},
                      notes: readEyeNotes(sheets.first, 'alpha').toList(),
                      receipts: [receipt],
                    ),
              changes: changes,
              save: (original, text) async => write(original, text),
            ),
          ),
        );
        await tester.tap(find.textContaining('Ombra'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'Trovata la chiave');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salva'));
        await tester.pumpAndSettle();
        expect(find.text('Trovata la chiave'), findsOneWidget);
        expect(receipt.text, fact);
        expect(readEyeNotes(sheets.first, 'alpha').single.id, receipt.id);
        await tester.enterText(find.byType(TextField), 'non presente');
        await tester.pumpAndSettle();
        expect(find.text('Nessun ricordo trovato.'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'CHIAVE');
        await tester.pumpAndSettle();
        expect(find.text('Trovata la chiave'), findsOneWidget);
        await tester.tap(find.byTooltip('Aggiungi ricordo'));
        await tester.pumpAndSettle();
        expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), 'Chiave di ottone');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salva'));
        await tester.pumpAndSettle();
        expect(find.text('Chiave di ottone'), findsOneWidget);
        await tester.tap(find.text('Chiave di ottone'));
        await tester.pumpAndSettle();
        changes.value++;
        await tester.pumpAndSettle();
        expect(find.text('La scheda non è più modificabile.'), findsOneWidget);
        expect(find.text('Salva'), findsNothing);
        await tester.tap(find.text('Chiudi'));
        await tester.pumpAndSettle();
        expect(find.text('Trovata la chiave'), findsNothing);
        expect(find.byTooltip('Aggiungi ricordo'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
