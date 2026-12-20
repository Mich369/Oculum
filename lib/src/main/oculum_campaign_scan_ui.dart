part of '../../main.dart';

final _campaignScanState = Expando<_LocalCampaignScan>();

class _LocalCampaignScan {
  final owner = OculumAuthService.instance.state.userId;
  final index = OculumCampaignScan();
  DialogRoute<void>? search;
  DialogRoute<bool>? confirmation;
  bool open = false;
  bool expired = false;
  bool get current =>
      !expired && OculumAuthService.instance.state.userId == owner;

  void expire() {
    if (expired) return;
    expired = true;
    generation++;
    index.cancel();
    // A restore can invalidate the store without changing the user. Revoke
    // the callbacks now and remove only this session's two routes outside
    // the current build/navigation pass.
    if (open) {
      final routes = <Route<dynamic>?>[confirmation, search];
      scheduleMicrotask(() {
        for (final route in routes) {
          if (route != null && route.isActive) {
            route.navigator?.removeRoute(route);
          }
        }
      });
    }
  }

  final changes = ValueNotifier<int>(0);
  bool started = false;
  bool checking = false;
  bool incomplete = false;
  bool dismissed = false;
  String? checkedBuild;
  OculumCampaignUpgrade? inventory;
  int possiblyMissing = 0;
  final removing = <String>{};
  bool offer = false;
  bool folderUnavailable = false;
  bool listing = false;
  bool scanned = false;
  bool importing = false;
  int generation = 0;
  void notify() => changes.value++;
}

extension _CampaignScanUI on _OculumHomePageState {
  _LocalCampaignScan get _localCampaigns {
    final session = _campaignScanState[this];
    if (session != null && session.current) return session;
    session?.expire();
    return _campaignScanState[this] = _LocalCampaignScan();
  }

  void _campaignSearchAccountChanged() {
    final session = _campaignScanState[this];
    if (session == null ||
        session.owner == OculumAuthService.instance.state.userId) {
      return;
    }
    // Expire synchronously, including A → B → A before the next frame.
    session.expire();
    // Returning to the same account must not revive a queued directory edit.
    for (final timer
        in _campaignDirectoryRenameTimers[this]?.values ?? const <Timer>[]) {
      timer.cancel();
    }
    _campaignDirectoryRenameTimers[this] = null;
    final next = _localCampaigns;
    scheduleMicrotask(() {
      if (!mounted || !next.current || salvataggioInChiusura) return;
      updateOculumHomeUi(() {});
      if (datiCaricati && !salvataggioBloccatoPerErrore) {
        _startLocalSearch(fresh: false);
      }
    });
  }

  void _startLocalSearch({required bool fresh}) {
    if (oculumSmokeStorageActive ||
        oculumPerformanceHarness ||
        _localCampaigns.started) {
      return;
    }
    final session = _localCampaigns..started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        final storage = await _prefs();
        final prefs = OculumScanPreferences(storage);
        if (!mounted || !session.current) return;
        await _checkCampaignsAfterUpdate(session, storage);
        if (!mounted || !session.current) return;
        if (fresh &&
            session.possiblyMissing == 0 &&
            !tutorialCompletato &&
            await prefs.claimOffer()) {
          if (!mounted || !session.current) return;
          session.offer = true;
          session.notify();
        }
        if (prefs.autoRefresh && datiCaricati) {
          await _refreshDeviceCampaigns(prefs);
        }
      } catch (_) {
        // An unavailable preference store must never block the first sheet.
      }
    });
  }

  /// Read the confirmed backup slots, never an in-flight write. Reading via
  /// _readSaveBlob would also migrate legacy preferences onto disk.
  Future<void> _refreshDeviceCampaigns(OculumScanPreferences options) async {
    final session = _localCampaigns;
    final run = ++session.generation;
    session.index.cancel();
    session.listing = true;
    session.notify();
    bool current() => mounted && session.current && session.generation == run;
    try {
      final prefs = await _prefs();
      if (!current()) return;
      final data = await _campaignSources(
        prefs: prefs,
        current: current,
        latestOnly: false,
        folder: options.folder,
      );
      if (!current()) return;
      session.folderUnavailable = data.incomplete;
      session.listing = false;
      final scan = session.index.scan(data.sources);
      session.notify();
      await scan;
      if (!current()) return;
      session.scanned = true;
    } catch (_) {
      if (current()) session.folderUnavailable = true;
    } finally {
      if (current()) {
        session.listing = false;
        session.notify();
      }
    }
  }

  List<OculumFoundCampaign> get _newCampaigns => _localCampaigns.index.missing([
    activeCampaignId,
    for (final campaign in campagneOculum) '${campaign['id']}',
  ]);

  Widget _campaignSearchOffer() {
    final session = _localCampaigns;
    return ValueListenableBuilder<int>(
      valueListenable: session.changes,
      builder: (context, _, _) {
        if (!session.offer) return const SizedBox.shrink();
        return ListTile(
          key: const ValueKey('campaign-search-offer'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.folder_open_outlined, color: tertiaryColor),
          title: Text(t('Hai già giocato a Oculum?', 'Played Oculum before?')),
          subtitle: Text(
            t(
              'Cerca campagne su questo dispositivo',
              'Find campaigns on this device',
            ),
          ),
          onTap: () {
            session.offer = false;
            session.notify();
            _showCampaignSearch();
          },
          trailing: IconButton(
            tooltip: t('Non ora', 'Not now'),
            onPressed: () {
              session.offer = false;
              session.notify();
            },
            icon: const Icon(Icons.close),
          ),
        );
      },
    );
  }

  Widget _campaignSearchButton() => ValueListenableBuilder<int>(
    valueListenable: _localCampaigns.changes,
    builder: (context, _, _) {
      final count = _newCampaigns.length;
      return OutlinedButton.icon(
        key: const ValueKey('campaign-search'),
        onPressed: _showCampaignSearch,
        icon: const Icon(Icons.folder_open),
        label: Text(
          t('Cerca campagne', 'Find campaigns') +
              (count > 0 ? ' · $count' : ''),
        ),
      );
    },
  );

  Future<bool> _recoverFromDevice(OculumFoundCampaign item) async {
    final session = _localCampaigns;
    final generation = session.generation;
    bool safe() =>
        mounted &&
        datiCaricati &&
        !salvataggioBloccatoPerErrore &&
        !salvataggioInChiusura &&
        session.current &&
        session.open &&
        session.generation == generation &&
        activeCampaignId != item.meta.id &&
        !campagneOculum.any((c) => '${c['id']}' == item.meta.id);
    if (session.importing || !safe()) return false;
    session.importing = true;
    try {
      final original = await item.readVerified();
      if (original == null || !safe()) return false;
      final copy = _recoveredCampaignCopy(
        original,
        id: item.meta.id,
        name: item.meta.title,
      );
      if (copy['occhiCaduti'] is List) {
        copy['occhiCaduti'] = oculumFallenEyesMergeForCampaignLoad(
          campaignEyes: copy['occhiCaduti'],
          activeEyes: null,
        );
      }
      // A file cannot grant a room, publish an encounter or claim an account.
      _markRecoveredInitiativePrivate(copy);
      updateOculumHomeUi(() => campagneOculum.add(copy));
      var confirmed = false;
      try {
        await salvaDatiSoloLocale();
        final raw = ultimoRawSalvataggioConfermato;
        if (raw != null && !salvataggioBloccatoPerErrore) {
          final data = await _decodeOculumJsonMap(raw);
          final records = data['campaigns'];
          confirmed =
              records is List &&
              records.whereType<Map>().any(
                (record) => record['id'] == item.meta.id,
              );
        }
      } finally {
        if (!confirmed && mounted && activeCampaignId != item.meta.id) {
          updateOculumHomeUi(() => campagneOculum.remove(copy));
        }
      }
      return confirmed;
    } finally {
      session.importing = false;
      session.notify();
    }
  }

  Future<void> _showCampaignSearch() async {
    final session = _localCampaigns;
    if (session.open || session.importing) return;
    session.open = true;
    try {
      final prefs = OculumScanPreferences(await _prefs());
      if (!mounted || !session.current) return;
      if (!session.scanned && !session.listing && !session.index.running) {
        unawaited(_refreshDeviceCampaigns(prefs));
      }
      final route = DialogRoute<void>(
        context: context,
        builder: (page) => _CampaignSearchDialog(
          session: session,
          prefs: prefs,
          translate: (it, en) => t(it, en),
          refresh: () => _refreshDeviceCampaigns(prefs),
          found: () => _newCampaigns,
          recover: _recoverFromDevice,
        ),
      );
      session.search = route;
      await Navigator.of(context, rootNavigator: true).push(route);
    } catch (_) {
      if (mounted && session.current) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Memoria locale non disponibile.',
                'Local storage unavailable.',
              ),
            ),
          ),
        );
      }
    } finally {
      session.search = null;
      session.open = false;
    }
  }
}

class _CampaignSearchDialog extends StatefulWidget {
  const _CampaignSearchDialog({
    required this.session,
    required this.prefs,
    required this.translate,
    required this.refresh,
    required this.found,
    required this.recover,
  });
  final _LocalCampaignScan session;
  final OculumScanPreferences prefs;
  final String Function(String, String) translate;
  final Future<void> Function() refresh;
  final List<OculumFoundCampaign> Function() found;
  final Future<bool> Function(OculumFoundCampaign) recover;
  @override
  State<_CampaignSearchDialog> createState() => _CampaignSearchDialogState();
}

class _CampaignSearchDialogState extends State<_CampaignSearchDialog> {
  bool working = false;
  String? notice;
  Future<void> _act(Future<void> Function() run) async {
    if (working || !widget.session.current) return;
    setState(() {
      working = true;
      notice = null;
    });
    try {
      await run();
    } catch (_) {
      if (!mounted || !widget.session.current) return;
      notice = widget.translate(
        'Accesso non riuscito. Riprova scegliendo un file JSON valido.',
        'Could not open the backup. Choose a valid JSON file and try again.',
      );
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> _pickFiles() async {
    final files = await oculumSelectBackups();
    if (files.isEmpty || !mounted || !widget.session.current) return;
    final session = widget.session;
    await session.index.scan(files, append: true);
    if (mounted && session.current) session.notify();
  }

  Future<void> _chooseFolder() async {
    final path = await oculumSelectBackupFolder();
    if (path == null || !mounted || !widget.session.current) return;
    final canonical = await Directory(path).resolveSymbolicLinks();
    if (!mounted || !widget.session.current) return;
    if (!await widget.prefs.setFolder(canonical)) throw StateError('folder');
    if (mounted && widget.session.current) await widget.refresh();
  }

  Future<void> _confirm(OculumFoundCampaign item) async {
    final t = widget.translate;
    final session = widget.session;
    late final DialogRoute<bool> route;
    void finish(bool confirmed) {
      // A repeated gesture must never pop the list underneath the prompt.
      if (session.current && route.isCurrent) route.navigator?.pop(confirmed);
    }

    route = DialogRoute<bool>(
      context: context,
      builder: (popup) => AlertDialog(
        scrollable: true,
        title: Text(t('Aggiungere la campagna?', 'Add campaign?')),
        content: Text(
          [
            item.meta.title,
            item.source.name,
            t(
              'La campagna attiva resterà aperta. Nessuna scheda verrà sostituita.',
              'Your active campaign will stay open. No sheets will be replaced.',
            ),
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => finish(false),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            key: const ValueKey('confirm-campaign-copy'),
            onPressed: () => finish(true),
            child: Text(t('Aggiungi', 'Add')),
          ),
        ],
      ),
    );
    session.confirmation = route;
    final ok = await Navigator.of(context, rootNavigator: true).push(route);
    session.confirmation = null;
    if (ok != true || !mounted || !session.current) return;
    final done = await widget.recover(item);
    notice = done
        ? t(
            'Campagna salvata. Puoi aprirla da Campagne.',
            'Campaign saved. You can open it in Campaigns.',
          )
        : t(
            'Copia non confermata. Aggiorna la ricerca e controlla i salvataggi.',
            'Copy not confirmed. Refresh the list and check your saves.',
          );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.translate;
    return Dialog(
      insetPadding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 580),
        child: ValueListenableBuilder<int>(
          valueListenable: widget.session.changes,
          builder: (context, _, _) {
            final index = widget.session.index;
            final busy =
                working ||
                index.running ||
                widget.session.listing ||
                widget.session.importing;
            final results = widget.found();
            return Column(
              children: [
                ListTile(
                  title: Text(
                    t('Campagne sul dispositivo', 'Campaigns on device'),
                  ),
                  trailing: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: t('Chiudi', 'Close'),
                    icon: const Icon(Icons.close),
                  ),
                ),
                if (busy) const LinearProgressIndicator(),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    itemCount: results.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              t(
                                'Controlla i backup locali o scegli file JSON. Mostra solo le campagne assenti, una volta per ID.',
                                'Check local backups or choose JSON files. Only missing campaigns are shown, once per ID.',
                              ),
                            ),
                            if (widget.session.incomplete)
                              Text(
                                t(
                                  'Il controllo dopo l’aggiornamento non ha potuto leggere tutte le copie. Puoi scegliere un altro file.',
                                  'Some copies could not be checked after the update. You can choose another file.',
                                ),
                              ),
                            SwitchListTile(
                              key: const ValueKey('campaign-scan-refresh'),
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                t(
                                  'Aggiorna a ogni avvio',
                                  'Refresh at startup',
                                ),
                              ),
                              subtitle: Text(
                                t(
                                  'A ogni aggiornamento Oculum controlla le copie interne. Attiva qui anche la ricerca a ogni avvio nella cartella autorizzata. Scegli tu cosa recuperare.',
                                  'Every update checks internal copies. Enable a scan of the selected folder at every launch too. You choose what to recover.',
                                ),
                              ),
                              value: widget.prefs.autoRefresh,
                              onChanged: busy
                                  ? null
                                  : (value) => _act(() async {
                                      if (!await widget.prefs.setRefresh(
                                        value,
                                      )) {
                                        throw StateError('refresh');
                                      }
                                    }),
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                FilledButton.icon(
                                  key: const ValueKey('campaign-pick-json'),
                                  onPressed: busy
                                      ? null
                                      : () => _act(_pickFiles),
                                  icon: const Icon(Icons.file_open_outlined),
                                  label: Text(t('Scegli file', 'Choose files')),
                                ),
                                OutlinedButton.icon(
                                  key: const ValueKey('campaign-refresh-now'),
                                  onPressed: busy
                                      ? null
                                      : () => _act(widget.refresh),
                                  icon: const Icon(Icons.refresh),
                                  label: Text(t('Cerca di nuovo', 'Rescan')),
                                ),
                                if (oculumCanScanFolder)
                                  OutlinedButton.icon(
                                    onPressed: busy
                                        ? null
                                        : () => _act(_chooseFolder),
                                    icon: const Icon(
                                      Icons.create_new_folder_outlined,
                                    ),
                                    label: Text(
                                      t('Scegli cartella', 'Choose folder'),
                                    ),
                                  ),
                              ],
                            ),
                            if (oculumCanScanFolder)
                              Text(
                                t(
                                  'Solo backup esportati o creati dagli aggiornamenti di Oculum nella cartella scelta. Sottocartelle escluse.',
                                  'Only Oculum exports and update backups in the chosen folder. No subfolders.',
                                ),
                              ),
                            if (widget.prefs.folder != null)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  widget.prefs.folder!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  tooltip: t(
                                    'Dimentica cartella',
                                    'Forget folder',
                                  ),
                                  onPressed: busy
                                      ? null
                                      : () => _act(() async {
                                          if (!await widget.prefs.setFolder(
                                            null,
                                          )) {
                                            throw StateError('forget');
                                          }
                                          if (mounted &&
                                              widget.session.current) {
                                            await widget.refresh();
                                          }
                                        }),
                                  icon: const Icon(Icons.folder_off_outlined),
                                ),
                              ),
                            if (widget.session.folderUnavailable)
                              Text(
                                t(
                                  'Cartella non accessibile. Selezionala di nuovo.',
                                  'Folder unavailable. Choose it again.',
                                ),
                              ),
                            if (index.invalid > 0)
                              Text(
                                '${t("Backup non leggibili o non riconosciuti", "Unreadable or unrecognized backups")} · ${index.invalid}',
                              ),
                            if (notice != null)
                              Semantics(liveRegion: true, child: Text(notice!)),
                            const Divider(),
                            if (!busy && results.isEmpty)
                              Text(
                                t(
                                  'Nessuna nuova campagna trovata.',
                                  'No new campaigns found.',
                                ),
                              ),
                          ],
                        );
                      }
                      final item = results[i - 1];
                      final sheets = item.meta.sheets == 1
                          ? t('1 scheda', '1 sheet')
                          : '${item.meta.sheets} ${t('schede', 'sheets')}';
                      return ListTile(
                        key: ValueKey('campaign-found-${item.meta.id}'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          item.meta.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('$sheets · ${item.source.name}'),
                        trailing: const Icon(Icons.add_circle_outline),
                        onTap: busy ? null : () => _act(() => _confirm(item)),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
