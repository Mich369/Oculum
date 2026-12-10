import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';
import 'oculum_lite_arena.dart';

/// Uses the replicated run state for guests and the live run for the Master.
class OculumLiteAllyHud extends StatelessWidget {
  const OculumLiteAllyHud({
    super.key,
    required this.run,
    required this.viewingAsHost,
    required this.compact,
    this.localFighter,
    this.hostName,
    this.hostAppearance,
    this.guestAppearances = const {},
    this.awaitingFrame = false,
  });

  final LiteRun run;
  final bool viewingAsHost;
  final bool compact;
  final LiteCoopFighter? localFighter;
  final String? hostName;
  final OculumLiteAppearance? hostAppearance;
  final Map<String, OculumLiteAppearance> guestAppearances;
  final bool awaitingFrame;

  @override
  Widget build(BuildContext context) {
    final allies = [
      if (!viewingAsHost) null,
      for (final fighter in run.coopFighters)
        if (fighter != localFighter) fighter,
    ];
    if (allies.isEmpty) return const SizedBox.shrink();

    return Semantics(
      container: true,
      label: 'Stato degli alleati',
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, limits) => FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: limits.maxWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final fighter in allies)
                    _AllyCard(
                      key: ValueKey(fighter?.account ?? 0),
                      run: run,
                      fighter: fighter,
                      name: fighter?.name ?? hostName ?? 'Master',
                      appearance: fighter == null
                          ? hostAppearance
                          : guestAppearances[fighter.account],
                      awaitingFrame: awaitingFrame,
                      compact: compact,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AllyCard extends StatelessWidget {
  const _AllyCard({
    super.key,
    required this.run,
    required this.fighter,
    required this.name,
    required this.appearance,
    required this.awaitingFrame,
    required this.compact,
  });

  final LiteRun run;
  final LiteCoopFighter? fighter;
  final String name;
  final OculumLiteAppearance? appearance;
  final bool awaitingFrame;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final hero = fighter?.hero ?? run.hero;
    final hp = fighter?.hp ?? run.hp;
    final maxHp = fighter?.maxHp ?? run.maxHp;
    final life = maxHp > 0 ? (hp / maxHp).clamp(0.0, 1.0) : 0.0;
    final down = hp <= 0;
    final disconnected = fighter?.connected == false;
    final inDanger = !down && !disconnected && !awaitingFrame && life <= .25;
    final revivalIn = run.revivalTokenRemaining(fighter);
    final state = switch ((awaitingFrame, disconnected, down)) {
      (true, _, _) => 'Dati in attesa',
      (_, true, _) => 'Disconnesso',
      (_, _, true) when revivalIn > 0 => 'Rinascita tra ${revivalIn.ceil()} s',
      (_, _, true) when run.isGhost(fighter) => 'Fantasma',
      (_, _, true) => 'A terra',
      _ when inDanger => 'In pericolo',
      _ => null,
    };
    final conditions = fighter?.conditions ?? run.conditions;
    final tags = [
      for (final condition in LiteCondition.values)
        if (conditions.remaining(condition) > 0)
          switch (condition) {
            LiteCondition.avvelenato => 'Veleno',
            LiteCondition.ustione => 'Ustione',
            LiteCondition.corrosione => 'Corrosione',
            LiteCondition.rallentamentoGelido => 'Gelo',
            LiteCondition.congelamento => 'Congelato',
          },
    ];
    final shield = (fighter?.shield ?? run.shield).ceil();
    final ward = run.floorOculumWard(fighter).ceil();
    final recovery = run.openRoomsRemaining(fighter);
    final open = switch ((awaitingFrame || disconnected, down)) {
      (true, _) => 'Open —',
      (_, true) when run.canUseGhostBodyOpen(fighter) => 'Open pronta',
      (_, true) => 'Open —',
      _ when run.openProtects(fighter?.id ?? 0) => 'Open attiva',
      _ when recovery > 0 =>
        'Open · $recovery ${recovery == 1 ? 'stanza' : 'stanze'}',
      _ when (fighter?.oculum ?? run.oculum) < LiteRun.granSummonCost =>
        'Open · Poco Oculum',
      _
          when run.restHub ||
              run.shopOpen ||
              run.briganteTrapMoving(fighter?.id ?? 0) ||
              conditions.frozen ||
              run.banditRopes(fighter) > 0 ||
              (fighter?.clashDashing ?? run.clashDashing) =>
        'Open bloccata',
      _ => 'Open pronta',
    };
    final portraitSize = compact ? 26.0 : 34.0;
    final detailSize = compact ? 10.0 : 11.0;
    final statusColor = inDanger
        ? const Color(0xffffa7a4)
        : const Color(0xffe6c498);
    final details = [
      'Scudo $shield',
      if (ward > 0) 'Scudo Oculum $ward',
      open,
      ...tags,
    ];
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: [
        name,
        'Vita ${hp.ceil()}/${maxHp.ceil()}',
        ...details,
        if (state != null) state,
      ].join(', '),
      child: Card(
        color: const Color(0xf0211820),
        margin: const EdgeInsets.only(bottom: 3),
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: inDanger ? statusColor : const Color(0xff674f54),
          ),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          child: Row(
            children: [
              SizedBox.square(
                dimension: portraitSize,
                child: RepaintBoundary(
                  child: OculumLiteHeroPreview(
                    hero: hero,
                    weapon: fighter?.weapon ?? run.weapon,
                    appearance: appearance,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xfff2e7db),
                        fontSize: detailSize + 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    OculumLitePlayerLifeBar(
                      value: life,
                      seat: run.coopPlayerSeat(fighter),
                    ),
                    Text(
                      'Scudo $shield${ward > 0 ? ' +$ward' : ''} · $open',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xffe0c6b8),
                        fontSize: detailSize,
                      ),
                    ),
                    if (state != null || tags.isNotEmpty)
                      Text(
                        [if (state != null) state, ...tags].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: detailSize,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
