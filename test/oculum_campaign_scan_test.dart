import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/services/oculum_campaign_scan.dart';
import 'package:oculum/services/oculum_save_profile.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _campaign(String id, {int day = 1, int count = 1}) => {
  'id': id,
  'name': 'Sala $id',
  'updatedAt': DateTime.utc(2024, 1, day).toIso8601String(),
  'schedePersonaggio': List.generate(
    count,
    (i) => {
      'nome': 'PG $i',
      'sheetTag': 't$i',
      'diario': ['Evento $i'],
      'ritratto': '$i-immagine',
      'pv': i + 1,
      'riserva': {'spesi': i},
    },
  ),
  'worldClock': {'ore': 32},
  'occhiCaduti': [
    {'grado': 3},
  ],
  'storySessionNotes': [
    {'testo': 'sessione'},
  ],
  'futureExtension': {'preserva': true},
};
String _backup(List<Map<String, dynamic>> campaigns) => jsonEncode({
  'oculumBackup': true,
  'campaigns': campaigns,
  'account': {'fake': 'excluded'},
});
OculumBackupSource _file(String name, String raw) =>
    (name: name, read: () async => raw);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'La cartella scelta include gli archivi di aggiornamento del solo profilo corretto',
    () async {
      if (!oculumCanScanFolder) return;
      final temp = await Directory.systemTemp.createTemp('oculum-qa-updates-');
      addTearDown(() => temp.delete(recursive: true));
      final dir = await temp.resolveSymbolicLinks();
      const normal = [
        'Oculum-20261128130540234.json',
        'Oculum-20261128130540234017-recente.json',
        'Oculum-backup-20261128130540234.json',
      ];
      const isolated = ['Oculum-Test-20261128130540234-recente.json'];
      for (final name in [
        ...normal,
        ...isolated,
        'Oculum-12.json',
        'Oculum-Windows.json',
        'Oculum-backup-private.json',
      ]) {
        await File('$dir/$name').writeAsString(_backup([_campaign(name)]));
      }
      final files = await oculumFolderBackups(dir);
      expect(
        files.map((file) => file.name),
        unorderedEquals(oculumUsesIsolatedSaveProfile ? isolated : normal),
      );
    },
  );
  test(
    'Impronta compatibile con vecchi archivi, caratteri speciali e immagini',
    () async {
      final row = _campaign('prova')
        ..['masterSessionNotes'] = 'Città di Ghiaccio ❄️ 🐉 "۞"\n\\'
        ..['mapImage'] = 'A' * 170000;
      final index = OculumCampaignScan();
      await index.scan([
        _file('A', _backup([row])),
      ]);
      final item = index.missing([]).single;
      final previous = base64Url.encode(
        SHA256Digest().process(utf8.encode(jsonEncode(row))),
      );
      expect(item.meta.fingerprint, previous);
      expect(await item.readVerified(), row);
    },
  );
  test(
    'Due copie senza updatedAt con data di salvataggio e contatori diversi',
    () async {
      final index = OculumCampaignScan();
      String backup(
        String date,
        int revision,
        int hp, {
        String field = 'savedAt',
      }) => jsonEncode({
        field: date,
        'saveRevision': revision,
        'campaigns': [
          {
            'id': 'qa',
            'name': 'Prova',
            'schedePersonaggio': [
              {'nome': 'Ari', 'currentHp': hp, 'sheetTag': 'PG-A'},
            ],
          },
        ],
      });
      final newest = _file('nuovo', backup('2026-08-03T11:00:00Z', 2, 4));
      final oldest = _file('vecchio', backup('2026-08-01T10:00:00Z', 51, 15));
      final classicNewest = _file(
        'nuovo',
        backup('2026-08-03T11:00:00Z', 2, 4, field: 'backupCreatedAt'),
      );
      final classicOldest = _file(
        'vecchio',
        backup('2026-08-01T10:00:00Z', 51, 15, field: 'backupCreatedAt'),
      );
      for (final pair in [
        [classicOldest, classicNewest],
        [newest, oldest],
        [oldest, newest],
      ]) {
        await index.scan([pair.first]);
        await index.scan([pair.last], append: true);
        final item = index.missing([]).single;
        expect(item.source.name, 'nuovo');
        expect(
          (await item.readVerified())!['schedePersonaggio'][0]['currentHp'],
          4,
        );
        expect(index.missing(['qa']), isEmpty);
      }
    },
  );

  test(
    'MultiScheda con identificativo mantiene i riferimenti della sola campagna',
    () async {
      final index = OculumCampaignScan();
      final data = {
        'activeCampaignId': 'a:prima',
        'multiScheda': true,
        'campaignName': 'Guardia',
        'schedePersonaggio': [
          {'sheetTag': 'PG-A', 'nome': 'Ari'},
        ],
        'partyChestCampaigns': {
          'a:prima': {'revision': 1},
          'altra': {'revision': 6},
          'a:prima:due': {'revision': 7},
        },
        'monsterBookPartyDiscoveries': {
          'a:prima:custom:orso': {'grado': 3},
          'altra:ombra': {'grado': 1},
          'a:prima:due:falena': {'grado': 1},
        },
        'pawnGuardians': [
          {'ownerTag': 'PG-A', 'id': 'sentinella'},
        ],
        'sheetSidebarPlacements': {
          'PG-A': {'folderId': 'f1'},
        },
        'vttState': {
          'tokens': [
            {'id': 'tok-A', 'sheetTag': 'PG-A'},
          ],
        },
      };
      await index.scan([_file('storico', jsonEncode(data))]);
      final row = await index.missing([]).single.readVerified();
      expect(row!['id'], 'a:prima');
      expect(row['partyChestCampaigns'], {
        'a:prima': {'revision': 1},
      });
      expect(row['monsterBookPartyDiscoveries'], {
        'a:prima:custom:orso': {'grado': 3},
      });
      for (final key in [
        'pawnGuardians',
        'sheetSidebarPlacements',
        'vttState',
      ]) {
        expect(row[key], data[key]);
      }
    },
  );

  test(
    'Salvataggio JSON esplicito, verifica e nessuna sovrascrittura',
    () async {
      final folder = await Directory.systemTemp.createTemp('oculum-export-');
      addTearDown(() => folder.delete(recursive: true));
      final target = File('${folder.path}/oculum_backup_A.json');
      final raw = _backup([_campaign('a'), _campaign('b')]);
      final result = await oculumExportBackup(
        copy: null,
        save: () => oculumWriteNewBackup(target, raw),
        web: false,
      );
      expect(result, (copied: false, file: true));
      final rejected = await oculumExportBackup(
        copy: null,
        save: () => oculumWriteNewBackup(target, 'altro'),
        web: false,
      );
      expect(rejected, (copied: false, file: false));
      expect(await target.readAsString(), raw);
    },
  );

  test(
    'Offerta una tantum, aggiornamento solo su scelta, revoca persistente',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final first = OculumScanPreferences(prefs);
      expect(first.autoRefresh, isFalse);
      expect(first.folder, isNull);
      expect(await first.claimOffer(), isTrue);
      await first.setRefresh(true);
      await first.setFolder('/cartella');
      final next = OculumScanPreferences(prefs);
      expect(await next.claimOffer(), isFalse);
      expect(next.autoRefresh, isTrue);
      expect(next.folder, '/cartella');
      await next.setFolder(null);
      await next.setRefresh(false);
      expect(first.autoRefresh, isFalse);
      expect(first.folder, isNull);
    },
  );
  test(
    'Più campagne, duplicati e ID già locali, dati intatti e niente account',
    () async {
      final index = OculumCampaignScan();
      final newest = _campaign('r', day: 2)..['saveRevision'] = 5;
      await index.scan([
        _file('a', _backup([_campaign('esiste'), _campaign('r', day: 2)])),
        _file('b', _backup([newest, _campaign('s')])),
        _file('c', _backup([_campaign('r')])),
      ]);
      final results = index.missing(['esiste']);
      expect(results.map((e) => e.meta.id), ['r', 's']);
      expect(results.first.source.name, 'b');
      expect(await results.first.readVerified(), newest);
      expect(index.missing(['r', 's', 'esiste']), isEmpty);
      expect(index.running, isFalse);
      expect(index.invalid, 0);
    },
  );
  test(
    'File modificato, anche a parità di nome, ID, data e revisione, non viene importato',
    () async {
      final index = OculumCampaignScan();
      final data = _campaign('r');
      await index.scan([
        (name: 'backup', read: () async => _backup([data])),
      ]);
      data['worldClock'] = {'ore': 33};
      expect(await index.missing([]).single.readVerified(), isNull);
    },
  );
  test(
    'Legge multiScheda storico, genera ID stabile e scarta impostazioni globali',
    () async {
      final legacy = _campaign('x')
        ..remove('id')
        ..['multiScheda'] = true
        ..['account'] = 'privato';
      final index = OculumCampaignScan();
      await index.scan([_file('legacy', jsonEncode(legacy))]);
      await index.scan([_file('secondo', jsonEncode(legacy))], append: true);
      final copy = await index.missing([]).single.readVerified();
      expect(copy!['id'], startsWith('legacy_'));
      expect(copy['schedePersonaggio'], legacy['schedePersonaggio']);
      expect(copy['worldClock'], legacy['worldClock']);
      expect(copy.containsKey('account'), isFalse);
    },
  );
  test(
    'Il vecchio elenco vuoto recupera le schede disponibili e deduplica il JSON riordinato',
    () async {
      final old = {
        'campaigns': [],
        'multiScheda': true,
        'activeCampaignId': '',
        'campaignName': 'Archivio',
        'schedePersonaggio': [
          {'nome': 'Archivista', 'currentHp': 4, 'sheetTag': 'tag-A'},
        ],
        'ricette': [
          {'nome': 'Sfera'},
        ],
      };
      final index = OculumCampaignScan();
      await index.scan([
        _file('storico', jsonEncode(old)),
        _file(
          'riordinato',
          jsonEncode({
            ...old,
            'schedePersonaggio': [
              {'sheetTag': 'tag-A', 'nome': 'Archivista', 'currentHp': 4},
            ],
          }),
        ),
      ]);
      expect(index.invalid, 0);
      final copy = await index.missing([]).single.readVerified();
      expect(copy!['name'], 'Archivio');
      expect(copy['recipes'], old['ricette']);
      expect(copy['schedePersonaggio'], old['schedePersonaggio']);
    },
  );
  test(
    'Recupera soltanto il baule e le scoperte della campagna scelta, preferendo la radice aggiornata',
    () async {
      final old = _campaign('uno')
        ..['partyChestCampaigns'] = {
          'uno': {'revision': 1},
        }
        ..['monsterBookPartyDiscoveries'] = {
          'uno:lupo': {'livello': 1},
          'uno:iena': {'livello': 2},
        };
      final index = OculumCampaignScan();
      final root = {
        'campaigns': [old, _campaign('due')],
        'activeCampaignId': 'due',
        'partyChestCampaigns': {
          'uno': {
            'revision': 2,
            'contenuto': ['arma'],
          },
          'due': {'revision': 3},
        },
        'monsterBookPartyDiscoveries': {
          'uno:lupo': {'livello': 4},
          'due:orso': {'livello': 3},
        },
      };
      await index.scan([(name: 'scelta', read: () async => jsonEncode(root))]);
      final entry = index.missing(['due']).single;
      final copy = await entry.readVerified();
      expect(copy!['partyChestCampaigns'], {
        'uno': {
          'revision': 2,
          'contenuto': ['arma'],
        },
      });
      expect(copy['monsterBookPartyDiscoveries'], {
        'uno:lupo': {'livello': 4},
        'uno:iena': {'livello': 2},
      });
      root['partyChestCampaigns'] = {
        'uno': {'revision': 3},
      };
      expect(await entry.readVerified(), isNull);
    },
  );
  test('Una revisione recente nella radice prevale a parità di data', () async {
    final index = OculumCampaignScan();
    String backup(int revision) => jsonEncode({
      'campaigns': [_campaign('a')..['masterSessionNotes'] = 'v$revision'],
      'saveRevision': revision,
    });
    await index.scan([
      _file('primo', backup(1)),
      _file('ultimo', backup(3)),
      _file('secondo', backup(2)),
    ]);
    final choice = index.missing([]).single;
    expect(choice.source.name, 'ultimo');
    expect((await choice.readVerified())!['masterSessionNotes'], 'v3');
  });
  test(
    'Le scoperte con ID storici simili non passano a un’altra campagna',
    () async {
      final index = OculumCampaignScan();
      final root = {
        'campaigns': [_campaign('m'), _campaign('m:1')],
        'monsterBookPartyDiscoveries': {
          'm:1:vipera': {'grado': 3},
          'm:custom:gatto': {'grado': 1},
        },
      };
      await index.scan([_file('archivio', jsonEncode(root))]);
      final a = await index.missing(['m:1']).single.readVerified();
      final b = await index.missing(['m']).single.readVerified();
      expect(a!['monsterBookPartyDiscoveries'], {
        'm:custom:gatto': {'grado': 1},
      });
      expect(b!['monsterBookPartyDiscoveries'], {
        'm:1:vipera': {'grado': 3},
      });
    },
  );
  test(
    'Continua dopo dati corrotti, file inaccessibile e slot vuoto',
    () async {
      final index = OculumCampaignScan();
      await index.scan([
        _file('rotto', '['),
        _file('altro', '{"x":3}'),
        _file('vuoto', _backup([_campaign('a', count: 0)])),
        _file(
          'tipo errato',
          _backup([
            _campaign('b')..['schedePersonaggio'] = ['abc'],
          ]),
        ),
        (
          name: 'negato',
          read: () async => throw const FileSystemException('Access denied'),
        ),
        (name: 'manca', read: () async => null),
        _file('ok', _backup([_campaign('c')])),
      ]);
      expect(index.invalid, 5);
      expect(index.missing([]).single.meta.id, 'c');
    },
  );
  test('Una ricerca sostituita non inserisce risultati tardivi', () async {
    final index = OculumCampaignScan();
    final slow = Completer<String?>();
    final first = index.scan([(name: 'old', read: () => slow.future)]);
    expect(index.running, isTrue);
    await index.scan([
      _file('b', _backup([_campaign('b')])),
    ]);
    slow.complete(_backup([_campaign('a')]));
    await first;
    expect(index.running, isFalse);
    expect(index.missing([]).single.meta.id, 'b');
  });
  test(
    'Solo backup autorizzati, senza ricorsione, senza link, verifica anche alla rilettura',
    () async {
      final temp = await Directory.systemTemp.createTemp('oculum-scan-');
      addTearDown(() => temp.delete(recursive: true));
      final dir = await temp.resolveSymbolicLinks();
      final good = File('$dir/oculum_backup_A.json');
      await good.writeAsString(_backup([_campaign('a')]));
      final other = File('$dir/altro.json');
      await other.writeAsString('privato');
      await Directory('$dir/sub').create();
      await File('$dir/sub/oculum_backup_B.json').writeAsString('non leggere');
      if (!Platform.isWindows) {
        await Link('$dir/oculum_backup_C.json').create(other.path);
      }
      final files = await oculumFolderBackups(dir);
      expect(files.single.name, 'oculum_backup_A.json');
      expect(await files.single.read(), await good.readAsString());
      if (!Platform.isWindows) {
        await good.delete();
        await Link(good.path).create(other.path);
        await expectLater(
          files.single.read(),
          throwsA(isA<FileSystemException>()),
        );
      }
      await expectLater(
        oculumFolderBackups('path'),
        throwsA(isA<FileSystemException>()),
      );
    },
  );
  test(
    'Export web avvia il download senza attendere il permesso appunti',
    () async {
      final copy = Completer<void>();
      var downloading = false;
      final result = oculumExportBackup(
        copy: () => copy.future,
        save: () async {
          downloading = true;
          return true;
        },
        web: true,
      );
      expect(downloading, isTrue);
      copy.completeError(StateError('clipboard denied'));
      expect(await result, (copied: false, file: true));
    },
  );
  test(
    'Export nativo tenta il file se appunti negati, segnala se entrambi falliscono',
    () async {
      final success = await oculumExportBackup(
        copy: () async {},
        save: () => fail('unexpected write'),
        web: false,
      );
      expect(success, (copied: true, file: false));
      final fallback = await oculumExportBackup(
        copy: () => throw StateError('unavailable'),
        save: () async => true,
        web: false,
      );
      expect(fallback, (copied: false, file: true));
      final failure = await oculumExportBackup(
        copy: () => throw StateError('unavailable'),
        save: () => throw StateError('denied'),
        web: false,
      );
      expect(failure, (copied: false, file: false));
    },
  );
  test(
    '1000 schede sintetiche conservate, incluse immagini, diario e metadati',
    () async {
      final data = _campaign('stress', count: 1000);
      final raw = _backup([data]);
      final index = OculumCampaignScan();
      final clock = Stopwatch()..start();
      await index.scan([_file('stress', raw)]);
      final found = index.missing([]).single;
      expect(found.meta.sheets, 1000);
      final elapsed = clock.elapsedMilliseconds;
      final verified = await found.readVerified();
      clock.stop();
      debugPrint(
        '1000 schede, ${utf8.encode(raw).length} byte · indice ${elapsed}ms, rilettura ${clock.elapsedMilliseconds - elapsed}ms',
      );
      expect(verified, data);
    },
  );
}
