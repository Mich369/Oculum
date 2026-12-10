import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_campaign_directory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _a = 'qa_lifecycle_a';
const _b = 'qa_lifecycle_b';
const _source = 'qa:legacy';
const _monster = 'retired:legacy:monster';
const _drop = 'drop:custom:7';

Map<String, dynamic> _knowledge(String id) => {
  'monsterBookId': id,
  'seen': true,
  'nameKnown': true,
  'pagePurchased': true,
  'customMarker': 'discovery-kept',
};

Map<String, dynamic> _chest() => {
  'revision': 7,
  'obser': 123,
  'receipts': {'$_source:receipt': true},
  'monsterDropDiscoveries': {
    _monster: [_drop],
  },
  'items': [
    {
      'id': '$_source:item',
      'name': 'Bottino personalizzato',
      'monsterLoot': {
        'id': '$_source:loot',
        'monsterId': _monster,
        'sourceMonsterBookId': _monster,
        'catalogueDropId': _drop,
      },
    },
  ],
};

Map<String, dynamic> _emptyChest() => {
  'obser': 0,
  'items': <dynamic>[],
  'members': <String, dynamic>{},
  'revision': 0,
  'receipts': <String, dynamic>{},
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
      'build/rinascita-catalogo-20261210/lifecycle-test-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    state.saveBlobDirectoryFuture = Future<Directory>.value(directory);
  });
  state.datiCaricati = true;
  state.linguaInglese = false;
  state.activeCampaignId = _a;
  state.campagneOculum.clear();
  state.monsterBookPartyDiscoveries.clear();
  state.partyChestCampaigns.clear();
  return (state, probe);
}

void main() {
  testWidgets(
    'recovered copy remaps campaign keys while preserving legacy loot IDs',
    (tester) async {
      final (state, probe) = await _mount(tester);
      try {
        final otherDiscovery = _knowledge('other-party');
        final otherChest = _chest()..['revision'] = 99;
        final foreignBackupChest = _chest()..['revision'] = 1;
        state.monsterBookPartyDiscoveries['$_b:other-party'] = otherDiscovery;
        state.partyChestCampaigns[_b] = otherChest;
        final source = <String, dynamic>{
          'id': _source,
          'name': 'Archivi',
          'campaignDirectoryOwnerId': 'qa-account',
          'schedePersonaggio': [probe.snapshot()],
          'monsterBookRemovedIds': ['retired:catalogue-entry'],
          'customExtension': {'id': '$_source:untouched'},
          'monsterBookPartyDiscoveries': {
            '$_source:$_monster': _knowledge(_monster),
            '${_source}x:foreign': _knowledge('foreign'),
          },
          'partyChestCampaigns': {_source: _chest(), _b: foreignBackupChest},
        };
        final before = jsonEncode(source);
        await _driveStorage(
          tester,
          probe,
          () => probe.recoverCampaignCopy(
            'qa-account',
            const OculumOtherDeviceCampaign(
              deviceId: 'qa-other-device',
              campaignId: _source,
              campaignName: 'Archivi',
              platform: 'android',
            ),
            {
              'campaigns': [source],
            },
          ),
        );
        final recovered = Map<String, dynamic>.from(
          (state.campagneOculum as List).whereType<Map>().singleWhere(
            (campaign) => campaign['name'] == 'Archivi (Copia)',
          ),
        );
        final id = recovered['id'] as String;
        expect(id, isNot(_source));
        expect(recovered.containsKey('campaignDirectoryOwnerId'), isFalse);
        expect(recovered['monsterBookPartyDiscoveries'], {
          '$id:$_monster': _knowledge(_monster),
          '${_source}x:foreign': _knowledge('foreign'),
        });
        expect(recovered['partyChestCampaigns'], {
          id: _chest(),
          _b: foreignBackupChest,
        });
        expect(recovered['customExtension'], source['customExtension']);
        expect(
          recovered['monsterBookRemovedIds'],
          source['monsterBookRemovedIds'],
        );
        expect(jsonEncode(source), before);

        probe.loadCampaign(recovered);
        expect(state.activeCampaignId, id);
        expect(state.monsterBookPartyDiscoveries, {
          '$_b:other-party': otherDiscovery,
          '$id:$_monster': _knowledge(_monster),
        });
        expect(state.partyChestCampaigns, {
          _b: otherChest,
          _a: _emptyChest(),
          id: _chest(),
        });
        expect(probe.campaignSnapshot()['partyChestCampaigns'], {id: _chest()});
        state.partyChestCampaigns[id]['items'][0]['monsterLoot']['id'] =
            'edited-copy';
        state.monsterBookPartyDiscoveries['$id:$_monster']['seen'] = false;
        expect(jsonEncode(source), before);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets('cancelling permanent deletion preserves party knowledge', (
    tester,
  ) async {
    final (state, probe) = await _mount(tester);
    try {
      state.monsterBookPartyDiscoveries['$_a:$_monster'] = _knowledge(_monster);
      state.partyChestCampaigns[_a] = _chest();
      state.campagneOculum.add(probe.campaignSnapshot());
      final deleting = probe.deleteCampaignPermanently();
      await tester.pumpAndSettle();
      expect(find.text('Eliminare campagna per sempre?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Annulla'));
      await tester.pumpAndSettle();
      await deleting;
      expect(state.activeCampaignId, _a);
      expect(state.campagneOculum, hasLength(1));
      expect(state.monsterBookPartyDiscoveries, {
        '$_a:$_monster': _knowledge(_monster),
      });
      expect(state.partyChestCampaigns, {_a: _chest()});
    } finally {
      await closeFixture(tester, probe);
    }
  });

  testWidgets('a changed active campaign invalidates the deletion dialog', (
    tester,
  ) async {
    final (state, probe) = await _mount(tester);
    try {
      final discoveries = <String, Map<String, dynamic>>{
        '$_a:$_monster': _knowledge(_monster),
        '$_b:other-party': _knowledge('other-party'),
      };
      final chests = <String, Map<String, dynamic>>{
        _a: _chest(),
        _b: _chest()..['revision'] = 99,
      };
      state.monsterBookPartyDiscoveries.addAll(discoveries);
      state.partyChestCampaigns.addAll(chests);
      state.campagneOculum.add(probe.campaignSnapshot());
      final otherCampaign = <String, dynamic>{
        'id': _b,
        'name': 'Seconda',
        'schedePersonaggio': [probe.snapshot()],
      };
      state.campagneOculum.add(otherCampaign);
      final deleting = probe.deleteCampaignPermanently();
      await tester.pumpAndSettle();
      expect(find.text('Eliminare campagna per sempre?'), findsOneWidget);
      probe.loadCampaign(otherCampaign);
      await tester.tap(find.text('Elimina per sempre'));
      await tester.pumpAndSettle();
      await deleting;
      expect(state.activeCampaignId, _b);
      expect(state.campagneOculum, hasLength(2));
      expect(state.monsterBookPartyDiscoveries, discoveries);
      expect(state.partyChestCampaigns, chests);
    } finally {
      await closeFixture(tester, probe);
    }
  });

  for (final keepAnotherCampaign in [true, false]) {
    testWidgets(
      'confirmed deletion isolates party knowledge with another campaign=$keepAnotherCampaign',
      (tester) async {
        final (state, probe) = await _mount(tester);
        try {
          final retained = <String, Map<String, dynamic>>{
            '$_b:$_monster': _knowledge(_monster),
            '${_a}x:near-prefix': _knowledge('near-prefix'),
          };
          state.monsterBookPartyDiscoveries.addAll({
            '$_a:$_monster': _knowledge(_monster),
            '$_a:another-retired-monster': _knowledge(
              'another-retired-monster',
            ),
            ...retained,
          });
          state.partyChestCampaigns.addAll({_a: _chest(), _b: _chest()});
          state.campagneOculum.add(probe.campaignSnapshot());
          if (keepAnotherCampaign) {
            state.campagneOculum.add({
              'id': _b,
              'name': 'Seconda',
              'schedePersonaggio': [probe.snapshot()],
              'monsterBookPartyDiscoveries': {
                '$_b:$_monster': _knowledge(_monster),
              },
              'partyChestCampaigns': {_b: _chest()},
            });
          }
          final deleting = probe.deleteCampaignPermanently();
          await tester.pumpAndSettle();
          expect(find.text('Eliminare campagna per sempre?'), findsOneWidget);
          expect(state.monsterBookPartyDiscoveries['$_a:$_monster'], isNotNull);
          await tester.tap(find.text('Elimina per sempre'));
          await _driveStorage(tester, probe, () => deleting);
          expect(state.activeCampaignId, keepAnotherCampaign ? _b : isNot(_a));
          expect(
            (state.campagneOculum as List).where(
              (campaign) => campaign['id'] == _a,
            ),
            isEmpty,
          );
          expect(state.monsterBookPartyDiscoveries, retained);
          final expectedChests = {
            _b: _chest(),
            if (!keepAnotherCampaign)
              (state.activeCampaignId as String): _emptyChest(),
          };
          expect(state.partyChestCampaigns, expectedChests);
          Map<String, dynamic>? stored;
          await tester.runAsync(() async {
            stored =
                jsonDecode((await probe.savedRaw())!) as Map<String, dynamic>;
          });
          expect(stored!['monsterBookPartyDiscoveries'], retained);
          expect(stored!['partyChestCampaigns'], expectedChests);
          await _driveStorage(tester, probe, () => probe.reloadSave());
          expect(state.monsterBookPartyDiscoveries, retained);
          expect(state.partyChestCampaigns, expectedChests);
        } finally {
          await closeFixture(tester, probe);
        }
      },
    );
  }
}
