import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test('Postea guards prioritize the visible guest around the lab corner', () {
    final run = LiteRun(
      seed: 72241,
      biome: LiteBiome.postea,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.spadaScudo,
      explorationRoutes: true,
      suspendedRoutes: true,
      playerCount: 2,
    )..stageClear = true;
    run.achievements.add(LitePosteaOrganization.megaPolloDefeatKey);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    run.position = run.posteaOrganizationEntrance!;
    expect(run.interactPosteaOrganization(), isTrue);
    final elite =
        run.enemies.singleWhere(
            (foe) => foe.kind == LiteEnemyKind.guardiaElitePostea,
          )
          ..position = const Point(173.5, 34.3)
          ..cooldown = 0;
    run.enemies.retainWhere((foe) => foe == elite);

    run.position = const Point(171.5, 32.75);
    final guest = run.coopFighters.single..position = const Point(168.6, 38);
    expect(
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        elite.position,
        attack: false,
      ),
      isTrue,
    );
    run.advanceFrame(1 / 120);
    expect(elite.attackTarget, guest.position);
    expect(run.posteaGuardWarning(elite)?.label, 'Ventaglio');
  });

  test('Postea interaction uses only sender position and current action', () {
    var run = LiteRun(
      seed: 72241,
      biome: LiteBiome.postea,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      suspendedRoutes: true,
      playerCount: 2,
    )..stageClear = true;
    run.achievements.add(LitePosteaOrganization.megaPolloDefeatKey);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final oldHost = run.position;
    run.coopFighters.single.position = run.posteaOrganizationEntrance!;
    OculumLiteCoop createAuthority() => OculumLiteCoop(
      runId: 'postea',
      localAccount: 'host',
      authority: run,
      send: (_) async => true,
    );
    var authority = createAuthority();

    void command(
      String action,
      int id, {
      String sender = 'guest',
      String transport = 'a',
    }) {
      authority.receive(
        {
          'runId': 'postea',
          'kind': 'playInput',
          'stage': run.stage,
          'arena': run.inputArena,
          'input': id,
          'move': [0, 0],
          'aim': [
            run.coopFighters.single.position.x,
            run.coopFighters.single.position.y,
          ],
          'restAction': {
            'id': id,
            'kind': 'posteaOrganization',
            'item': action,
            'actor': 'host',
            'position': [192, 27],
          },
        },
        account: sender,
        sessionId: transport,
        verifiedMaster: false,
      );
    }

    command('enter', 1, sender: 'outsider');
    command('pressure', 1);
    expect(run.posteaOrganizationDiscovered, isFalse);
    command('enter', 2);
    expect(run.inPosteaOrganization(run.coopFighters.single), isTrue);
    expect(run.position, oldHost);
    command('archive', 3);
    expect(
      run.posteaOrganizationTerminals.every((term) => !term.active),
      isTrue,
    );

    run.coopFighters.single.position =
        run.posteaOrganizationTerminals.first.position;
    command('archive', 4);
    expect(run.posteaOrganizationTerminals.first.guarded, isTrue);
    expect(run.posteaOrganizationTerminals.first.active, isFalse);
    for (final guard in run.enemies.where(
      (enemy) => enemy.kind == LiteEnemyKind.guardiaMinorePostea,
    )) {
      guard.hp = 0;
    }
    command('archive', 5);
    expect(run.posteaOrganizationTerminals.first.active, isTrue);
    expect(run.posteaOrganizationGateOpen, isFalse);
    authority.dispose();
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    authority = createAuthority();
    run.coopFighters.single.position =
        run.posteaOrganizationTerminals.last.position;
    command('archive', 1, transport: 'b');
    expect(run.posteaOrganizationTerminals.last.active, isFalse);
    command('pressure', 2, transport: 'b');
    expect(run.posteaOrganizationGateOpen, isFalse);
    run.enemies
            .singleWhere(
              (enemy) => enemy.kind == LiteEnemyKind.guardiaElitePostea,
            )
            .hp =
        0;
    command('pressure', 3, transport: 'b');
    expect(run.posteaOrganizationGateOpen, isTrue);

    run.coopFighters.single.position = const Point(196, 30.75);
    command('leave', 4, transport: 'b');
    expect(run.inPosteaOrganization(run.coopFighters.single), isFalse);
    expect(run.position, oldHost);
    authority.dispose();
  });

  test('host and guest enter and return independently within the same run', () {
    final run = LiteRun(
      seed: 72242,
      biome: LiteBiome.postea,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      explorationRoutes: true,
      suspendedRoutes: true,
      playerCount: 2,
    )..stageClear = true;
    run.achievements.add(LiteMegaPolloCombat.defeatKey);
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
    final guest = run.coopFighters.single;
    final entrance = run.posteaOrganizationEntrance!;
    run.position = guest.position = entrance;
    final authority = OculumLiteCoop(
      runId: 'postea-party',
      localAccount: 'host',
      authority: run,
      send: (_) async => true,
    );
    void guestAction(String action, int id) => authority.receive(
      {
        'runId': 'postea-party',
        'kind': 'playInput',
        'stage': run.stage,
        'arena': run.inputArena,
        'input': id,
        'move': [0, 0],
        'aim': [guest.position.x, guest.position.y],
        'restAction': {'id': id, 'kind': 'posteaOrganization', 'item': action},
      },
      account: 'guest',
      sessionId: 'same-team',
      verifiedMaster: false,
    );

    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.inPosteaOrganization(), isTrue);
    expect(guest.position, entrance);
    guestAction('enter', 1);
    expect(run.inPosteaOrganization(guest), isTrue);
    final guestInside = guest.position;
    run.position = const Point(147.6, 27);
    expect(run.interactPosteaOrganization(), isTrue);
    expect(run.inPosteaOrganization(), isFalse);
    expect(guest.position, guestInside);
    final hostOutside = run.position;
    guest.position = const Point(147.6, 27);
    guestAction('leave', 2);
    expect(run.inPosteaOrganization(guest), isFalse);
    expect(run.floorSectorAt(guest.position), LiteMapSector.corteEst);
    expect(run.position, hostOutside);
    expect(run.enemies.where(run.isPosteaGuard), hasLength(3));
    authority.dispose();
  });
}
