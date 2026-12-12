import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/game/oculum_resurrection_stone.dart';
import 'package:oculum/services/oculum_diary_memory.dart';

void main() {
  const quest = 'quest:12:1';
  const title = 'Sconfiggete un nemico di Ghiaccio';
  const reward = <String, dynamic>{
    'id': quest,
    'title': title,
    'recipient': 'id',
    'bonus': {'scudo': 3},
    'roll': 42,
    'obser': 15,
  };
  const stone = <String, dynamic>{
    'campaignId': 'c',
    'deathId': 'death:123:456',
    'startedAtSeconds': 259200,
    'expiresAtSeconds': 262800,
    'closed': true,
    'stoneUseId': 'stone:death:123:456',
  };

  DiaryMemory project({
    required Map<String, dynamic> sheet,
    Map<String, dynamic> rewards = const {},
    String campaign = 'c',
    String questCampaign = 'q',
    bool english = false,
    DiaryMemory? into,
  }) {
    final memory = into ?? DiaryMemory({}, []);
    memory.addStoryReceipts(
      sheet: sheet,
      questRewards: rewards,
      englishElementName: (id) => id == 'fulmine' ? 'Lightning' : id,
      campaign: campaign,
      questCampaign: questCampaign,
      ownerTag: 'id',
      owner: 'Senka',
      english: english,
    );
    return memory;
  }

  test('Personal receipts are read once without changing the saved data', () {
    final sheet = <String, dynamic>{
      'sheetTag': 'id',
      'receivedPartyQuestRewards': ['q:$quest', 'q:$quest'],
      'resurrectionStoneWindow': {...stone},
      'custom': {'note': 'Da conservare'},
    };
    final rewards = <String, dynamic>{
      quest: {...reward},
    };
    final before = jsonEncode([sheet, rewards]);
    final memory = project(sheet: sheet, rewards: rewards);
    project(sheet: sheet, rewards: rewards, into: memory);
    expect(jsonEncode([sheet, rewards]), before);
    expect(
      memory.relations.map((r) => r.state),
      unorderedEquals(['quest_reward', 'resurrected']),
    );
    final ids = <String>{};
    for (final relation in memory.relations) {
      final doc = relation.evidence.document;
      expect(doc.id, isNotEmpty);
      expect(ids.add(doc.id), isTrue);
      expect(doc.isRecorded, isTrue);
      expect(doc.isFightReceipt, isFalse);
      expect(doc.isRebirth, isFalse);
      // The window timestamps are for death and expiry, not resurrection.
      expect(doc.day, 0);
      expect(doc.text, contains('Senka'));
      if (relation.state == 'quest_reward') {
        expect(doc.text, contains(title));
      }
    }
  });

  test('Only complete automatic quest titles change with the language', () {
    for (final pair in {
      'Sconfiggete 2 nemici di livello almeno 5':
          'Defeat 2 enemies of level 5 or higher',
      'Sconfiggete un nemico fulmine di livello almeno 7':
          'Defeat an enemy of level 7 or higher (Lightning)',
      'Sconfiggete un nemico di livello almeno 3':
          'Defeat an enemy of level 3 or higher',
      'Un membro del party raggiunge +4 Velo': 'A party member reaches +4 Veil',
      'Le guglie': 'Le guglie',
    }.entries) {
      final m = project(
        sheet: const {
          'receivedPartyQuestRewards': ['q:$quest'],
        },
        rewards: {
          quest: {...reward, 'title': pair.key},
        },
        english: true,
      );
      expect(m.relations.single.evidence.document.text, contains(pair.value));
    }
  });

  test('Switching languages preserves receipt IDs and the quest title', () {
    Map<String, DiaryDocument> localized(bool english) {
      final memory = project(
        sheet: const {
          'receivedPartyQuestRewards': ['q:$quest'],
          'resurrectionStoneWindow': stone,
        },
        rewards: const {quest: reward},
        english: english,
      );
      return {for (final r in memory.relations) r.state: r.evidence.document};
    }

    final it = localized(false);
    final en = localized(true);
    for (final state in ['quest_reward', 'resurrected']) {
      expect(en[state]!.id, it[state]!.id);
      expect(en[state]!.text, isNot(it[state]!.text));
      expect(en[state]!.text, contains('Senka'));
    }
    expect(it['quest_reward']!.text, contains(title));
    expect(en['quest_reward']!.text, contains(title));
  });

  test('Quest and stone use their own campaign scopes independently', () {
    List<String> states(String local, String party) => project(
      sheet: const {
        'receivedPartyQuestRewards': ['q:$quest'],
        'resurrectionStoneWindow': stone,
      },
      rewards: const {quest: reward},
      campaign: local,
      questCampaign: party,
    ).relations.map((r) => r.state).toList();

    expect(states('c', 'c'), ['resurrected']);
    expect(states('q', 'q'), ['quest_reward']);
    expect(states('q', 'c'), isEmpty);
  });

  test('A mismatched sheet cannot claim either event', () {
    final memory = project(
      sheet: const {
        'sheetTag': 'another',
        'receivedPartyQuestRewards': ['q:$quest'],
        'resurrectionStoneWindow': stone,
      },
      rewards: const {quest: reward},
    );
    expect(memory.relations, isEmpty);
  });

  test('A chest entry alone or a receipt alone cannot establish a quest', () {
    for (final received in <Object?>[
      null,
      'q:$quest',
      [],
      ['c:$quest'],
      ['q:quest:12:0'],
    ]) {
      final memory = project(
        sheet: {'receivedPartyQuestRewards': received},
        rewards: const {quest: reward},
      );
      expect(memory.relations, isEmpty, reason: '$received');
    }
    expect(
      project(
        sheet: const {
          'receivedPartyQuestRewards': ['q:$quest'],
        },
      ).relations,
      isEmpty,
    );
  });

  test('Only matching personal quest rewards with a title are projected', () {
    for (final row in <Map<String, dynamic>>[
      {...reward, 'recipient': 'other'},
      {...reward}..remove('title'),
      {...reward, 'title': '   '},
      {...reward, 'id': 'quest:12:2'},
    ]) {
      final memory = project(
        sheet: const {
          'receivedPartyQuestRewards': ['q:$quest', 'q:quest:12:2'],
        },
        rewards: {quest: row},
      );
      expect(memory.relations, isEmpty, reason: '$row');
    }
    for (final id in [
      'monster-shield:encounter:tag:id',
      'monster-gratitude:encounter:tag:id',
      'planar:reward:id',
    ]) {
      final memory = project(
        sheet: {
          'receivedPartyQuestRewards': ['q:$id'],
        },
        rewards: {
          id: {...reward, 'id': id},
        },
      );
      expect(memory.relations, isEmpty, reason: id);
    }
  });

  test(
    'Later deaths retain stone evidence, without duplicate dates or rewards',
    () {
      final sheet = <String, dynamic>{'resurrectionStoneWindow': stone};
      final first = OculumResurrectionWindow.fromJson(stone)!;
      oculumRememberResurrection(sheet, first, calendarDay: 7);
      oculumRememberResurrection(sheet, first);
      final next = OculumResurrectionWindow.recordDeath(
        current: first,
        isNewConfirmedDeath: true,
        campaignId: 'c',
        deathId: 'next',
        worldClockSeconds: 300000,
        normalizedDifficulty: 'normale',
      )!;
      sheet['resurrectionStoneWindow'] = next.toJson();
      oculumRememberResurrection(sheet, next);
      oculumRememberResurrection(sheet, next.close());
      expect(project(sheet: sheet).relations.single.evidence.document.day, 7);
      final second = next.close(useId: 'stone:next');
      sheet['resurrectionStoneWindow'] = second.toJson();
      oculumRememberResurrection(sheet, second, calendarDay: 8);
      final reloaded = jsonDecode(jsonEncode(sheet)) as Map<String, dynamic>;
      expect(reloaded['eyeMemoryResurrections'], hasLength(2));
      expect(
        project(sheet: reloaded).relations.map((r) => r.evidence.document.day),
        [7, 8],
      );
      expect(project(sheet: reloaded, campaign: 'other').relations, isEmpty);
      final legacy = <String, dynamic>{};
      oculumRememberResurrection(legacy, first);
      expect(project(sheet: legacy).relations.single.evidence.document.day, 0);
    },
  );

  test('Other closures and broken windows never imply a resurrection', () {
    for (final window in <Object?>[
      null,
      'legacy',
      {},
      {...stone}..remove('stoneUseId'),
      {...stone, 'closed': false},
      {...stone, 'stoneUseId': 'stone:another-death'},
      {...stone, 'deathId': '', 'stoneUseId': 'stone:'},
      {...stone, 'startedAtSeconds': -1},
      {...stone, 'expiresAtSeconds': 1},
      {...stone, 'startedAtSeconds': 'unknown'},
      {...stone}..remove('expiresAtSeconds'),
    ]) {
      final memory = project(sheet: {'resurrectionStoneWindow': window});
      expect(memory.relations, isEmpty, reason: '$window');
    }
  });
}
