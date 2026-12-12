import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _saveKey = 'oculum_save_v9_manual_rgb_opacity_clean';
const _a = 'qa_party_a';
const _b = 'qa_party_b';
const _monster = 'hero_path_alce';
const _drop = 'corna_alce_cieco';

Map<String, dynamic> _knowledge(String id, {bool purchased = true}) => {
  'monsterBookId': id,
  'seen': true,
  'nameKnown': purchased,
  'weakPoint': purchased,
  'pagePurchased': purchased,
  'themeUnlocked': purchased,
  'discoveredAt': '2026-12-10T00:00:00.000Z',
};

Map<String, dynamic> _chest(int revision) => {
  'revision': revision,
  'obser': revision * 10,
  'items': <dynamic>[],
  'members': <String, dynamic>{},
  'receipts': <String, dynamic>{'qa-receipt': true},
  'monsterDropDiscoveries': {
    _monster: [_drop],
  },
};

Future<T> _driveStorage<T>(
  WidgetTester tester,
  OculumPerformanceProbe probe,
  Future<T> Function() operation,
) async {
  var complete = false;
  late T value;
  Object? failure;
  StackTrace? failureStack;
  await tester.runAsync(() async {
    operation().then<void>(
      (result) {
        value = result;
        complete = true;
      },
      onError: (Object error, StackTrace stack) {
        failure = error;
        failureStack = stack;
        complete = true;
      },
    );
  });
  final watch = Stopwatch()..start();
  while (!complete) {
    // A journal continuation may originate in the fake-clock UI zone.
    // Advance it alongside real storage IO instead of awaiting IO alone.
    probe.cancelPendingSave();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    if (watch.elapsed > const Duration(seconds: 30)) {
      fail('Isolated storage operation did not complete in 30 seconds.');
    }
  }
  if (failure != null) {
    Error.throwWithStackTrace(failure!, failureStack!);
  }
  return value;
}

Future<(dynamic, OculumPerformanceProbe)> _mount(WidgetTester tester) async {
  final (state, probe) = await mountFight(tester);
  await _driveStorage(tester, probe, () => probe.initialSheetLoad());
  await tester.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    state.sharedPreferencesFuture = Future<SharedPreferences>.value(
      await SharedPreferences.getInstance(),
    );
    final directory = Directory(
      'build/party-knowledge-save-test-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    state.saveBlobDirectoryFuture = Future<Directory>.value(directory);
  });
  state.datiCaricati = true;
  state.activeCampaignId = _a;
  state.campagneOculum.clear();
  state.monsterBookPartyDiscoveries.clear();
  state.partyChestCampaigns.clear();
  return (state, probe);
}

void main() {
  testWidgets('party knowledge and delivered drops survive a saved restart', (
    tester,
  ) async {
    final (state, probe) = await _mount(tester);
    try {
      final discoveries = <String, Map<String, dynamic>>{
        '$_a:$_monster': _knowledge(_monster),
        '$_b:custom_retired_id': _knowledge('custom_retired_id'),
      };
      final chests = <String, Map<String, dynamic>>{
        _a: _chest(7),
        _b: {
          ..._chest(4),
          'monsterDropDiscoveries': {
            'custom_retired_id': ['drop-id-from-an-old-custom-catalogue'],
          },
        },
      };
      state.monsterBookPartyDiscoveries.addAll(discoveries);
      state.partyChestCampaigns.addAll(chests);
      Map<String, dynamic>? stored;
      await _driveStorage(tester, probe, () => probe.save());
      await tester.runAsync(() async {
        stored = jsonDecode((await probe.savedRaw())!) as Map<String, dynamic>;
      });
      expect(stored!['monsterBookPartyDiscoveries'], discoveries);
      expect(stored!['partyChestCampaigns'], chests);
      final current = (stored!['campaigns'] as List).single as Map;
      expect(current['monsterBookPartyDiscoveries'], {
        '$_a:$_monster': discoveries['$_a:$_monster'],
      });
      expect(current['partyChestCampaigns'], {_a: chests[_a]});
      state.monsterBookPartyDiscoveries.clear();
      state.partyChestCampaigns.clear();
      await _driveStorage(tester, probe, () => probe.reloadSave());
      expect(state.monsterBookPartyDiscoveries, discoveries);
      expect(state.partyChestCampaigns, chests);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets(
    'campaign-only knowledge restores without importing another party',
    (tester) async {
      final (state, probe) = await _mount(tester);
      try {
        final book = _knowledge(_monster);
        final chest = _chest(2);
        probe.loadCampaign({
          'id': _a,
          'schedePersonaggio': [probe.snapshot()],
          'monsterBookPartyDiscoveries': {
            '$_a:$_monster': book,
            '$_b:foreign': _knowledge('foreign'),
            '${_a}x:foreign': _knowledge('foreign'),
          },
          'partyChestCampaigns': {_a: chest, _b: _chest(99)},
        });
        expect(state.monsterBookPartyDiscoveries, {'$_a:$_monster': book});
        expect(state.partyChestCampaigns, {_a: chest});
        expect(probe.campaignSnapshot()['partyChestCampaigns'], {_a: chest});
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets('an older campaign snapshot cannot replace newer party state', (
    tester,
  ) async {
    final (state, probe) = await _mount(tester);
    try {
      final newer = _knowledge(_monster, purchased: false)
        ..['customMarker'] = 'newer-global-entry';
      final newerChest = _chest(12);
      state.monsterBookPartyDiscoveries['$_a:$_monster'] = newer;
      state.monsterBookPartyDiscoveries['$_b:keep'] = _knowledge('keep');
      state.partyChestCampaigns[_a] = newerChest;
      state.partyChestCampaigns[_b] = _chest(6);
      final retired = _knowledge('retired:legacy');
      probe.loadCampaign({
        'id': _a,
        'schedePersonaggio': [probe.snapshot()],
        'monsterBookPartyDiscoveries': {
          '$_a:$_monster': _knowledge(_monster),
          '$_a:retired:legacy': retired,
        },
        'partyChestCampaigns': {_a: _chest(1)},
      });
      expect(state.monsterBookPartyDiscoveries['$_a:$_monster'], newer);
      expect(state.monsterBookPartyDiscoveries['$_a:retired:legacy'], retired);
      expect(state.monsterBookPartyDiscoveries.containsKey('$_b:keep'), isTrue);
      expect(state.partyChestCampaigns[_a], newerChest);
      expect(state.partyChestCampaigns[_b], _chest(6));
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets(
    'a legacy root save without party fields starts with empty knowledge',
    (tester) async {
      final (state, probe) = await _mount(tester);
      try {
        final sheet = probe.snapshot();
        state.monsterBookPartyDiscoveries['$_a:$_monster'] = _knowledge(
          _monster,
        );
        state.partyChestCampaigns[_a] = _chest(9);
        await tester.runAsync(() async {
          expect(
            await probe.writeBlob(
              _saveKey,
              jsonEncode({
                'saveVersion': 11,
                'saveRevision': 41,
                'multiScheda': true,
                'activeCampaignId': _a,
                'schedaCorrente': 0,
                'schedePersonaggio': [sheet],
                'campaigns': [
                  {
                    'id': _a,
                    'schedePersonaggio': [sheet],
                  },
                ],
              }),
            ),
            isTrue,
          );
        });
        await _driveStorage(tester, probe, () => probe.reloadSave());
        expect(state.monsterBookPartyDiscoveries, isEmpty);
        expect(state.partyChestCampaigns, isEmpty);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );
}
