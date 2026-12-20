import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

void main() {
  test('timestamp-only saves do not create endless staff transfers', () {
    final original = <String, dynamic>{
      'nome': 'Rose',
      'currentHp': 20,
      'localUpdatedAt': 'old',
    };
    expect(
      oculumRealtimeSheetContentSignature(original),
      oculumRealtimeSheetContentSignature({
        ...original,
        'localUpdatedAt': 'new',
      }),
    );
    expect(
      oculumRealtimeSheetContentSignature(original),
      isNot(
        oculumRealtimeSheetContentSignature({...original, 'currentHp': 19}),
      ),
    );
  });

  test(
    'staff resync normalizes sheet fields without losing content or legacy Art',
    () {
      const scope = ['campaign', 'player', 'master-1'];
      String sent(Map<String, dynamic> sheet) =>
          oculumRealtimeSheetContentSignature(sheet, staffScope: scope);
      final original = <String, dynamic>{
        'currentHp': '5',
        'sheetTag': 'PG',
        'items': ['a', 'b'],
        'planarRuntime': {'localUpdatedAt': 'nested'},
      };
      final keys = original.keys.toList();
      final reordered = <String, dynamic>{
        for (final key in keys.reversed) key: original[key],
        'localUpdatedAt': 'new',
        'realtimeReceivedAt': 'now',
        'realtimeSharedAt': 'later',
      };
      final expected = sent(original);
      expect(sent(reordered), expected);
      expect(original.keys, keys);
      expect(reordered['localUpdatedAt'], 'new');
      for (final change in [
        {'currentHp': '6'},
        {'sheetTag': 'other'},
        {
          'items': ['b', 'a'],
        },
        {
          'planarRuntime': {'localUpdatedAt': 'edited'},
        },
        {'extraField': null},
      ]) {
        expect(sent({...original, ...change}), isNot(expected));
      }

      // Rito saves rely on the pre-existing ordered representation.
      expect(
        oculumRealtimeSheetContentSignature({
          'tipo': 'Magia',
          'nome': 'Pioggia',
          'skills': ['Acqua', 'Vapore'],
        }),
        '99a227306516aa90e411b36830e743b642ac104029747075e074636df6d63be1',
      );
    },
  );

  test('ownership accepts normalized inactive tags only for their session', () {
    final users = [
      {
        'sessionId': 'owner',
        'activeSheetTag': 'active',
        'localSheetTags': ['inactive'],
      },
    ];
    expect(
      oculumRealtimePresenceOwnsSheet(users, {
        'sessionId': 'owner',
      }, ' INACTIVE '),
      isTrue,
    );
    expect(
      oculumRealtimePresenceOwnsSheet(users, {
        'sessionId': 'stranger',
      }, 'inactive'),
      isFalse,
    );
    expect(
      oculumRealtimePresenceOwnsSheet(users, {'sessionId': 'owner'}, 'missing'),
      isFalse,
    );
  });

  final encounters = <Map<String, dynamic>>[
    {
      'encounterId': 'first',
      'tokens': [
        {'id': 'rose'},
      ],
    },
    {
      'encounterId': 'second',
      'tokens': [
        {'id': 'slime'},
      ],
    },
    {
      'encounterId': 'merged',
      'mergedEncounterIds': ['old'],
      'tokens': [
        {'id': 'eye'},
      ],
    },
  ];
  test('sheet changes follow their own Master encounter', () {
    expect(
      oculumSelectSharedEncounter(
        encounters,
        sheetTag: 'slime',
        selectedId: 'first',
      )['encounterId'],
      'second',
    );
  });
  test('shared encounter membership ignores sheet tag letter casing', () {
    expect(
      oculumSelectSharedEncounter(
        [
          {
            'encounterId': 'case-insensitive',
            'tokens': [
              {'sheetTag': '  PLAYER-EYE  '},
            ],
          },
        ],
        sheetTag: 'player-eye',
        selectedId: '',
      )['encounterId'],
      'case-insensitive',
    );
  });
  test('unlisted sheets do not inherit another fight', () {
    expect(
      oculumSelectSharedEncounter(
        encounters,
        sheetTag: 'outsider',
        selectedId: 'first',
      )['tokens'],
      isEmpty,
    );
  });
  test('explicit merges preserve participant selection', () {
    expect(
      oculumSelectSharedEncounter(
        encounters,
        sheetTag: 'eye',
        selectedId: 'old',
      )['encounterId'],
      'merged',
    );
  });
  test('Co-Master can inspect the selected Master encounter', () {
    expect(
      oculumSelectSharedEncounter(
        encounters,
        sheetTag: 'staff',
        selectedId: 'second',
        staff: true,
      )['encounterId'],
      'second',
    );
  });
}
