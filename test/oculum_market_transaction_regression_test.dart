import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;

void main() {
  testWidgets(
    'a stale offer cannot resell a unique sign after switching merchants',
    (tester) async {
      final dynamic state = await mountSheet(tester, const Size(1440, 900));
      final probe = OculumPerformanceProbe(state);
      try {
        probe.shopOffers();
        final shop = state.merchantActiveProfileId as String;
        probe.shopType('alchimista');
        final previous = probe.shopOffers().singleWhere(
          (offer) => offer['kind'] == 'fate_sign',
        );
        final inventory = state.inventario as List;
        inventory.clear();
        probe.createMerchantProfile();
        probe.switchMerchantProfile(shop);
        final current = probe.shopOffers().singleWhere(
          (offer) => offer['id'] == previous['id'],
        );
        expect(current, isNot(same(previous)));
        final cost = probe.shopCost(current);
        expect(cost, greaterThan(0));
        // A second purchase would still be affordable. Only stock identity
        // and availability can prevent the old callback from charging again.
        state.obserController.text = '${cost * 2}';
        await probe.buyShopOffer(current);
        expect(current['remaining'], 0);
        expect(state.obserController.text, '$cost');
        expect(inventory, hasLength(1));
        final firstItem = inventory.single;
        final events = List.of(state.logEventi as List);
        await probe.buyShopOffer(previous);
        expect(state.obserController.text, '$cost');
        expect(inventory, [same(firstItem)]);
        expect(state.logEventi, events);
        expect(current['remaining'], 0);
        expect(
          probe.shopOffers().where((offer) => offer['id'] == current['id']),
          isEmpty,
        );
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'confirming a title after its shop stock was replaced costs nothing',
    (tester) async {
      final dynamic state = await mountSheet(tester, const Size(1440, 900));
      final probe = OculumPerformanceProbe(state);
      try {
        probe.shopOffers();
        final shop = state.merchantActiveProfileId as String;
        probe.shopType('fabbro');
        probe.shopOffers();
        final offer = (state.merchantStock as List)
            .cast<Map<String, dynamic>>()
            .singleWhere((entry) => entry['kind'] == 'title_item');
        final initial = probe.shopCost(offer) * 2;
        state.obserController.text = '$initial';
        final before = List.of(state.inventario as List);
        final action = probe.buyShopOffer(offer);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Scegli il tuo Item Titolo'), findsOneWidget);
        probe.createMerchantProfile();
        probe.switchMerchantProfile(shop);
        expect(state.merchantStock, isNot(contains(same(offer))));
        await tester.tap(find.widgetWithText(SimpleDialogOption, 'Scudo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await action;
        expect(state.obserController.text, '$initial');
        expect(state.inventario, before);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'the chronicle can still sell its standalone corruption page once',
    (tester) async {
      final dynamic state = await mountSheet(tester, const Size(1440, 900));
      final probe = OculumPerformanceProbe(state);
      try {
        probe.shopOffers();
        probe.shopType('mercato_nero');
        probe.shopOffers();
        final page = (state.merchantStock as List)
            .cast<Map<String, dynamic>>()
            .singleWhere((entry) => entry['kind'] == 'corruption_page');
        probe.shopType('alchimista');
        final cost = probe.shopCost(page);
        expect(cost, greaterThan(0));
        state.obserController.text = '${cost * 2}';
        final sheet = probe.snapshot()..['id'] = 'chronicle-test';
        state.schedePersonaggio.clear();
        state.schedaCorrente = 0;
        await probe.buyShopOffer({...page});
        expect(state.obserController.text, '${cost * 2}');

        state.schedePersonaggio.add(sheet);
        probe.load(sheet);
        await probe.buyShopOffer({...page, 'cost': 1});
        expect(state.obserController.text, '${cost * 2}');
        await probe.buyShopOffer({...page});
        expect(state.obserController.text, '$cost');
        final saved = probe.snapshot();
        expect(saved['planarRuntime']['corruptionPagePurchased'], isTrue);
        state.schedePersonaggio[0] = saved;
        probe.load(saved);
        await probe.buyShopOffer({...page});
        expect(state.obserController.text, '$cost');
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );
}
