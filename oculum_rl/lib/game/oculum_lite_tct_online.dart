import 'oculum_lite_run.dart';
import 'oculum_lite_tct_catalog.dart';
import 'oculum_lite_tct_match.dart';

/// Adapter between authenticated room members and match-local fighter slots.
class LiteTctOnlineRoster {
  LiteTctOnlineRoster(String host, Iterable<String> admittedAccounts)
    : slotsByAccount = _makeSlots(host, admittedAccounts);

  static const roomKind = 'tct-v1';

  final Map<String, String> slotsByAccount;

  static bool matchesRoom(Object? mode, {required bool onlineTct}) =>
      mode == (onlineTct ? roomKind : null);

  static Map<String, String> _makeSlots(
    String host,
    Iterable<String> admittedAccounts,
  ) {
    final accounts = admittedAccounts.toSet()..remove(host);
    final ordered = [host, ...(accounts.toList()..sort())];
    return Map.unmodifiable({
      for (var index = 0; index < ordered.length; index++)
        ordered[index]: 'slot-${index + 1}',
    });
  }

  static int? round(LiteRun? run) => run?.tctMatch?.currentFight?.round;

  static String? scope(LiteRun? run) {
    final match = run?.tctMatch;
    return match == null
        ? null
        : '${match.id}/${match.phase.name}/${match.results.length}';
  }

  bool matches(LiteTctMatch? match, String runId, String host) =>
      match != null &&
      match.mode == LiteTctMode.online &&
      match.id == runId &&
      match.hostSlot == slotsByAccount[host] &&
      match.slots.length == slotsByAccount.length &&
      slotsByAccount.entries.every(
        (entry) => match.profilesBySlot[entry.value] == entry.key,
      );

  static Map<String, Set<String>> readOffers(Object? data) {
    if (data is! Map || data.length > LiteTctShop.values.length) {
      return const {};
    }
    return {
      for (final shop in LiteTctShop.values)
        if (data[shop.name] case final List advertised
            when advertised.length < 128)
          shop.name: {
            for (final item in advertised.whereType<String>())
              if (LiteTctCatalog.isCatalogOffer(shop.name, item)) item,
          },
    };
  }
}
