part of '../../main.dart';

typedef _AbilityFinding = ({
  Object item,
  String field,
  String reason,
  String? original,
  String? proposal,
});

// Read the active editor only. Serializing a skill, materializing its forms or
// checking progression requirements can migrate or update the character.
extension _OculumLocalAbilityChecks on _OculumHomePageState {
  Object? get _abilityReviewScope {
    if (!mounted ||
        !datiCaricati ||
        oculusModActive ||
        schedaCorrente < 0 ||
        schedaCorrente >= schedePersonaggio.length) {
      return null;
    }
    final sheet = schedePersonaggio[schedaCorrente];
    final session = realtimeService;
    final auth = OculumAuthService.instance.state;
    final account = auth.userId;
    if (auth.isLoading ||
        OculumAuthService.instance.isSigningOut ||
        (auth.isAuthenticated && (account ?? '').isEmpty)) {
      return null;
    }
    final user = session?.isConnected == true
        ? session?.authenticatedUserId
        : account;
    const roles = {'player', 'master', 'coMaster'};
    final owner = '${sheet['sheetAssignmentOwnerUserId'] ?? ''}'.trim();
    if (sheetUsesOculusMod(sheet) ||
        '${sheet['realtimeSourceSheetTag'] ?? ''}'.trim().isNotEmpty ||
        '${sheet['sheetAssignmentReceipt'] ?? ''}'.endsWith(':master') ||
        (owner.isNotEmpty && owner != user) ||
        readBoolValue(sheet['realtimeSharedSheet']) ||
        readBoolValue(sheet['realtimeReadOnlyByMaster']) ||
        readBoolValue(sheet['realtimeRestrictedByMaster']) ||
        (readBoolValue(sheet[_oculumMasterOnlyDraft]) && !haPermessiMaster) ||
        (session?.isConnected == true &&
            ((user ?? '').isEmpty ||
                (auth.isAuthenticated && account != user) ||
                !roles.contains(session?.authenticatedRole)))) {
      return null;
    }
    return (
      _campaignTransitionToken,
      activeCampaignId,
      paginaCorrente,
      permissionScope,
      sheet,
      schedaCorrente,
      currentSheetScrollId(),
      account,
      auth.isGuest,
      auth.isAuthenticated,
      owner,
      modalitaMaster,
      haPermessiMaster,
      isMasterHost,
      sonoCoMaster,
      realtimeIsMasterRole,
      realtimeIsCoMasterRole,
      session,
      session?.isConnected,
      user,
      session?.authenticatedRole,
    );
  }

  String get _editorMemoryKey {
    final session = realtimeService;
    final auth = OculumAuthService.instance.state;
    return localReviewStorageKey([
      auth.isAuthenticated && !auth.isGuest ? 'profile' : 'guest',
      '${auth.isAuthenticated}',
      '${readBoolValue(schedePersonaggio[schedaCorrente][_oculumMasterOnlyDraft])}',
      auth.userId ?? '',
      if (session?.isConnected == true) ...[
        'connected',
        session?.authenticatedUserId ?? '',
        session?.authenticatedRole ?? '',
      ] else
        'local',
      activeCampaignId,
      permissionScope,
      currentSheetScrollId(),
      '$modalitaMaster',
      '$isMasterHost',
      '$sonoCoMaster',
      '$haPermessiMaster',
      '$realtimeIsMasterRole',
      '$realtimeIsCoMasterRole',
    ]);
  }

  // Never call ensureForms(), toJson() or requirement evaluators from review.
  // Legacy descriptions mirror the first form, possibly a locked one.
  List<LocalReviewSource> _editorSources(bool arts) {
    final result = <LocalReviewSource>[];
    void add(
      Object owner,
      String kind,
      String group,
      String label,
      String name,
      String description, {
      int? minimum,
      int? maximum,
      OculumAbilityCooldown? cooldown,
    }) {
      final value = description.trim();
      final safeText =
          value.isEmpty ||
              value == '???' ||
              value.startsWith('@') ||
              value.startsWith('=') ||
              value.runes.length > 1600
          ? ''
          : description;
      final safeName =
          name.length <= 120 &&
              RegExp(
                r"^[\p{L}\p{M}][\p{L}\p{M}\d'’ -]*$",
                unicode: true,
              ).hasMatch(name.trim()) &&
              !RegExp(r'\b\d+d\d+', caseSensitive: false).hasMatch(name)
          ? name
          : '';
      if (safeName.isEmpty && safeText.isEmpty) return;
      result.add((
        owner: owner,
        kind: kind,
        group: group,
        label: label,
        name: safeName,
        description: safeText,
        minimum: minimum != null && (minimum > 0 || (maximum ?? 0) > 0)
            ? minimum
            : null,
        maximum: maximum != null && maximum > 0 ? maximum : null,
        cooldown:
            cooldown != null && cooldown.unit == 'turni' && cooldown.amount > 0
            ? cooldown.amount
            : null,
      ));
    }

    if (arts) {
      for (final (i, art) in arti.indexed) {
        if (!art.sbloccata ||
            art.incorporata ||
            oculumIsMonsterWeakOpen(art) ||
            art.riteGrimoire != null) {
          continue;
        }
        final path = 'Art ${i + 1}';
        add(art, 'art', 'art', path, art.nome, art.descrizione);
        for (final (j, skill) in art.skills.indexed) {
          final level = skill.livello;
          if (level < 1 ||
              level > artMaxLevel(art) ||
              level > skill.unlockRequirementsPerLevel.length ||
              skill.unlockRequirementsPerLevel[level - 1].isNotEmpty) {
            continue;
          }
          final paid = effectiveArtCostResource(art, skill, level) == 'oculum';
          add(
            skill,
            'skill',
            'art.$i',
            '$path · Skill ${j + 1} · ${artLevelRoman(level)}',
            skill.nome,
            skill.testoEvoluzione(level),
            minimum: paid ? skill.oculumMinimoPerLivello(level) : null,
            maximum: paid ? skill.oculumMassimoPerLivello(level) : null,
            cooldown: level <= skill.cooldownPerLivello.length
                ? skill.cooldownPerLivello[level - 1]
                : null,
          );
        }
      }
    } else {
      for (final (i, skill) in skills.indexed) {
        final path = 'Skill ${i + 1}';
        add(
          skill,
          'skill',
          'skill',
          path,
          skill.nome,
          skill.forme.isEmpty ? skill.descrizione : '',
        );
        for (final (j, form) in skill.forme.indexed) {
          if (form.unlockRequirements.isNotEmpty) continue;
          final cost = form.costoStrutturato;
          final paid = cost == null || cost.resource == 'oculum';
          add(
            form,
            'skill',
            'skill.$i',
            "$path · ${t('Forma', 'Form')} ${j + 1}",
            form.nome,
            form.descrizione,
            minimum: paid ? form.oculumMinimoUtilizzabile : null,
            maximum: paid ? form.oculumMassimoUtilizzabile : null,
            cooldown: form.cooldownStrutturato,
          );
        }
      }
    }
    return result;
  }

  List<_AbilityFinding> _localAbilityChecks({required bool arts}) {
    final findings = <_AbilityFinding>[];
    void warn(
      Object item,
      String field,
      String reason, {
      String? original,
      String? proposal,
    }) {
      findings.add((
        item: item,
        field: field,
        reason: reason,
        original: original,
        proposal: proposal,
      ));
    }

    // Only ordinary single-line labels qualify for a proposed spelling.
    // No command, formula, description or number gets rewritten.
    final label = RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿĀ-ž0-9'’ -]+$");
    final plain = RegExp(
      r"^[A-Za-zÀ-ÖØ-öø-ÿĀ-ž]+(?:[-’' ][A-Za-zÀ-ÖØ-öø-ÿĀ-ž]+)*$",
    );
    final collisions = <String>{};
    final spaces = RegExp(' +');
    String withName(String field, String raw) {
      final title = raw.trim();
      return title.isNotEmpty && title.length <= 60 && label.hasMatch(title)
          ? '$field · $title'
          : field;
    }

    void name(Map<String, String> seen, Object item, String field, String raw) {
      if (raw.length > 120 || !label.hasMatch(raw)) return;
      final clean = raw.replaceAll(spaces, ' ').trim();
      if (clean.isEmpty) return;
      final key = clean.toLowerCase();
      final previous = seen[key];
      if (previous != null) {
        collisions.add(previous);
        final reason = t('compare anche in', 'also appears in');
        final check = t(
          'Verifica se è voluto.',
          'Check whether this is intentional.',
        );
        warn(item, field, '«$clean» $reason $previous. $check');
        return;
      }
      seen[key] = field;
      if (clean != raw && plain.hasMatch(clean)) {
        warn(
          item,
          field,
          t('Spazi superflui nel nome.', 'Extra spaces in the name.'),
          original: raw,
          proposal: clean,
        );
      }
    }

    void limits(Object item, String field, int minimum, int maximum) {
      // A zero maximum can mean that the upper bound is unspecified.
      if (maximum > 0 && minimum > maximum) {
        warn(
          item,
          field,
          t(
            'Il costo minimo ($minimum) supera il massimo ($maximum).',
            'The minimum cost ($minimum) exceeds the maximum ($maximum).',
          ),
        );
      }
    }

    bool validCost(Object item, String location, OculumSkillCost? cost) {
      if (cost == null || cost.isValid(subtraits: hiddenEyeStats)) return true;
      warn(
        item,
        location,
        t(
          'Controlla le risorse del costo, i doppioni e gli intervalli.',
          'Check the cost resources, duplicates and ranges.',
        ),
      );
      return false;
    }

    void cooldown(
      Object item,
      String field,
      OculumAbilityCooldown? value, [
      String text = '',
    ]) {
      if (value == null) return;
      final initial = value.initialRemaining;
      if (value.amount < 0 ||
          (!value.startsReady &&
              initial != null &&
              (initial < 0 || initial > value.amount))) {
        warn(
          item,
          field,
          t(
            'Verifica la durata della ricarica e l’attesa iniziale.',
            'Check the cooldown and its initial delay.',
          ),
        );
        return;
      }
      if (value.unit != 'turni' || value.amount <= 0) return;
      final match = RegExp(
        r'^(\d+) (?:turno|turni|turn|turns)$',
      ).firstMatch(text.trim().toLowerCase());
      final turns = int.tryParse(match?.group(1) ?? '');
      if (turns != null && turns != value.amount) {
        warn(
          item,
          field,
          t(
            'Il testo indica $turns turni di ricarica, il campo strutturato ${value.amount}.',
            'The text says $turns cooldown turns and the structured field says ${value.amount}.',
          ),
        );
      }
    }

    final names = <String, String>{};
    if (arts) {
      for (final (index, art) in arti.indexed) {
        if (!art.sbloccata || art.incorporata || oculumIsMonsterWeakOpen(art)) {
          continue;
        }
        final path = withName('Art ${index + 1}', art.nome);
        name(names, art, path, art.nome);
        final skillNames = <String, String>{};
        final maxLevel = artMaxLevel(art);
        for (final (position, skill) in art.skills.indexed) {
          final field = withName('$path · Skill ${position + 1}', skill.nome);
          name(skillNames, skill, field, skill.nome);
          for (var i = 0; i < maxLevel; i++) {
            if (i >= skill.unlockRequirementsPerLevel.length ||
                skill.unlockRequirementsPerLevel[i].isNotEmpty) {
              continue;
            }
            final level = i + 1;
            final location = '$field · ${artLevelRoman(level)}';
            final resource = effectiveArtCostResource(art, skill, level);
            // The editor only shows additional costs for the selected level.
            if (level == skill.livello.clamp(1, maxLevel) &&
                i < skill.additionalCostsPerLevel.length &&
                skill.additionalCostsPerLevel[i].isNotEmpty) {
              validCost(
                skill,
                location,
                OculumSkillCost(
                  resource: resource,
                  additionalCosts: skill.additionalCostsPerLevel[i],
                ),
              );
            }
            if (resource != 'nessuna') {
              limits(
                skill,
                location,
                skill.oculumMinimoPerLivello(level),
                skill.oculumMassimoPerLivello(level),
              );
            }
            if (i < skill.cooldownPerLivello.length) {
              cooldown(skill, location, skill.cooldownPerLivello[i]);
            }
          }
        }
      }
    } else {
      for (final (index, skill) in skills.indexed) {
        final field = withName('Skill ${index + 1}', skill.nome);
        name(names, skill, field, skill.nome);
        final formNames = <String, String>{};
        for (final (position, form) in skill.forme.indexed) {
          if (form.unlockRequirements.isNotEmpty) continue;
          final location = '$field · ${t("Forma", "Form")} ${position + 1}';
          name(formNames, form, location, form.nome);
          final cost = form.costoStrutturato;
          if (validCost(form, location, cost) && cost?.resource != 'nessuna') {
            limits(
              form,
              location,
              form.oculumMinimoUtilizzabile,
              form.oculumMassimoUtilizzabile,
            );
          }
          cooldown(form, location, form.cooldownStrutturato, form.cooldown);
        }
      }
    }
    // A proposed name must not collide with another visible name.
    findings.removeWhere(
      (finding) =>
          finding.proposal != null && collisions.contains(finding.field),
    );
    return findings;
  }
}

class _LocalAbilityReview extends StatefulWidget {
  const _LocalAbilityReview({required this.home, required this.arts});
  final _OculumHomePageState home;
  final bool arts;

  @override
  State<_LocalAbilityReview> createState() => _LocalAbilityReviewState();
}

class _LocalAbilityReviewState extends State<_LocalAbilityReview> {
  Object? _opened;
  int _shown = 5;

  Future<void> _copy(Object scope, _AbilityFinding item) async {
    if (!mounted) return;
    final home = widget.home;
    final t = home.t;
    final messenger = ScaffoldMessenger.of(context);
    if (_opened != scope ||
        home._abilityReviewScope != scope ||
        !home._localAbilityChecks(arts: widget.arts).contains(item)) {
      setState(() => _opened = null);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Scheda cambiata. Riapri la revisione.',
              'Sheet changed. Open the review again.',
            ),
          ),
        ),
      );
      return;
    }
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: item.proposal!));
      message = t(
        'Nome copiato. Puoi incollarlo nell’editor.',
        'Name copied. You can paste it in the editor.',
      );
    } catch (error) {
      if (error is! PlatformException && error is! MissingPluginException) {
        rethrow;
      }
      message = t(
        'Copia non disponibile. Trascrivi la proposta nell’editor.',
        'Copy unavailable. Enter the suggestion in the editor.',
      );
    }
    if (mounted && scope == home._abilityReviewScope) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final t = home.t;
    return ListenableBuilder(
      listenable: Listenable.merge([
        home.activeSheetSummaryRevision,
        home._abilityReviewSheetRevision,
        home.onlinePermissionRevision,
        home.gameModRevision,
        OculumAuthService.instance.stateNotifier,
      ]),
      builder: (context, _) {
        final scope = home._abilityReviewScope;
        // Once revoked, coming back requires an explicit new review.
        if (scope != _opened) _opened = null;
        if (scope == null) return const SizedBox.shrink();
        final open = _opened == scope;
        final findings = open
            ? home._localAbilityChecks(arts: widget.arts)
            : const <_AbilityFinding>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton.icon(
              onPressed: () => setState(() {
                _opened = open || home._abilityReviewScope != scope
                    ? null
                    : scope;
                _shown = 5;
              }),
              icon: Icon(
                open ? Icons.expand_less : Icons.fact_check_outlined,
                size: 18,
              ),
              label: Text(
                open
                    ? t('Chiudi revisione', 'Close review')
                    : t('Revisione', 'Review'),
              ),
            ),
            if (open)
              home.gothicPanel(
                borderColor: home.tertiaryColor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t('Controlli locali', 'Local checks'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t(
                        'Nomi, costi e ricariche della scheda. Le forme con requisiti sono escluse. Le modifiche si fanno solo nell’editor.',
                        'Names, costs and cooldowns on this sheet. Forms with requirements are skipped. Only the editor changes the sheet.',
                      ),
                    ),
                    LocalEditorPanel(
                      english: home.linguaInglese,
                      storageKey: home._editorMemoryKey,
                      authorized: () =>
                          mounted &&
                          scope == _opened &&
                          home._abilityReviewScope == scope,
                      sources: () => home._editorSources(widget.arts),
                    ),
                    if (findings.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          t(
                            'Nessuna anomalia rilevata nei campi controllati.',
                            'No issues found in the fields checked.',
                          ),
                        ),
                      ),
                    for (final item in findings.take(_shown)) ...[
                      const Divider(height: 24),
                      Text(
                        item.field,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(item.reason),
                      if (item.proposal != null) ...[
                        const SizedBox(height: 8),
                        Text(t('Originale', 'Original')),
                        Text('«${item.original}»'),
                        const SizedBox(height: 6),
                        Text(t('Proposta', 'Suggestion')),
                        Text(
                          '«${item.proposal}»',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _copy(scope, item),
                            icon: const Icon(Icons.copy, size: 17),
                            label: Text(t('Copia proposta', 'Copy suggestion')),
                          ),
                        ),
                      ],
                    ],
                    if (findings.length > _shown)
                      TextButton(
                        onPressed: () => setState(() => _shown += 5),
                        child: Text(
                          t('Mostra altri controlli', 'Show more checks'),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
