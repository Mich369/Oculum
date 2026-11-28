import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/services/oculum_lite_save_files.dart';
import 'package:oculum_rl/services/oculum_lite_saves.dart';
import 'package:oculum_rl/services/oculum_save_profile.dart';
import 'package:oculum_rl/widgets/oculum_lite_appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SaveFiles implements OculumLiteSaveFiles {
  final entries = <String, String>{};

  @override
  Future<String?> read(String key) async => entries[key];

  @override
  Future<void> replace(String key, String value) async => entries[key] = value;
}

LiteRun _world({int players = 2}) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: players,
  );
  for (var i = 1; i < players; i++) {
    expect(
      run.addCoopFighter(
        'guest-$i',
        'Ospite $i',
        LiteHero.ashley,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
  }
  return run..dead = true;
}

OculumLiteCoop _session({LiteRun? world, int epoch = 2}) => OculumLiteCoop(
  runId: 'retry-fixture',
  localAccount: world == null ? 'guest-1' : 'master',
  authority: world,
  epoch: epoch,
  send: (_) async => true,
);

void _vote(
  OculumLiteCoop host,
  String voter,
  bool agree, {
  int? stage,
  int? epoch,
  String? arena,
}) {
  final world = host.authority!;
  host.receive(
    {
      'kind': 'playVote',
      'runId': host.runId,
      'epoch': epoch ?? host.epoch,
      'stage': stage ?? world.stage,
      'arena': arena ?? world.inputArena,
      'retry': agree,
    },
    account: voter,
    sessionId: 'session-$voter',
    verifiedMaster: false,
  );
}

void _frame(
  OculumLiteCoop guest,
  LiteRun world,
  int frame, {
  int? epoch,
  bool? decision,
  bool tie = false,
}) {
  guest.receive(
    {
      'kind': 'playState',
      'runId': guest.runId,
      'epoch': epoch ?? guest.epoch,
      'frame': frame,
      'world': world.toJson(includeEffects: true),
      'retryVotes': {'master': true, 'guest-1': false},
      if (decision != null) 'retryDecision': decision,
      if (tie) 'retryTied': true,
    },
    account: 'master',
    sessionId: 'master-session',
    verifiedMaster: true,
  );
}

String _slot(int seed) => OculumLiteSaveSlot(
  run: LiteRun(seed: seed, hero: LiteHero.evasore, weapon: LiteWeapon.arco),
  name: 'Run $seed',
  appearance: const OculumLiteAppearance(),
  attempt: 1,
  startingWeapon: LiteWeapon.arco,
  startingBiome: LiteBiome.campo,
).encode();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final majority in [true, false]) {
    test('three valid ballots settle majority $majority', () {
      final host = _session(world: _world(players: 3));
      addTearDown(host.dispose);
      _vote(host, 'guest-1', !majority, epoch: host.epoch - 1);
      _vote(host, 'guest-1', !majority, arena: 'different-section');
      _vote(host, 'outsider', !majority);
      expect(host.retryYes + host.retryNo, 0);
      host.voteRetry(majority);
      _vote(host, 'guest-1', !majority);
      _vote(host, 'guest-1', majority);
      expect(host.retryYes, 1);
      expect(host.retryNo, 1);
      expect(host.retryDecision, isNull);
      _vote(host, 'guest-2', majority);
      expect(host.retryDecision, majority);
      expect(host.retryTied, isFalse);
      expect(host.retryYes, majority ? 2 : 1);
      expect(host.retryNo, majority ? 1 : 2);
    });
  }

  test(
    'a tied vote settles once and survives older frames and late ballots',
    () {
      final world = _world();
      final host = _session(world: world);
      final guest = _session();
      addTearDown(host.dispose);
      addTearDown(guest.dispose);
      host.voteRetry(true);
      _vote(host, 'guest-1', false);
      expect(host.retryTied, isTrue);
      final verdict = host.retryDecision!;
      for (var i = 0; i < 8; i++) {
        _vote(host, 'guest-1', true);
        host.voteRetry(false);
        expect(host.retryDecision, verdict);
      }
      _frame(guest, world, 4, decision: verdict, tie: true);
      _frame(guest, world, 3, decision: !verdict);
      _frame(guest, world, 12, decision: !verdict, epoch: 1);
      expect(guest.retryDecision, verdict);
      expect(guest.retryTied, isTrue);
      expect(guest.localRetryChoice, isFalse);
      expect(guest.retryLobbyReady, verdict);
    },
  );

  test(
    'deleting a native slot masks legacy and leaves another slot intact',
    () async {
      final key = oculumLiteSaveSlotKey(0);
      final secondKey = oculumLiteSaveSlotKey(1);
      final legacy = _slot(11);
      SharedPreferences.setMockInitialValues({
        key: legacy,
        secondKey: _slot(41),
      });
      final prefs = await SharedPreferences.getInstance();
      final files = _SaveFiles();
      var store = OculumLiteSaveStore(prefs, files);
      expect((await store.read(0)).save?.run.seed, 11);
      await store.deleteSlot(0);
      store = OculumLiteSaveStore(prefs, files);
      expect((await store.read(0)).save, isNull);
      expect((await store.read(1)).save?.run.seed, 41);
      expect(prefs.getString(key), isNull);
      await store.write(0, _slot(19));
      expect((await store.read(0)).save?.run.seed, 19);
    },
  );

  test(
    'a backed-up deletion suppresses legacy even with a damaged primary',
    () async {
      final key = oculumLiteSaveSlotKey(0);
      SharedPreferences.setMockInitialValues({key: _slot(11)});
      final prefs = await SharedPreferences.getInstance();
      final files = _SaveFiles();
      final store = OculumLiteSaveStore(prefs, files);
      await store.deleteSlot(0);
      files.entries[key] = '{"schema":';
      await prefs.setString(key, _slot(11)); // A stale legacy migration source.
      final slot = await OculumLiteSaveStore(prefs, files).read(0);
      expect(slot.save, isNull);
      expect(slot.unreadable, isFalse);
    },
  );

  test(
    'editing or deleting a slot affects only the compiled save profile',
    () async {
      const normal = 'oculum_lite_v1_1';
      const windowsTest = 'oculum_lite_v1_1__test';
      expect(
        oculumLiteSaveSlotKey(0),
        oculumUsesIsolatedSaveProfile ? windowsTest : normal,
      );
      if (oculumUsesIsolatedSaveProfile) {
        expect(oculumProfileFileSuffix, '_test');
        expect(
          oculumAuthSessionStorageKey('example'),
          'sb-example-auth-token__test',
        );
      } else {
        expect(oculumProfileFileSuffix, '');
        expect(oculumAuthSessionStorageKey('example'), 'sb-example-auth-token');
      }
      final otherKey = oculumUsesIsolatedSaveProfile ? normal : windowsTest;
      final other = _slot(83);
      SharedPreferences.setMockInitialValues({
        normal: oculumUsesIsolatedSaveProfile ? other : _slot(10),
        windowsTest: oculumUsesIsolatedSaveProfile ? _slot(10) : other,
      });
      final prefs = await SharedPreferences.getInstance();
      final store = OculumLiteSaveStore(prefs);
      expect((await store.read(0)).save?.run.seed, 10);
      await store.deleteSlot(0);
      expect((await store.read(0)).save, isNull);
      expect(prefs.getString(otherKey), other);
      await store.write(0, _slot(19));
      expect((await store.read(0)).save?.run.seed, 19);
      expect(prefs.getString(otherKey), other);
    },
  );
}
