import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';
const _bow = LiteWeapon.arco;
const _sword = LiteWeapon.spadaScudo;
const _gloves = LiteWeapon.guanti;
const _staff = LiteWeapon.scettro;
const _assigned = [_bow, _sword, _gloves];

Map<String, dynamic> _wire(Map<String, dynamic> payload) =>
    jsonDecode(jsonEncode(payload)) as Map<String, dynamic>;

void main() {
  for (final (label, twoPlayers) in [('solo', false), ('guest rejoin', true)]) {
    for (final direction in [1, -1]) {
      test(
        '$label keeps assigned slots after cycling from a fused primary ($direction)',
        () {
          var run =
              LiteRun(
                  seed: 414,
                  hero: LiteHero.evasore,
                  weapon: _bow,
                  playerCount: twoPlayers ? 2 : 1,
                )
                ..restHub = true
                ..stageClear = true
                ..obser = 500;
          LiteCoopFighter? guest;
          if (twoPlayers) {
            expect(
              run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, _bow),
              isTrue,
            );
            guest = run.coopFighters.single
              ..obser = 500
              ..ownedWeapons.addAll([_gloves, _sword, _staff]);
          } else {
            run.ownedWeapons.addAll([_gloves, _sword, _staff]);
          }
          expect(run.assignQuickWeapon(1, _sword, guest), isTrue);
          expect(run.combatWeaponSlots(guest), _assigned);
          expect(run.fuseWeapons(_staff, _bow, guest), isTrue);

          run = LiteRun.fromJson(_wire(run.toJson()));
          guest = twoPlayers ? run.coopFighters.single : null;
          expect(run.fusedWeapon(guest), _bow);
          expect(run.combatWeaponSlots(guest), [_bow, _sword, _staff]);

          if (guest != null) {
            final host = OculumLiteCoop(
              runId: 'fusion-slots',
              localAccount: 'master',
              authority: run,
              send: (_) async => true,
            );
            addTearDown(host.dispose);
            host.receive(
              _wire({
                'kind': 'playInput',
                'runId': host.runId,
                'stage': run.stage,
                'arena': run.inputArena,
                'input': 1,
                'move': [0, 0],
                'aim': [guest.position.x + 2, guest.position.y],
                'restAction': {
                  'id': 1,
                  'kind': 'cycleWeapon',
                  'item': '$direction',
                },
              }),
              account: _account,
              sessionId: 'returned-device',
              verifiedMaster: false,
            );
            final client = OculumLiteCoop(
              runId: host.runId,
              localAccount: _account,
              send: (_) async => true,
            );
            addTearDown(client.dispose);
            client.receive(
              _wire({
                'kind': 'playState',
                'runId': host.runId,
                'frame': 1,
                'world': run.toJson(includeEffects: true),
              }),
              account: 'master',
              sessionId: 'returned-authority',
              verifiedMaster: true,
            );
            expect(run.combatWeaponSlots(guest), _assigned);
            run = client.run!;
            guest = client.localFighter!;
          } else {
            expect(run.switchCombatWeapon(direction), isTrue);
            run = LiteRun.fromJson(_wire(run.toJson()));
          }

          expect(guest?.weapon ?? run.weapon, direction < 0 ? _sword : _bow);
          expect(run.combatWeaponSlots(guest), _assigned);
          expect(run.fusedWeapon(guest), isNull);
          expect(run.weaponFusion(guest)?.frame, [_staff.name, _bow.name]);
          expect(
            guest?.ownedWeapons ?? run.ownedWeapons,
            unorderedEquals([..._assigned, _staff]),
          );
          expect(run.equipFromForge(_staff, guest), isTrue);
          expect(run.fusedWeapon(guest), _bow);
        },
      );
    }
  }
}
