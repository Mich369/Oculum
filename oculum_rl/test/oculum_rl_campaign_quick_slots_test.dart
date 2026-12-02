import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_command_guide.dart';
import 'package:oculum_rl/widgets/oculum_lite_inventory_panel.dart';

LiteRun _run({LiteHero hero = LiteHero.evasore, int players = 1}) => LiteRun(
  seed: 414,
  hero: hero,
  weapon: LiteWeapon.arco,
  playerCount: players,
);

const _loot = [LiteWeapon.guanti, LiteWeapon.spadaScudo, LiteWeapon.boomerang];

void main() {
  test('legacy weapon inventory survives while only three weapons cycle', () {
    final old = _run()
      ..ownedWeapons.addAll(_loot)
      ..weapon = LiteWeapon.boomerang;
    final run = LiteRun.fromJson(old.toJson());
    expect(run.ownedWeapons, hasLength(4));
    expect(run.combatWeaponSlots(), [
      LiteWeapon.arco,
      LiteWeapon.guanti,
      LiteWeapon.boomerang,
    ]);
    expect(run.assignQuickWeapon(2, LiteWeapon.spadaScudo), isTrue);
    expect(run.weapon, LiteWeapon.spadaScudo);
    expect(run.switchWeapon(), isTrue);
    expect(run.weapon, LiteWeapon.arco);
    expect(run.switchWeapon(-1), isTrue);
    expect(run.weapon, LiteWeapon.spadaScudo);
    expect(run.assignQuickWeapon(1, LiteWeapon.arco), isTrue);
    expect(run.assignQuickWeapon(0, null), isTrue);
    expect(run.assignQuickWeapon(0, LiteWeapon.scettro), isFalse);
    final restored = LiteRun.fromJson(run.toJson());
    expect(restored.combatWeaponSlots(), [
      null,
      LiteWeapon.arco,
      LiteWeapon.spadaScudo,
    ]);
    expect(restored.ownedWeapons, containsAll(_loot));
  });

  test(
    'one selected scroll stays bound after depletion and explicit clear',
    () {
      final old = _run();
      old.scrolls[LiteScroll.dardo.index] = 1;
      old.scrolls[LiteScroll.velo.index] = 1;
      final run = LiteRun.fromJson(old.toJson());
      final target = run.position + const Point<double>(2, 0);
      expect(liteLegacyScrollBindings(run, null), {0: LiteScroll.dardo});
      expect(run.castScroll(2, target), isFalse);
      expect(run.castScroll(0, target), isTrue);
      final restored = LiteRun.fromJson(run.toJson());
      expect(restored.quickCombatScroll(), LiteScroll.dardo);
      expect(restored.scrolls[LiteScroll.velo.index], 1);
      expect(liteLegacyScrollBindings(restored, null), isEmpty);
      expect(restored.assignQuickScroll(LiteScroll.velo), isTrue);
      expect(liteLegacyScrollBindings(restored, null), {0: LiteScroll.velo});
      expect(restored.assignQuickScroll(null), isTrue);
      final cleared = LiteRun.fromJson(restored.toJson());
      expect(cleared.quickCombatScroll(), isNull);
      expect(cleared.scrolls[LiteScroll.velo.index], 1);
    },
  );

  test('a partial quick bar keeps a new equipped weapon after cycling', () {
    final run = _run();
    run.ownedWeapons.add(LiteWeapon.guanti);
    expect(run.assignQuickWeapon(1, null), isTrue);
    run
      ..ownedWeapons.add(LiteWeapon.chakram)
      ..weapon = LiteWeapon.chakram;
    expect(run.switchWeapon(), isTrue);
    expect(run.weapon, LiteWeapon.arco);
    final restore = LiteRun.fromJson(run.toJson());
    expect(restore.combatWeaponSlots(), [
      LiteWeapon.arco,
      LiteWeapon.chakram,
      null,
    ]);
    expect(restore.switchWeapon(), isTrue);
    expect(restore.weapon, LiteWeapon.chakram);
  });

  for (final hero in [LiteHero.slimeBlu, LiteHero.reGoblin]) {
    test(hero.name + ' keeps Q and casts its single scroll on 1', () {
      final run = _run(hero: hero);
      run.scrolls[LiteScroll.velo.index] = 2;
      expect(liteLegacyScrollBindings(run, null), {1: LiteScroll.velo});
      final target = run.position + const Point<double>(2, 0);
      expect(run.castScroll(0, target), isFalse);
      expect(run.castScroll(2, target), isFalse);
      expect(run.castScroll(1, target), isTrue);
      expect(run.scrolls[LiteScroll.velo.index], 1);
    });
  }

  test('Duplicatore retains the three Art bindings and Grimoire layout', () {
    final run = _run(hero: LiteHero.duplicatore)
      ..learnedScrolls.add(LiteScroll.velo);
    run.scrolls[LiteScroll.onda.index] = 1;
    expect(run.assignQuickScroll(LiteScroll.onda), isTrue);
    expect(liteLegacyScrollBindings(run, null), {
      0: LiteScroll.onda,
      2: LiteScroll.velo,
    });
    expect(run.assignGrimoire(3, const LiteGrimoireAction.scroll()), isTrue);
    final restored = LiteRun.fromJson(run.toJson());
    final target = restored.position + const Point<double>(2, 0);
    expect(restored.castScroll(2, target), isTrue);
    expect(restored.scrolls[LiteScroll.onda.index], 1);
    expect(restored.grimoireSlots()[3], const LiteGrimoireAction.scroll());
  });

  test('Master validates and deduplicates a simulated guest loadout', () {
    final world = _run(players: 2);
    expect(
      world.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.ashley,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
    final guest = world.coopFighter('guest')!;
    guest.ownedWeapons.addAll([
      LiteWeapon.arco,
      LiteWeapon.spadaScudo,
      LiteWeapon.boomerang,
    ]);
    guest.supply.scrolls[LiteScroll.dardo] = 1;
    guest.supply.scrolls[LiteScroll.velo] = 1;
    final host = OculumLiteCoop(
      runId: 'slots-fixture',
      localAccount: 'master',
      authority: world,
      epoch: 1,
      send: (_) async => true,
    );
    addTearDown(host.dispose);
    final local = OculumLiteCoop(
      runId: 'slots-fixture',
      localAccount: 'guest',
      epoch: 1,
      send: (_) async => true,
    );
    addTearDown(local.dispose);

    void command(int id, String kind, String item, {int? sequence}) {
      host.receive(
        {
          'kind': 'playInput',
          'runId': host.runId,
          'stage': world.stage,
          'arena': world.inputArena,
          'epoch': host.epoch,
          'input': sequence ?? id,
          'move': [0, 0],
          'aim': [guest.position.x + 2, guest.position.y],
          'restAction': {'id': id, 'kind': kind, 'item': item},
        },
        account: 'guest',
        sessionId: 'guest-session',
        verifiedMaster: false,
      );
    }

    command(1, 'quickWeapon', '1/boomerang');
    command(2, 'quickWeapon', '0/scettro');
    command(3, 'cycleWeapon', '1');
    command(3, 'cycleWeapon', '1', sequence: 4);
    expect(guest.weapon, LiteWeapon.boomerang);
    command(5, 'quickScroll', 'velo');
    command(6, 'scroll', 'dardo');
    command(7, 'scroll', 'velo');
    command(7, 'scroll', 'velo', sequence: 8);
    expect(guest.supply.scrolls[LiteScroll.velo], 0);
    expect(guest.supply.scrolls[LiteScroll.dardo], 1);
    expect(world.scrolls.every((count) => count == 0), isTrue);
    expect(guest.ownedWeapons, hasLength(4));
    local.receive(
      {
        'kind': 'playState',
        'runId': host.runId,
        'epoch': host.epoch,
        'frame': 1,
        'world': world.toJson(includeEffects: true),
      },
      account: 'master',
      sessionId: 'master-session',
      verifiedMaster: true,
    );
    expect(
      local.run?.combatWeaponSlots(local.localFighter),
      world.combatWeaponSlots(guest),
    );
    expect(local.run?.quickCombatScroll(local.localFighter), LiteScroll.velo);
  });

  testWidgets('inventory shows and assigns all campaign quick slots', (
    tester,
  ) async {
    final run = _run()..ownedWeapons.addAll(_loot);
    run.scrolls[LiteScroll.velo.index] = 1;
    final changes = ValueNotifier(0);
    addTearDown(changes.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showLiteInventoryGrid(
              context,
              refresh: changes,
              read: run.inventoryGrid,
              canEdit: () => true,
              onPlace: run.placeInventoryItem,
              readQuickSlots: run.quickSlots,
              onQuickWeapon: (slot, item) {
                final updated = run.assignQuickWeapon(slot, item);
                if (updated) changes.value++;
                return updated;
              },
              onQuickScroll: (item) {
                final updated = run.assignQuickScroll(item);
                if (updated) changes.value++;
                return updated;
              },
            ),
            child: const Text('Apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
    expect(find.text('Slot rapidi'), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-weapon-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-scroll')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('quick-weapon-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LiteWeapon.boomerang.label).last);
    await tester.pumpAndSettle();
    expect(run.combatWeaponSlots()[2], LiteWeapon.boomerang);
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });
}
