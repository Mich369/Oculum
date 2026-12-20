import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/services/oculum_campaign_scan.dart';
import 'package:oculum/services/oculum_campaign_upgrade.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _item(String id, {String? owner, bool archived = false}) =>
    {
      'id': id,
      'name': 'Omonima',
      'campaignDirectoryOwnerId': ?owner,
      if (archived) 'archivedAt': '2026-03-01',
      'schedePersonaggio': [
        {'sheetTag': 'shared', 'nome': 'Fittizia'},
      ],
    };

OculumBackupSource _file(List<Map> rows) =>
    (name: 'backup.json', read: () async => jsonEncode({'campaigns': rows}));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late OculumCampaignUpgrade ledger;
  late List<Map<String, dynamic>> live;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    ledger = OculumCampaignUpgrade(prefs, 'account-prova');
    live = [_item('A-prova'), _item('B-prova')];
  });
  Future<({int missing, int unreadable, bool cancelled})> check(
    String version,
    List<OculumBackupSource> sources,
  ) => ledger.check(
    build: version,
    current: () => live,
    sources: sources,
    active: () => true,
  );

  test(
    'Cambio versione con tutti gli ID presenti, omonimi e rinomina',
    () async {
      final before = jsonEncode(live);
      expect(ledger.due('v1'), isTrue);
      final intact = await check('v1', [
        _file(live),
        _file(live.reversed.toList()),
      ]);
      expect(intact, (missing: 0, unreadable: 0, cancelled: false));
      expect(jsonEncode(live), before);
      expect(ledger.due('v1'), isFalse);
      expect(ledger.due('v2'), isTrue);
      live.first['name'] = 'Titolo diverso';
      expect((await check('v2', [_file(live)])).missing, 0);
      expect(ledger.due('v2'), isFalse);
      expect(ledger.due('v2@nuovo-binario'), isTrue);
      final stored = prefs
          .getKeys()
          .map((key) => '$key=${prefs.get(key)}')
          .join(' ');
      for (final value in [
        'account-prova',
        'A-prova',
        'B-prova',
        'Omonima',
        'Fittizia',
        'shared',
        'nome',
        'Titolo diverso',
      ]) {
        expect(stored, isNot(contains(value)));
      }
    },
  );

  test(
    'Salto di molte versioni, contano ID mancanti distinti, niente archivi né account estranei',
    () async {
      final old = _file([
        ...live,
        _item('C'),
        _item('D', owner: 'diverso'),
        _item('E', archived: true),
        _item('F', owner: 'account-prova'),
      ]);
      final legacy = (
        name: 'Multi',
        read: () async => jsonEncode({
          'multiScheda': true,
          'activeCampaignId': 'C',
          'schedePersonaggio': [
            {'nome': 'Eco'},
          ],
        }),
      );
      expect((await check('v12', [old, legacy, old])).missing, 2);
      expect(live, hasLength(2));
      final guest = OculumCampaignUpgrade(prefs, null);
      expect(
        (await guest.check(
          build: 'v12',
          current: () => live,
          sources: [old],
          active: () => true,
        )).missing,
        1,
      );
      expect(guest.due('v12'), isFalse);
      expect(OculumCampaignUpgrade(prefs, 'account-altro').due('v12'), isTrue);
    },
  );

  test(
    'Una copia ripiegata non restringe il registro, una cancellazione confermata sì',
    () async {
      final old = _file(live.toList());
      expect(await ledger.recordConfirmed(live), isTrue);
      final vanished = live.removeLast();
      await ledger.recordConfirmed(live);
      expect((await check('v4', [])).missing, 1);
      expect((await check('v5', [old])).missing, 1);
      await ledger.recordConfirmed(live, intentionallyDeleted: ['B-prova']);
      expect((await check('v6', [old])).missing, 0);
      live.add(vanished);
      await ledger.recordConfirmed(live);
      expect((await check('v7', [old])).missing, 0);
      live.removeLast();
      expect((await check('v8', [])).missing, 1);
    },
  );

  test(
    'Durante la scansione arriva la campagna, nessun falso positivo',
    () async {
      final rows = [...live, _item('ritrovata')];
      final delayed = Completer<String?>();
      final running = check('v6', [
        (name: 'prova', read: () => delayed.future),
      ]);
      live.add(_item('ritrovata'));
      delayed.complete(jsonEncode({'campaigns': rows}));
      expect((await running).missing, 0);
    },
  );

  test(
    'Errore di lettura non si trasforma in un controllo riuscito e si riprova',
    () async {
      final result = await check('v2', [
        (name: 'file troncato', read: () async => '{'),
        (
          name: 'file inaccessibile',
          read: () async => throw StateError('test'),
        ),
        _file([...live, _item('salva')]),
      ]);
      expect(result.unreadable, 2);
      expect(result.missing, 1);
      expect(ledger.due('v2'), isTrue);
      expect((await check('v2', [_file(live)])).missing, 0);
      expect(ledger.due('v2'), isFalse);
    },
  );

  test(
    'Sessione scaduta annulla la verifica senza scrivere il timbro',
    () async {
      var active = true;
      final delayed = Completer<String?>();
      final running = ledger.check(
        build: 'v7',
        current: () => live,
        sources: [
          (name: 'in attesa', read: () => delayed.future),
          (
            name: 'in ritardo',
            read: () async => fail('letto da una nuova sessione'),
          ),
        ],
        active: () => active,
      );
      active = false;
      delayed.complete(jsonEncode({'campaigns': live}));
      expect((await running).cancelled, isTrue);
      expect(ledger.due('v7'), isTrue);
      expect(prefs.getKeys(), isEmpty);
    },
  );
}
