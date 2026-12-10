import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/oculum_lite_run.dart';
import '../services/oculum_rl_release.dart';

enum OculumRlReportRole {
  solo('Singolo'),
  host('Master'),
  guest('Ospite');

  const OculumRlReportRole(this.label);
  final String label;
}

/// Deliberately uses a small allowlist, never the save or session payload.
String oculumRlRunReport(
  LiteRun run, {
  required OculumRlReportRole role,
  LiteCoopFighter? fighter,
}) {
  final at = fighter?.position ?? run.position;
  final sector = run.floorSectorAt(at);
  final rooms = run.floorRooms;
  final room =
      rooms.where((entry) => entry.contains(at)).firstOrNull ??
      rooms.where((entry) => entry.sector == sector).firstOrNull;
  final chapter = run.secretFloor?.label ?? run.thirdEncounter?.label;
  final act = run.inSecretAct
      ? 'Segreto'
      : run.inThirdAct
      ? 'III'
      : run.inActTwo
      ? 'II'
      : 'I';
  final version = oculumRlVersion.isEmpty
      ? 'non dichiarata (sorgenti)'
      : oculumRlBuild.isEmpty
      ? oculumRlVersion
      : '$oculumRlVersion+$oculumRlBuild';
  final hero = role == OculumRlReportRole.guest
      ? fighter?.hero.name ?? 'non assegnato'
      : run.hero.name;
  final recentBlocks = <String>{
    for (final impact in run.combatImpacts.toList().reversed)
      if (impact.intangibility case final reason?)
        '${impact.enemyKind?.label ?? 'Nemico'} · ${reason.label}',
  }.take(4);
  return [
    'Oculum RL · dati partita',
    'Versione: $version',
    'Piattaforma: ${kIsWeb ? 'Web' : defaultTargetPlatform.name}',
    'Seed: ${run.seed}',
    'Atto: $act',
    'Piano: ${run.visibleCampaignFloor} (base ${run.stage})',
    'Stanza: ${room?.label ?? chapter ?? run.biome.label} [${run.inputArena}]',
    if (chapter != null && room != null && chapter != room.label)
      'Area: $chapter',
    'Difficoltà: ${run.difficulty.label}',
    'Personaggio: $hero',
    'Ruolo: ${role.label}',
    if (role != OculumRlReportRole.guest || fighter != null)
      'Posizione: ${at.x.toStringAsFixed(1)}, ${at.y.toStringAsFixed(1)}',
    if (recentBlocks.isNotEmpty) ...['Intangibilità recente', ...recentBlocks],
  ].join('\n');
}

class OculumRlCopyRunReport extends StatelessWidget {
  const OculumRlCopyRunReport({
    super.key,
    required this.run,
    required this.role,
    this.fighter,
  });

  final LiteRun run;
  final OculumRlReportRole role;
  final LiteCoopFighter? fighter;

  Future<void> _copy(BuildContext context) async {
    final text = oculumRlRunReport(run, role: role, fighter: fighter);
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(const SnackBar(content: Text('Dati partita copiati.')));
      }
    } on PlatformException {
      // Some browsers disallow clipboard writes. The text remains shareable.
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Dati partita'),
          content: SelectableText(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Chiudi'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => _copy(context),
    icon: const Icon(Icons.copy_outlined),
    label: const Text('Copia dati partita'),
  );
}
