part of '../../main.dart';

extension _CampaignReferenceReview on _OculumHomePageState {
  OculumCampaignReferences _campaignReferenceSummary() =>
      OculumCampaignReferences.check(
        activeId: activeCampaignId,
        campaigns: campagneOculum,
        currentSheets: schedePersonaggio,
        turnGroups: masterInitiativeGroups,
        selectedId: selectedMasterInitiativeGroupId,
        liveTokens: masterInitiativeTokens,
        folders: sheetSidebarFolders,
        placements: sheetSidebarPlacements,
        owner: OculumAuthService.instance.state.userId,
      );

  Widget _campaignReferenceNotice() {
    // Defer this read until the Campaigns or Saves section is actually built.
    return Builder(
      builder: (context) {
        final report = _campaignReferenceSummary();
        if (!report.hasWarnings) return const SizedBox.shrink();
        final lines = [
          if (report.otherCampaign > 0)
            t(
              'Pedine collegate ad altre campagne · ${report.otherCampaign}',
              'Tokens linked to other campaigns · ${report.otherCampaign}',
            ),
          if (report.notHere > 0)
            t(
              'Pedine senza scheda locale · ${report.notHere}',
              'Tokens without local sheets · ${report.notHere}',
            ),
          if (report.placements > 0)
            t(
              'Posizioni da verificare · ${report.placements}',
              'Placements to review · ${report.placements}',
            ),
          if (report.folders > 0)
            t(
              'Cartelle da verificare · ${report.folders}',
              'Folders to review · ${report.folders}',
            ),
        ];
        final title = t('Riferimenti da verificare', 'Links to review');
        const gold = Color(0xFFFFD391);
        return Container(
          key: const ValueKey('campaign-reference-review'),
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          decoration: BoxDecoration(
            color: const Color(0xFF211F20),
            border: Border.all(color: const Color(0xFF976D41)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.link_outlined, color: gold, size: 21),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: gold,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final line in lines)
                Text(
                  line,
                  style: const TextStyle(color: Color(0xFFF7E9DA), height: 1.4),
                ),
              TextButton.icon(
                key: const ValueKey('campaign-reference-details'),
                style: TextButton.styleFrom(foregroundColor: gold),
                onPressed: () => _explainCampaignReferences(context, title),
                icon: const Icon(Icons.info_outline, size: 18),
                label: Text(t('Controlla', 'Review')),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _explainCampaignReferences(
    BuildContext source,
    String title,
  ) async {
    final report = _campaignReferenceSummary();
    if (!report.hasWarnings) return;
    await showDialog<void>(
      context: source,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: SizedBox(
          width: 410,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(
                  'Il controllo confronta gli identificativi delle schede, anche quando i nomi coincidono. Non cambia né elimina nulla.',
                  'This check compares sheet IDs even when names match. It never changes or removes anything.',
                ),
              ),
              if (report.groups.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  t('Turnistica', 'Turn order'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  t(
                    'Una pedina può appartenere a un ospite o a un vecchio scontro. Controlla i gruppi prima di pubblicarli. Nel totale ogni pedina conta una volta.',
                    'A token may belong to a guest or an earlier fight. Check these groups before publishing. Each token counts once in the total.',
                  ),
                ),
                for (final g in report.groups)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text(
                      t(
                        'Gruppo ${g.number} · in altre campagne ${g.other} · senza scheda ${g.unknown}',
                        'Group ${g.number} · in other campaigns ${g.other} · no local sheet ${g.unknown}',
                      ),
                    ),
                  ),
              ],
              if (report.placements + report.folders > 0) ...[
                const SizedBox(height: 14),
                Text(
                  t('Cartelle delle schede', 'Sheet folders'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  t(
                    'Alcune posizioni non corrispondono più a una scheda o a una cartella della campagna. Le conserviamo anche se la scheda è stata spostata.',
                    'Some placements no longer match a sheet or folder in this campaign. They are kept even if a sheet was moved.',
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                t(
                  'Se manca una campagna, apri Impostazioni e scegli «Cerca campagne» nei salvataggi.',
                  'If a campaign is missing, open Settings and choose “Find campaigns” under Saves.',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Chiudi', 'Close')),
          ),
        ],
      ),
    );
  }
}
