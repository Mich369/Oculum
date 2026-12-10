import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_trade.dart';

class _TradeSession extends OculumLiteCoop {
  _TradeSession(LiteRun world)
    : super(
        runId: 'live-trade-dialog',
        localAccount: 'master',
        authority: world,
        send: (_) async => true,
      );

  void refresh() => notifyListeners();
}

void main() {
  testWidgets('a trade draft blocks removed items and preserves Niente', (
    tester,
  ) async {
    const offered = LiteWeapon.chakram;
    const requested = LiteWeapon.boomerang;
    final world =
        LiteRun(
            seed: 251,
            hero: LiteHero.evasore,
            weapon: LiteWeapon.arco,
            playerCount: 2,
          )
          ..obstacles.clear()
          ..stageClear = true
          ..position = const Point(8, 11)
          ..obser = 100
          ..ownedWeapons.add(offered);
    expect(
      world.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
    final guest = world.coopFighters.single
      ..position = const Point(9, 11)
      ..ownedWeapons.add(requested);
    final session = _TradeSession(world);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OculumLiteTradeDialog(session: session)),
    );

    Future<void> select(Finder field, String label) async {
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    final itemFields = find.byType(DropdownButton<String>);
    final submit = find.widgetWithText(FilledButton, 'Invia offerta');
    bool canSubmit() => tester.widget<FilledButton>(submit).onPressed != null;
    String? selection(int index) =>
        tester.widget<DropdownButton<String>>(itemFields.at(index)).value;

    await select(find.byType(DropdownButton<int>), 'Ospite');
    await select(itemFields.at(0), offered.label);
    await select(itemFields.at(1), requested.label);
    expect(canSubmit(), isTrue);

    guest.ownedWeapons.remove(requested);
    session.refresh();
    await tester.pump();
    expect(selection(1), isNull);
    expect(canSubmit(), isFalse);

    await select(itemFields.at(1), 'Niente');
    expect(selection(1), '');
    expect(canSubmit(), isTrue);

    world.ownedWeapons.remove(offered);
    session.refresh();
    await tester.pump();
    expect(selection(0), isNull);
    expect(canSubmit(), isFalse);

    await select(itemFields.at(0), 'Obser');
    await tester.enterText(find.byType(TextField), '17');
    await tester.pump();
    expect(canSubmit(), isTrue);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(world.allyTrades.single.give.key, 'obser:17');
    expect(world.allyTrades.single.ask, isNull);
  });
}
