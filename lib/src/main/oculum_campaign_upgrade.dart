part of '../../main.dart';

extension _CampaignUpgradeUI on _OculumHomePageState {
  // Use only read-only sources. _readSaveBlob may migrate old preferences.
  // Never look at an in-progress write. The full recovery flow reopens every
  // selected source and revalidates the content before importing it.
  Future<({List<OculumBackupSource> sources, bool incomplete})>
  _campaignSources({
    required SharedPreferences prefs,
    required bool Function() current,
    required bool latestOnly,
    String? folder,
  }) async {
    final key = _OculumHomePageState.saveKey;
    final sources = <OculumBackupSource>[];
    var incomplete = false;
    void add(String name, Future<String?> Function() load) {
      sources.add((
        name: name,
        read: () async => current() ? await load() : null,
      ));
    }

    for (final (i, slot) in [
      _verifiedSaveKey,
      _backupSaveKey1,
      _backupSaveKey2,
      _backupSaveKey3,
    ].indexed) {
      final label = i == 0
          ? t('Copia verificata', 'Verified copy')
          : 'Backup $i';
      add(label, () async {
        if (kIsWeb) return oculumWebSaveRead(slot);
        return _readSaveBlobFileOnly(slot, reportFailure: true);
      });
      if (prefs.get(slot) is String) {
        add(
          '$label · ${t('locale', 'local')}',
          () async => prefs.getString(slot),
        );
      }
    }
    if (!kIsWeb) {
      add(
        t('Copia precedente', 'Previous copy'),
        () => _readSaveBlobFileOnly(
          key,
          interruptedBackup: true,
          reportFailure: true,
        ),
      );
    }
    if (prefs.get(key) is String) {
      add(
        t('Vecchio salvataggio', 'Legacy save'),
        () async => prefs.getString(key),
      );
    }
    try {
      if (kIsWeb) {
        final slots = await oculumWebUpdateCopies('${key}_before_update_');
        for (final slot in latestOnly ? slots.take(1) : slots) {
          add(
            t('Prima di aggiornare', 'Before updating'),
            () => oculumWebSaveRead(slot),
          );
        }
      } else {
        final updates = await oculumUpdateBackups();
        sources.addAll(latestOnly ? updates.take(1) : updates);
      }
    } catch (_) {
      incomplete = true;
    }
    if (!latestOnly && current()) {
      if (oculumPrivateBackupOnly) {
        try {
          sources.addAll(await oculumPrivateBackups());
        } catch (_) {
          incomplete = true;
        }
      }
      if (oculumCanScanFolder && folder != null && current()) {
        try {
          sources.addAll(await oculumFolderBackups(folder));
        } catch (_) {
          incomplete = true;
        }
      }
    }
    return (sources: sources, incomplete: incomplete);
  }

  Future<void> _checkCampaignsAfterUpdate(
    _LocalCampaignScan session,
    SharedPreferences prefs, {
    String? version,
    List<OculumBackupSource>? testSources,
  }) async {
    final build = version ?? oculumVersionLogIdentity(oculumSourceCommit);
    final inventory = OculumCampaignUpgrade(prefs, session.owner);
    if (!inventory.due(build) || session.checking) return;
    final store = _sessions.store;
    bool active() =>
        mounted &&
        session.current &&
        identical(store, _sessions.store) &&
        datiCaricati &&
        !salvataggioBloccatoPerErrore &&
        !salvataggioInChiusura;
    if (!active()) return;
    session.checking = true;
    try {
      final copies = testSources == null
          ? await _campaignSources(
              prefs: prefs,
              current: active,
              latestOnly: true,
            )
          : (sources: testSources, incomplete: false);
      if (!active()) return;
      final checked = await inventory.check(
        build: build,
        current: () => campagneOculum,
        sources: copies.sources,
        active: active,
        incomplete: copies.incomplete,
        loadedRaw: ultimoRawSalvataggioConfermato,
      );
      if (checked.cancelled || !active()) return;
      if (session.checkedBuild != build) session.dismissed = false;
      session
        ..checkedBuild = build
        ..inventory = inventory
        ..possiblyMissing = checked.missing
        ..incomplete = checked.unreadable > 0;
      if (checked.missing > 0) session.offer = false;
      session.notify();
    } finally {
      session.checking = false;
    }
  }

  Future<void> _rememberConfirmedCampaigns(
    SharedPreferences prefs,
    _LocalCampaignScan session,
    List<Map> confirmed,
    Set<String> removed,
  ) async {
    if (!session.current ||
        oculumSmokeStorageActive ||
        oculumPerformanceHarness) {
      return;
    }
    try {
      final inventory =
          session.inventory ?? OculumCampaignUpgrade(prefs, session.owner);
      final saved = await inventory.recordConfirmed(
        confirmed,
        intentionallyDeleted: removed,
      );
      if (!saved || !session.current) return;
      session.removing.removeAll(removed);
      if (session.possiblyMissing > 0) session.notify();
    } catch (_) {
      // A failure to update small diagnostic metadata cannot invalidate the
      // already verified save. Settings will allow another local search.
      if (mounted && session.current) {
        session.incomplete = true;
        session.notify();
      }
    }
  }

  // This is a notice inside the sheet, never a modal above a turn, tutorial,
  // role picker or version log. A complete collection takes zero pixels.
  Widget _campaignUpdateFrame(Widget child) {
    final session = _localCampaigns;
    return Column(
      children: [
        ValueListenableBuilder<int>(
          valueListenable: session.changes,
          builder: (context, _, _) {
            if (!session.current ||
                session.possiblyMissing == 0 ||
                session.dismissed ||
                !datiCaricati ||
                salvataggioBloccatoPerErrore ||
                MediaQuery.sizeOf(context).height < 300 ||
                MediaQuery.viewInsetsOf(context).bottom > 0) {
              return const SizedBox.shrink();
            }
            final count = session.inventory?.remaining(campagneOculum) ?? 0;
            if (count == 0) return const SizedBox.shrink();
            return Material(
              color: const Color(0xFF152A32),
              child: Row(
                key: const ValueKey('campaign-update-notice'),
                children: [
                  Expanded(
                    child: TextButton.icon(
                      key: const ValueKey('campaign-update-review'),
                      icon: const Icon(Icons.folder_copy_outlined, size: 20),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFFDA92),
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () async {
                        await _showCampaignSearch();
                        if (!mounted || !session.current) return;
                        session.dismissed = true;
                        session.notify();
                      },
                      label: Text(
                        count == 1
                            ? t(
                                'Potrebbe mancare una campagna. Controlla le copie',
                                'One campaign may be missing. Review backups',
                              )
                            : t(
                                'Potrebbero mancare $count campagne. Controlla le copie',
                                '$count campaigns may be missing. Review backups',
                              ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: t('Più tardi', 'Later'),
                    color: Colors.white,
                    onPressed: () {
                      session.dismissed = true;
                      session.notify();
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            );
          },
        ),
        Expanded(child: child),
      ],
    );
  }
}
