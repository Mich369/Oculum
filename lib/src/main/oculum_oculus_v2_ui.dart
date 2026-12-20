part of '../../main.dart';

// La provenienza è locale al profilo, non viaggia in backup, assegnazioni o
// presenza. Non è un ruolo: ogni operazione ricontrolla il Master attuale.
final _oc2Preferences = Expando<SharedPreferences>();
final _oc2OriginWrite = Expando<Future<void>>();

extension _OculusV2Home on _OculumHomePageState {
  String get _oculusOriginKey {
    final account = OculumAuthService.instance.state.userId;
    final generation = extraTopLevelSaveFields[_progressGenerationKey];
    return oculumProfiledStorageKey(
      'oculus.origin.${jsonEncode([account, activeCampaignId, generation])}',
    );
  }

  bool get _oculusLocalHost {
    final auth = OculumAuthService.instance.state;
    return mounted &&
        oculumStartupRole == OculumStartupRole.master &&
        activeCampaignId.isNotEmpty &&
        !_hasCampaignRoom &&
        !isConnectedToMaster &&
        !sonoCoMaster &&
        !realtimeMasterBlockedByPresence &&
        !auth.isLoading &&
        auth.provider != 'anonymous' &&
        (auth.isGuest && !auth.isAuthenticated && auth.userId == null ||
            !auth.isGuest &&
                auth.isAuthenticated &&
                auth.userId?.isNotEmpty == true);
  }

  // Solo alla nascita di una campagna vuota in locale, mai al caricamento,
  // al cambio di ruolo o al ricevimento di una campagna già esistente.
  void _registerOculusOrigin({required bool master}) {
    if (!_oculusLocalHost || !master && datiCaricati) return;
    final key = _oculusOriginKey;
    _oc2OriginWrite[this] = _saveOculusOrigin(key);
  }

  Future<void> _saveOculusOrigin(String key) async {
    try {
      final prefs = await _prefs();
      if (!mounted || !_oculusLocalHost || _oculusOriginKey != key) return;
      await prefs.setBool(key, true);
      _oc2Preferences[this] = prefs;
    } catch (_) {
      // L'indisponibilità delle preferenze non blocca le schede libere.
    }
  }

  Future<void> _loadOculusOrigin() async {
    if (!_oculusLocalHost ||
        !modalitaMaster ||
        _oc2Preferences[this]?.get(_oculusOriginKey) == true) {
      return;
    }
    try {
      await _oc2OriginWrite[this];
      _oc2Preferences[this] = await _prefs();
    } catch (_) {
      _oc2Preferences[this] = null;
    }
  }

  bool get _oculusMaster {
    if (!mounted ||
        !datiCaricati ||
        salvataggioBloccatoPerErrore ||
        activeCampaignId.isEmpty ||
        !modalitaMaster ||
        oculumStartupRole != OculumStartupRole.master ||
        sonoCoMaster ||
        realtimeIsCoMasterRole ||
        realtimeMasterBlockedByPresence) {
      return false;
    }
    final auth = OculumAuthService.instance.state;
    final owner = _campaignDirectoryOwner[this];
    if (auth.isLoading ||
        auth.provider == 'anonymous' ||
        owner != null &&
            (owner != auth.userId || auth.isGuest || !auth.isAuthenticated)) {
      return false;
    }
    if (_hasCampaignRoom) {
      final service = realtimeService;
      return service != null &&
          realtimeAuthenticatedMaster &&
          realtimeIsMasterRole &&
          !realtimeUsesSameAccountMaster &&
          !auth.isGuest &&
          auth.isAuthenticated &&
          auth.userId?.isNotEmpty == true &&
          service.authenticatedUserId == auth.userId &&
          service.roomSessionId.isNotEmpty &&
          service.normalizedRoomId.isNotEmpty;
    }
    if (!_oculusLocalHost) return false;
    if (owner != null) return campaignDirectoryAccountId == owner;
    return _oc2Preferences[this]?.get(_oculusOriginKey) == true;
  }

  Object get _oculusScope {
    final auth = OculumAuthService.instance.state;
    final service = realtimeService;
    return (
      _campaignTransitionToken,
      activeCampaignId,
      permissionScope,
      auth.userId,
      auth.isGuest,
      auth.isLoading,
      _hasCampaignRoom,
      realtimeMasterBlockedByPresence,
      auth.isAuthenticated,
      auth.provider,
      service,
      service?.roomSessionId,
      service?.authenticatedUserId,
      service?.authenticatedRole,
      service?.isConnected,
      realtimeSameAccountMasterSession,
      modalitaMaster,
      sonoCoMaster,
      oculumStartupRole,
      _campaignDirectoryOwner[this],
      currentSheetScrollId(),
      activeGameMod,
      _oculusLocal,
    );
  }

  bool get _oculusLocal {
    if (!_stat35CanEdit) return false;
    final sheet = schedePersonaggio[schedaCorrente];
    if (readBoolValue(sheet['realtimeSharedSheet'])) return false;
    final target = _oc2Text(sheet['sheetAssignmentOwnerUserId']);
    return target.isEmpty || target == OculumAuthService.instance.state.userId;
  }

  bool _oculusAssignable(int index) {
    final sheet = schedePersonaggio[index];
    if (readBoolValue(sheet['realtimeSharedSheet'])) return false;
    if (!oculusIsV2(sheet['oculusModData'])) return true;
    final owner = _oc2Text(sheet['sheetAssignmentOwnerUserId']);
    return _oculusMaster &&
        realtimeAuthenticatedMaster &&
        !readBoolValue(sheet['realtimeReadOnlyByMaster']) &&
        !readBoolValue(sheet['realtimeRestrictedByMaster']) &&
        (owner.isEmpty || owner == OculumAuthService.instance.state.userId);
  }

  bool get _canCopyOculus =>
      oculusModActive &&
      _oculusLocal &&
      !oculusIsV2(oculusModData) &&
      oculusModData['entityKind'] == 'player';

  Future<void> _newSheetFromHome({bool prepareRite = false}) => oculusModActive
      ? _startOculusCreation()
      : creaNuovaSchedaPersonaggio(prepareRite: prepareRite);

  Future<void> _startOculusCreation({bool copy = false}) async {
    if (!mounted ||
        !datiCaricati ||
        (copy && !_canCopyOculus) ||
        !requireConfirmedSheetRoll()) {
      return;
    }
    final scope = _oculusScope;
    final original = oculusModData;
    await _loadOculusOrigin();
    if (!mounted || !datiCaricati || scope != _oculusScope) return;
    final master = _oculusMaster;
    var expired = false;
    bool valid() =>
        !expired &&
        mounted &&
        datiCaricati &&
        scope == _oculusScope &&
        master == _oculusMaster &&
        (!copy || _canCopyOculus && identical(original, oculusModData));
    final pg = await showDialog<OculusV2>(
      context: context,
      builder: (_) => _OculusGate(
        onRevoke: () => expired = true,
        valid: valid,
        child: _OculusCreator(
          valid: valid,
          master: master,
          guide:
              !master &&
              modalitaMaster &&
              _oculusLocalHost &&
              _campaignDirectoryOwner[this] == null,
          legacy: copy ? original : null,
          fallbackName: nomeController.text,
          accent: primaryColor,
        ),
      ),
    );
    if (pg == null || !valid() || !requireConfirmedSheetRoll()) return;
    salvaSchedaCorrenteInMemoria();
    final globals = catturaImpostazioniGlobali();
    updateOculumHomeUi(() {
      // Non duplicare la mappa della scheda sorgente: tag, deleghe,
      // assegnazioni di stanza e oggetti non appartengono al nuovo PG.
      final sheet = statoVuotoPersonaggio(nome: pg.text('name'))
        ..['activeGameMod'] = 'oculus'
        ..['oculusModData'] = pg.data
        ..['inMasterParty'] = false;
      schedePersonaggio.add(sheet);
      assicuraTagSchede();
      schedaCorrente = schedePersonaggio.length - 1;
      caricaStatoDaJson(sheet);
      ripristinaImpostazioniGlobali(globals);
      paginaCorrente = 0;
      temiOldSchool = false;
      slotMachineRollsEnabled = false;
    });
    gameModRevision.value++;
    await salvaDati();
  }
}

// Il dialogo è su una route separata. Controllare anche ai frame del
// chiamante, senza timer né frame propri, copre una revoca a dialogo aperto.
Widget _guardOculusAssignment({
  required bool restricted,
  required bool Function() valid,
  required VoidCallback onRevoke,
  required StatefulWidgetBuilder builder,
}) {
  final dialog = StatefulBuilder(builder: builder);
  return restricted
      ? _OculusGate(valid: valid, onRevoke: onRevoke, child: dialog)
      : dialog;
}

class _OculusGate extends StatefulWidget {
  const _OculusGate({
    required this.valid,
    required this.onRevoke,
    required this.child,
  });
  final VoidCallback onRevoke;
  final bool Function() valid;
  final Widget child;
  @override
  State<_OculusGate> createState() => _OculusGateState();
}

class _OculusGateState extends State<_OculusGate> {
  @override
  void initState() {
    super.initState();
    OculumAuthService.instance.stateNotifier.addListener(_identityChanged);
    WidgetsBinding.instance.addPostFrameCallback(_guard);
  }

  @override
  void dispose() {
    OculumAuthService.instance.stateNotifier.removeListener(_identityChanged);
    super.dispose();
  }

  // Anche A → B → A nello stesso frame invalida la scelta precedente.
  void _identityChanged() {
    if (mounted && !widget.valid()) {
      widget.onRevoke();
      setState(() {});
    }
  }

  void _guard(Duration _) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (!widget.valid()) {
      widget.onRevoke();
      route.navigator?.removeRoute(route);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback(_guard);
  }

  @override
  Widget build(BuildContext context) =>
      widget.valid() ? widget.child : const SizedBox.shrink();
}

class _OculusDialog extends StatelessWidget {
  const _OculusDialog(
    this.title,
    this.child, {
    this.actions = const [],
    this.icon = Icons.visibility_outlined,
  });
  final String title;
  final Widget child;
  final List<Widget> actions;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: color.withValues(alpha: .5)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: color,
                        fontSize: 17,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Chiudi',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  key: ValueKey(title),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: child,
                ),
              ),
              if (actions.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: actions,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _oc2Input(
  String label,
  String initial,
  ValueChanged<String> onChanged, {
  int lines = 1,
  String? id,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: TextFormField(
      key: ValueKey(id ?? label),
      initialValue: initial,
      onChanged: onChanged,
      minLines: 1,
      maxLines: lines,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    ),
  );
}

Widget _oc2Column(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  mainAxisSize: MainAxisSize.min,
  children: children,
);

Widget _oc2Wrap(List<Widget> children) => Wrap(
  spacing: 6,
  runSpacing: 4,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: children,
);

Widget _oc2Specs(Set<String> selected, VoidCallback rebuild, {OculusV2? pg}) {
  return _oc2Column([
    Text(
      'Sottotratti · ${selected.length}/2',
      style: const TextStyle(fontWeight: FontWeight.w800),
    ),
    for (final stat in OculusV2.stats) ...[
      const SizedBox(height: 6),
      Text(
        stat,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
      _oc2Wrap([
        for (final key in oculusAdventureSubtraits[stat]!)
          ChoiceChip(
            label: Text(key),
            selected: selected.contains(key),
            onSelected:
                (pg?.faces(key) == 20 ||
                    (!selected.contains(key) && selected.length == 2))
                ? null
                : (yes) {
                    if (yes) {
                      selected.add(key);
                    } else {
                      selected.remove(key);
                    }
                    rebuild();
                  },
          ),
      ]),
    ],
  ]);
}

class _OculusCreator extends StatefulWidget {
  const _OculusCreator({
    required this.legacy,
    required this.valid,
    required this.master,
    required this.guide,
    required this.fallbackName,
    required this.accent,
  });
  final Map<String, dynamic>? legacy;
  final bool Function() valid;
  final bool master;
  final bool guide;
  final String fallbackName;
  final Color accent;
  @override
  State<_OculusCreator> createState() => _OculusCreatorState();
}

class _OculusCreatorState extends State<_OculusCreator> {
  late int step = copying ? 2 : 0;
  bool get copying => widget.legacy != null;
  String group = '', search = '';
  bool immune = false;
  int difficulty = 0;
  static const levels = ["Tutte", "Semplice", "Tattico", "Esperto"];
  Map<String, dynamic>? preset;
  late String name = copying
      ? '${_oc2Text(widget.legacy!['name']).trim().isEmpty ? widget.fallbackName : widget.legacy!['name']} · II'
      : '';
  late final skills = List.generate(
    3,
    (i) => copying ? _oc2Text(widget.legacy!['artSkills'][i]['name']) : '',
  );
  final specs = <String>{};
  int? chosen;
  bool creating = false;
  void done() {
    if (!mounted ||
        creating ||
        chosen == null ||
        !widget.valid() ||
        !widget.master && (preset != null || immune)) {
      return;
    }
    creating = true;
    Navigator.pop(
      context,
      OculusV2._make(
        name: preset == null ? name : '',
        templateId: preset?['id'],
        legacy: widget.legacy,
        firstSkill: chosen!,
        specialties: specs.toList(),
        skills: skills,
        immune: immune,
      ),
    );
  }

  Widget choice(
    IconData icon,
    String name,
    String details,
    VoidCallback onTap, {
    String? id,
  }) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      key: ValueKey(id ?? name),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      minLeadingWidth: 20,
      leading: Icon(icon, color: widget.accent),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(details),
      onTap: onTap,
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (!widget.valid()) return const SizedBox.shrink();
    final groups = !widget.master
        ? <String>[]
        : oculusAdventureCharacters
              .map((c) => '${c['group']}')
              .toSet()
              .toList();
    final fixed = preset != null;
    final options = widget.master && step == 1
        ? oculusAdventureCharacters
              .where(
                (c) =>
                    c['group'] == group &&
                    (difficulty == 0 || c['difficulty'] == difficulty) &&
                    _oc2Match("${c['name']} ${c['role']}", search),
              )
              .toList()
        : const <Map<String, dynamic>>[];
    return _OculusDialog(
      switch (step) {
        0 => 'Nuovo PG · Oculus II',
        1 => group,
        _ =>
          copying
              ? 'Copia in una nuova scheda'
              : fixed
              ? preset!['name']
              : 'Alle origini',
      },
      _oc2Column([
        if (step == 0) ...[
          choice(
            Icons.edit_note,
            'Crea il tuo PG',
            'Livello 0 · Quattro d4 e due specializzazioni',
            () => setState(() {
              preset = null;
              step = 2;
            }),
            id: 'oc2-custom',
          ),
          if (widget.guide)
            const Text(
              'Campagna storica senza origine verificabile. Per preparare un’avventura crea una nuova campagna come Master. Usa Copia con regole nuove nella vecchia scheda e Sposta schede tra campagne solo sulla copia.',
            ),
          for (final g in groups)
            choice(
              g == groups.first
                  ? Icons.water
                  : groups.indexOf(g) == 1
                  ? Icons.wb_twilight
                  : Icons.local_fire_department_outlined,
              g,
              'Scegli un personaggio dell’avventura',
              () => setState(() {
                group = g;
                step = 1;
                difficulty = 0;
                search = '';
              }),
              id: 'oc2-group-${groups.indexOf(g)}',
            ),
        ] else if (step == 1 && widget.master) ...[
          _oc2Wrap([
            for (var i = 0; i < levels.length; i++)
              ChoiceChip(
                key: ValueKey("oc2-difficulty-$i"),
                label: Text(levels[i]),
                selected: difficulty == i,
                onSelected: (_) => setState(() => difficulty = i),
              ),
          ]),
          _oc2Input(
            'Cerca nome o ruolo',
            search,
            (v) => setState(() => search = v),
          ),
          if (options.isEmpty)
            const Text(
              'Nessuna corrispondenza. Prova un altro nome o una difficoltà diversa.',
            ),
          for (final c in options)
            choice(
              Icons.shield_moon_outlined,
              c['name'],
              '${levels[readIntValue(c['difficulty']).clamp(0, 3)]} · ${c['role']} · ${c['art']}\n${c['line']}',
              () => setState(() {
                preset = c;
                step = 2;
              }),
              id: 'oc2-preset-${c['id']}',
            ),
        ] else ...[
          if (copying)
            const Text(
              'L’originale resta nelle schede con le sue regole. La copia conserva livello, dadi, Vita e storia. Controlla eventuali bonus temporanei e trascrivi le protezioni effettive.',
            ),
          if (fixed) ...[
            Text(
              '${preset!['race']}  ·  ${preset!['title']}',
              style: TextStyle(
                color: widget.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'Livello ${preset!['level']}  ·  Vita ${preset!['hp']}  ·  ${preset!['art']}',
            ),
            const SizedBox(height: 6),
            Text(preset!['story']),
            const SizedBox(height: 6),
            Text('d6   ${(preset!['specialties'] as List).join(' · ')}'),
          ] else ...[
            _oc2Input(
              'Nome',
              name,
              (v) => setState(() => name = v),
              id: 'oc2-name',
            ),
            if (!copying)
              const Text(
                'Vita iniziale · 3 + un tiro di Resilienza alla conferma.',
              ),
            const SizedBox(height: 10),
            _oc2Specs(specs, () => setState(() {})),
            if (widget.master)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Memoria di Sé'),
                subtitle: const Text('Immunità alla Corruzione Rossa'),
                value: immune,
                onChanged: (v) => setState(() => immune = v == true),
              ),
          ],
          const Divider(height: 24),
          Text(
            'Una Skill a I',
            style: TextStyle(
              color: widget.accent,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          const Text(
            'Scegli la tua prima tecnica. Le altre si aprono con le imprese. L’Open è separato.',
          ),
          for (var i = 0; i < 3; i++) ...[
            if (!fixed)
              _oc2Input(
                'Skill ${'ABC'[i]}',
                skills[i],
                (v) => setState(() => skills[i] = v),
              ),
            choice(
              chosen == i ? Icons.check_circle : Icons.radio_button_unchecked,
              '${'ABC'[i]}  ·  ${fixed
                  ? preset!['talents'][i]['name']
                  : skills[i].trim().isEmpty
                  ? 'Scegli questa Skill'
                  : skills[i]}',
              fixed
                  ? preset!['talents'][i]['forms'][0]
                  : '${chosen == i ? 'Aperta a I' : 'Da aprire'} · Descrizione modificabile',
              () => setState(() => chosen = i),
              id: 'oc2-first-$i',
            ),
          ],
        ],
      ]),
      icon: Icons.person_add_alt_1_outlined,
      actions: [
        if (step != 0 && !copying)
          TextButton(
            onPressed: () => setState(() {
              step = step == 2 && fixed ? 1 : 0;
              chosen = null;
            }),
            child: const Text('Indietro'),
          ),
        if (step == 2)
          FilledButton(
            key: const ValueKey('oc2-confirm'),
            onPressed:
                chosen != null &&
                    (fixed || name.trim().isNotEmpty && specs.length == 2)
                ? done
                : null,
            child: Text(copying ? 'Crea copia' : 'Crea PG'),
          ),
      ],
    );
  }
}

class _OculusV2Page extends StatefulWidget {
  const _OculusV2Page({required super.key, required this.home});
  final _OculumHomePageState home;
  @override
  State<_OculusV2Page> createState() => _OculusV2PageState();
}

class _OculusV2PageState extends State<_OculusV2Page> {
  _OculumHomePageState get h => widget.home;
  OculusV2 get pg => OculusV2._(h.oculusModData);
  Color get ink => h.primaryColor;
  bool get writable =>
      mounted &&
      h._oculusLocal &&
      widget.key == ValueKey(h._oculusScope) &&
      oculusIsV2(h.oculusModData);
  int page = 0, base = 3, rank = 1;
  int? selected;
  bool assist = true;
  bool help = false,
      blocked = false,
      physical = false,
      boost = false,
      clone = false,
      safe = false;
  String kind = OculusV2.stats.first;
  final scroll = ScrollController();
  bool get master => writable && h._oculusMaster;
  @override
  void initState() {
    super.initState();
    _refreshAccess();
  }

  Future<void> _refreshAccess() async {
    final before = master;
    await h._loadOculusOrigin();
    if (mounted && before != master) setState(() {});
  }

  void masterChange(VoidCallback action) {
    if (master) commit(action);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void jump(int i) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => page = i);
  }

  void commit(VoidCallback update) {
    if (!writable) return;
    setState(update);
    h.programmaSalvataggio(invalidateCaches: false);
  }

  Future<T?> ask<T>(WidgetBuilder builder, {bool masterOnly = false}) async {
    if (!writable) return null;
    final original = pg.data;
    var expired = false;
    bool valid() =>
        !expired &&
        writable &&
        identical(original, pg.data) &&
        (!masterOnly || master);
    if (!valid()) return null;
    final value = await showDialog<T>(
      context: context,
      builder: (ctx) => _OculusGate(
        valid: valid,
        onRevoke: () => expired = true,
        child: Builder(builder: builder),
      ),
    );
    return valid() ? value : null;
  }

  Future<bool> confirm(String title, String details, String ok) async {
    return await ask<bool>(
          (ctx) => _OculusDialog(
            title,
            Text(details),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(ok),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<String?> prompt(
    String title, {
    String initial = '',
    String ok = 'Conferma',
  }) async {
    var value = initial;
    return ask<String>(
      (ctx) => _OculusDialog(
        title,
        _oc2Input('Testo', initial, (v) => value = v, lines: 5),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: Text(ok),
          ),
        ],
      ),
    );
  }

  void notice(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  Widget control(
    String label,
    VoidCallback? action, {
    String? key,
    bool main = false,
  }) {
    final child = Text(label, textAlign: TextAlign.center);
    final id = key == null ? null : ValueKey(key);
    return main
        ? FilledButton(key: id, onPressed: action, child: child)
        : OutlinedButton(key: id, onPressed: action, child: child);
  }

  Widget caption(String text) => Padding(
    padding: const EdgeInsets.only(top: 3, bottom: 3),
    child: Text(text, style: const TextStyle(fontSize: 13, height: 1.35)),
  );
  Widget sigil(String title) => Text(
    title,
    style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 15),
  );
  Widget block(
    String title,
    IconData icon,
    List<Widget> children, {
    VoidCallback? edit,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: h.gothicPanel(
        padding: const EdgeInsets.all(12),
        borderColor: ink.withValues(alpha: .62),
        child: _oc2Column([
          Row(
            children: [
              Icon(icon, size: 20, color: ink),
              const SizedBox(width: 8),
              Expanded(child: sigil(title)),
              if (edit != null && writable)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  tooltip: 'Modifica $title',
                  onPressed: edit,
                ),
            ],
          ),
          const Divider(height: 14),
          ...children,
        ]),
      ),
    );
  }

  Widget pick<T>(
    String label,
    T value,
    Map<T, String> items,
    ValueChanged<T> change,
  ) => DropdownButtonFormField<T>(
    key: ValueKey((label, value)),
    initialValue: value,
    isExpanded: true,
    menuMaxHeight: 380,
    itemHeight: null,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    ),
    items: [
      for (final entry in items.entries)
        DropdownMenuItem(
          value: entry.key,
          child: Text(
            entry.value,
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
        ),
    ],
    onChanged: (v) {
      if (v != null) change(v);
    },
  );
  Future<void> edit(String title, Map<String, String> labels) async {
    final entries = {for (final key in labels.keys) key: pg.text(key)};
    final saved = await ask<bool>(
      (ctx) => _OculusDialog(
        title,
        _oc2Column([
          for (final key in labels.keys)
            _oc2Input(
              labels[key]!,
              entries[key]!,
              (v) => entries[key] = v,
              lines: key == 'name' ? 1 : 5,
            ),
        ]),
        actions: [
          FilledButton(
            onPressed: () {
              if (entries.containsKey('name') &&
                  entries['name']!.trim().isEmpty) {
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    if (saved == true) {
      commit(() {
        pg.data.addAll(entries);
        if (entries.containsKey('name')) {
          h.nomeController.text = entries['name']!.trim();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = ['Prove', 'Art', 'Diario', 'Zaino'];
    final icons = [
      Icons.casino_outlined,
      Icons.auto_awesome_outlined,
      Icons.menu_book_outlined,
      Icons.backpack_outlined,
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: LayoutBuilder(
          builder: (ctx, bounds) {
            final narrow = bounds.maxWidth < 395;
            final horizontal = bounds.maxWidth >= 680;
            final panels = switch (page) {
              0 => _play(),
              1 => _arts(),
              2 => _diary(),
              _ => _bag(),
            };
            final heading = Row(
              children: [
                Expanded(
                  child: Text(
                    pg.text('name'),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ),
                Text(
                  '  L${pg.n('level')}   ',
                  style: const TextStyle(fontSize: 13),
                ),
                Icon(Icons.favorite, size: 17, color: h.tertiaryColor),
                Text(
                  ' ${pg.n('life')}/${pg.n('maxLife')}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                IconButton(
                  key: const ValueKey('oc2-new'),
                  tooltip: 'Nuovo PG Oculus',
                  onPressed: h._startOculusCreation,
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 20),
                ),
              ],
            );
            final nav = Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(
                    child: Material(
                      color: page == i
                          ? ink.withValues(alpha: .14)
                          : Colors.transparent,
                      child: InkWell(
                        key: ValueKey('oc2-tab-$i'),
                        onTap: () => jump(i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 2,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                width: 2,
                                color: page == i ? ink : Colors.transparent,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (!narrow) ...[
                                Icon(
                                  icons[i],
                                  size: 18,
                                  color: page == i ? ink : null,
                                ),
                                const SizedBox(width: 5),
                              ],
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    tabs[i],
                                    style: TextStyle(
                                      color: page == i ? ink : null,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
            final small = bounds.maxHeight < 270;
            return Column(
              children: [
                if (!small) ...[heading, nav],
                Expanded(
                  child: SingleChildScrollView(
                    controller: scroll,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: _oc2Column([
                      if (small) ...[heading, nav],
                      if (!writable)
                        caption('Sola lettura · scheda condivisa o bloccata.'),
                      if (horizontal)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _oc2Column(panels.$1)),
                            const SizedBox(width: 12),
                            Expanded(child: _oc2Column(panels.$2)),
                          ],
                        )
                      else ...[
                        ...panels.$1,
                        ...panels.$2,
                      ],
                    ]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _lastRoll() {
    final roll = pg.data['roll'] as Map;
    return Container(
      padding: const EdgeInsets.all(10),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: .09),
        border: Border(left: BorderSide(color: ink, width: 3)),
      ),
      child: _oc2Column([
        Text(
          _oc2Text(roll['label']),
          style: TextStyle(color: ink, fontWeight: FontWeight.bold),
        ),
        if (roll['ash'] != null)
          caption(
            "${roll['natural']} + ${roll['ash'] ~/ 2} = ${roll['a']}   ·   Cenere ${roll['ash']} su d${roll['die']}",
          ),
        if (roll['a'] != null)
          _oc2Wrap([
            for (final side in ['a', 'b'])
              Text(
                '${side == 'a' ? 'd${roll['die']}' : '${roll['power']} d${roll['force']}'}  ${roll[side]} ${roll[side] >= roll['target'] ? 'ok' : 'no'}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            Text('Soglia ${roll['target']}'),
          ]),
        Text(_oc2Text(roll['outcome'])),
      ]),
    );
  }

  (List<Widget>, List<Widget>) _play() {
    final s = selected;
    final ability = s == null ? null : pg.talent(s);
    final fracture = physical && pg.has('Fratturato');
    final target = OculusV2.threshold(
      base,
      help: help,
      blocked: blocked || fracture,
    );
    final dieKind = ability == null ? kind : OculusV2.stats[ability['stat']];
    final a = pg.faces(dieKind, boost: boost);
    final b = clone ? a : pg.n('forceDie');
    final previousRoll = pg.data['roll'];
    final personalMax = pg.personalLimit(a, assist: assist);
    final possible = max(personalMax, b) >= target;
    final free = s != null && safe;
    final canRoll =
        writable &&
        pg.awake &&
        (free || possible) &&
        (s == null || pg.canUse(s, rank));
    return (
      [
        if (pg.data['roll'] is Map) _lastRoll(),
        if (!pg.awake) _fallen(),
        if (pg.awake)
          block(
            ability == null
                ? 'Gesto comune'
                : '${ability['name']} ${_oc2Roman[rank]}',
            Icons.casino_outlined,
            [
              if (ability != null) ...[
                caption(ability['forms'][rank - 1]),
                _oc2Wrap([
                  FilterChip(
                    label: const Text('Senza rischio'),
                    selected: safe,
                    onSelected: (v) => setState(() => safe = v),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      selected = null;
                      safe = false;
                    }),
                    child: const Text('Togli Skill'),
                  ),
                ]),
              ],
              if (!free) ...[
                if (pg.ashActive) _ash(),
                const SizedBox(height: 6),
                if (ability != null)
                  sigil('Dado della Skill · $dieKind d$a')
                else
                  pick<String>('Dado personale', kind, {
                    for (final stat in OculusV2.stats) ...{
                      stat: '$stat  ·  d${pg.faces(stat)}',
                      for (final sub in oculusAdventureSubtraits[stat]!)
                        sub: '   $sub   ·  d${pg.faces(sub)}',
                    },
                  }, (v) => setState(() => kind = v)),
                const SizedBox(height: 5),
                if (!clone)
                  _oc2Wrap([
                    for (final power in ['fato', 'chaos'])
                      ChoiceChip(
                        label: Text(power == 'fato' ? 'Fato' : 'Chaos'),
                        selected: pg.text('activeForce') == power,
                        onSelected: !writable
                            ? null
                            : (_) =>
                                  commit(() => pg.data['activeForce'] = power),
                      ),
                    Text(
                      'd$b',
                      style: TextStyle(fontWeight: FontWeight.bold, color: ink),
                    ),
                  ]),
                if (s == null && pg.flag('clone')) ...[
                  FilterChip(
                    label: Text(
                      pg.flag('tokenUsed')
                          ? 'Clone già usato'
                          : 'Clone · 2 d$a',
                    ),
                    selected: clone,
                    onSelected: pg.flag('tokenUsed')
                        ? null
                        : (v) => setState(() => clone = v),
                  ),
                  if (clone)
                    caption(
                      'Un riflesso visibile. Due dadi personali al posto della Forza. Consumi il pegno per l’avventura.',
                    ),
                ],
                const SizedBox(height: 7),
                pick<int>('Soglia', base, const {
                  2: '2',
                  3: '3 · Comune',
                  4: '4 · Tesa',
                  5: '5 · Dura',
                  6: '6 · Estrema',
                  7: '7 · Sovrumana',
                  8: '8',
                  9: '9 · Leggendaria',
                }, (v) => setState(() => base = v)),
                const SizedBox(height: 6),
                _oc2Wrap([
                  FilterChip(
                    label: const Text('Aiuto'),
                    selected: help,
                    onSelected: (v) => setState(() => help = v),
                  ),
                  FilterChip(
                    label: const Text('Ostacolo'),
                    selected: blocked || fracture,
                    onSelected: fracture
                        ? null
                        : (v) => setState(() => blocked = v),
                  ),
                  FilterChip(
                    label: const Text('Dado +'),
                    tooltip: 'Aumento temporaneo del dado personale',
                    selected: boost,
                    onSelected: (v) => setState(() => boost = v),
                  ),
                  if (pg.has('Fratturato'))
                    FilterChip(
                      label: const Text('Sforzo fisico'),
                      selected: physical,
                      onSelected: (v) => setState(() => physical = v),
                    ),
                ]),
                if (!possible)
                  caption(
                    'Nessun dado arriva a $target. Cerca un aiuto o cambia piano.',
                  )
                else if (min(personalMax, b) < target)
                  caption('Può riuscire un solo dado. Ci sarà un prezzo.'),
              ],
              const SizedBox(height: 6),
              control(
                free ? 'Usa la Skill' : 'Tira d$a e d$b  ·  $target+',
                canRoll
                    ? () {
                        // Un doppio tocco prima del ridisegno non deve
                        // sostituire l’esito del clone con un tiro normale.
                        if (!writable ||
                            !identical(previousRoll, pg.data['roll'])) {
                          return;
                        }
                        commit(() {
                          if (!pg.act(
                            dieKind,
                            base: base,
                            help: help,
                            obstacle: blocked,
                            physical: physical,
                            assist: assist,
                            boost: boost,
                            clone: clone,
                            skill: s,
                            rank: rank,
                            safe: free,
                          )) {
                            return;
                          }
                          selected = null;
                          help = blocked = physical = boost = clone = safe =
                              false;
                        });
                        jump(0);
                      }
                    : null,
                main: true,
                key: 'oc2-act',
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Come funziona'),
                children: [
                  caption(
                    'Scegli una Stat o il sottotratto che la sostituisce. Confronta ogni dado separatamente con la soglia. Un aiuto la riduce di 1, un ostacolo la alza di 1. Dado + vale per un solo gesto.',
                  ),
                  caption(
                    'Fato porta quiete, Chaos scompiglio. Sono nemici e si alleano contro l’Oblio. Ogni sera il Sole entra nell’Oblio.',
                  ),
                  caption(
                    'Con due successi riesci. Con uno paghi e, se riesce solo la Forza, puoi proporre un prezzo equivalente. Con zero fallisci e paghi una sola conseguenza.',
                  ),
                ],
              ),
            ],
          ),
      ],
      [
        _life(),
        _conditions(),
        if (pg.hasToken)
          block(pg.text('token'), Icons.auto_fix_high_outlined, [
            if (pg.text('tokenText').isNotEmpty) caption(pg.text('tokenText')),
            if (pg.ashActive) ...[
              sigil('Copia di cenere presente'),
              caption(
                'La copia si dissolve al primo colpo subito o alla fine della scena.',
              ),
              control(
                'Copia colpita',
                !writable ? null : () => commit(() => pg.dismissAsh()),
                key: 'oc2-ash-hit',
              ),
            ] else if (pg.flag('tokenUsed')) ...[
              caption('Pegno consumato per questa avventura.'),
              control(
                'Nuova avventura',
                !writable
                    ? null
                    : () async {
                        if (await confirm(
                          'Nuova avventura',
                          'Rendi di nuovo disponibile il pegno soltanto se iniziate un’altra avventura.',
                          'Ripristina',
                        )) {
                          commit(() => pg.data['tokenUsed'] = false);
                        }
                      },
              ),
            ] else if (!pg.flag('clone'))
              control(
                pg.flag('ashCopy') ? 'Chiama la copia' : 'Usa pegno',
                writable && pg.awake
                    ? () async {
                        if (await confirm(
                          pg.text('token'),
                          pg.flag('ashCopy')
                              ? 'La copia aiuta il tuo tiro col proprio dado fino al primo colpo o a fine scena. Consumi il pegno per l’avventura.'
                              : 'Vale una volta per avventura.',
                          'Usa',
                        )) {
                          commit(() {
                            pg.useToken();
                            assist = true;
                          });
                        }
                      }
                    : null,
              )
            else
              caption('Disponibile in Gesto comune.'),
          ]),
      ],
    );
  }

  Widget _ash() => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    value: assist,
    onChanged: (v) => setState(() => assist = v == true),
    title: const Text('Aiuto della copia'),
    subtitle: const Text(
      'Aggiungi metà del tiro della cenere al tuo dado personale, arrotondata per difetto.',
    ),
  );
  Widget _fallen() => block(
    pg.flag('retired')
        ? 'Addio'
        : pg.flag('out')
        ? 'Fuori dallo scontro'
        : 'A zero Vita',
    Icons.heart_broken_outlined,
    [
      if (!pg.flag('out') && !pg.flag('retired')) ...[
        if (!pg.flag('rescued')) ...[
          caption(
            'Un alleato può soccorrerti subito se ti raggiunge e ha le mani libere.',
          ),
          control(
            'Soccorso riuscito · 1 Vita',
            writable ? () => commit(() => pg.rescue()) : null,
          ),
        ],
        caption(
          'Se nessuno può aiutarti, il soccorso fallisce o ricadi, affronta l’ultimo tiro.',
        ),
        _oc2Wrap([
          for (final force in ['fato', 'chaos'])
            ChoiceChip(
              label: Text(force == 'fato' ? 'Fato' : 'Chaos'),
              selected: pg.text('activeForce') == force,
              onSelected: writable
                  ? (_) => commit(() => pg.data['activeForce'] = force)
                  : null,
            ),
        ]),
        if (pg.ashActive) _ash(),
        control(
          'Ultimo tiro · 3+',
          writable
              ? () async {
                  if (await confirm(
                    'Ultimo tiro',
                    'Se nessun dado riesce, scegli la morte o l’addio al ruolo di protagonista.',
                    'Tira',
                  )) {
                    commit(() => pg.lastStand(assist: assist));
                  }
                }
              : null,
          main: true,
        ),
      ] else
        caption(
          pg.flag('retired')
              ? 'Scegli le tue ultime parole.'
              : 'Hai lasciato qualcosa di insostituibile. Rientri alla prossima scena.',
        ),
    ],
  );

  Future<void> _correctLife() async {
    var hp = pg.n('life'), limit = pg.n('maxLife');
    final ok = await ask<bool>(
      (ctx) => _OculusDialog(
        'Correggi Vita',
        _oc2Column([
          _oc2Input('Vita', '$hp', (v) => hp = int.tryParse(v) ?? -1),
          _oc2Input('Massimo', '$limit', (v) => limit = int.tryParse(v) ?? -1),
          if (pg.flag('retired') || pg.flag('out'))
            caption('Impostando Vita positiva riporti in gioco il PG.'),
        ]),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (limit < 1 || hp < 0 || hp > limit) {
      notice('Inserisci un massimo positivo e una Vita fra zero e il massimo.');
      return;
    }
    commit(() {
      pg.data['maxLife'] = limit;
      pg.data['life'] = hp;
      if (hp > 0) {
        pg.data['retired'] = false;
        pg.data['out'] = false;
      }
    });
  }

  Widget _life() => block(
    'Vita  ${pg.n('life')} / ${pg.n('maxLife')}',
    Icons.favorite_border,
    [
      LinearProgressIndicator(
        value: pg.n('life') / pg.n('maxLife'),
        minHeight: 6,
        color: h.tertiaryColor,
      ),
      if (pg.n('lifeRoll') > 0)
        caption(
          'Ultimo tiro di Resilienza per la Vita · ${pg.n('lifeRoll')} + 3',
        ),
      if (pg.text('armor').isNotEmpty)
        caption(
          '${pg.text('armor')} · ${pg.flag('protected') ? 'già usata' : 'protezione disponibile'}',
        ),
      _oc2Wrap([
        control(
          'Subisci danno',
          !writable || pg.n('life') == 0
              ? null
              : () async {
                  var dmg = 1, guard = false;
                  final ok = await ask<bool>(
                    (ctx) => StatefulBuilder(
                      builder: (ctx, refresh) => _OculusDialog(
                        'Danno ricevuto',
                        _oc2Column([
                          _oc2Wrap([
                            for (var i = 1; i <= 4; i++)
                              ChoiceChip(
                                label: Text('$i'),
                                selected: dmg == i,
                                onSelected: (_) => refresh(() => dmg = i),
                              ),
                          ]),
                          if (pg.has('Esposto'))
                            caption('Esposto · +1 al danno'),
                          if (pg.text('armor').trim().isNotEmpty &&
                              !pg.flag('protected'))
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: guard,
                              onChanged: (v) =>
                                  refresh(() => guard = v == true),
                              title: const Text('Protezione pertinente · -1'),
                            ),
                          sigil(
                            'Perdi ${dmg + (pg.has('Esposto') ? 1 : 0) - (guard ? 1 : 0)} Vita',
                          ),
                        ]),
                        actions: [
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Applica'),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (ok == true) commit(() => pg.hit(dmg, protect: guard));
                },
        ),
        if (pg.flag('canPause'))
          control(
            'Pausa · +2',
            writable && pg.n('life') > 0
                ? () => commit(() => pg.pause())
                : null,
          ),
      ]),
      _oc2Wrap([
        for (final night in [false, true])
          control(
            night ? 'Notte sicura' : 'Fine scena',
            !writable
                ? null
                : () async {
                    if (await confirm(
                      night ? 'Riposo sicuro' : 'Fine scena',
                      night
                          ? 'Ripristina Vita, Open e risorse della scena. Il pegno resta separato.'
                          : 'Ripristina protezione, soccorso e usi di scena. Legato resta finché non ti liberi.',
                      'Conferma',
                    )) {
                      commit(() {
                        pg.endScene(night: night);
                        physical = false;
                      });
                    }
                  },
          ),
      ]),
    ],
    edit: _correctLife,
  );

  Widget _conditions() =>
      block('Condizioni', Icons.local_fire_department_outlined, [
        _oc2Wrap([
          for (final key in OculusV2.states.keys)
            FilterChip(
              label: Text(key),
              tooltip: OculusV2.states[key],
              selected: pg.has(key),
              onSelected: !writable
                  ? null
                  : (v) => commit(() {
                      pg.data['conditions'][key] = v;
                      if (key == 'Fratturato' && !v) physical = false;
                    }),
            ),
        ]),
        for (final key in OculusV2.states.keys.where(pg.has))
          caption('$key · ${OculusV2.states[key]}'),
        if (pg.has('Brucia') && pg.n('life') > 0)
          control(
            'Brucia · applica 1',
            !writable
                ? null
                : () => commit(() {
                    pg.hit(1);
                    pg.data['conditions']['Brucia'] = false;
                  }),
          ),
      ]);

  Future<void> _editSkill(int index) async {
    final talent = pg.talent(index);
    var name = '${talent['name']}';
    var stat = talent['stat'] as int;
    final forms = List.of(talent['forms'] as List);
    final ok = await ask<bool>(
      (ctx) => _OculusDialog(
        'Skill ${'ABC'[index]}',
        _oc2Column([
          _oc2Input('Nome', name, (v) => name = v),
          pick<int>('Stat', stat, {
            for (var i = 0; i < 4; i++) i: OculusV2.stats[i],
          }, (v) => stat = v),
          for (var i = 0; i < 3; i++)
            _oc2Input(
              'Forma ${_oc2Roman[i + 1]}',
              forms[i],
              (v) => forms[i] = v,
              lines: 6,
            ),
        ]),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    if (ok == true) {
      commit(() {
        if (name.trim().isNotEmpty) talent['name'] = name.trim();
        talent['stat'] = stat;
        talent['forms'] = forms;
      });
    }
  }

  Future<void> _train(int? index) async {
    final text = await prompt(
      index == null
          ? 'Impresa decisiva'
          : 'Impresa per ${pg.talent(index)['name']}',
      ok: 'Registra',
    );
    if (text == null) return;
    commit(() {
      if (!pg.train(text, skill: index)) {
        notice(
          'Scrivi una nuova impresa. Ogni impresa vale un solo passaggio.',
        );
      }
    });
  }

  Widget _skill(int i) {
    final talent = pg.talent(i);
    final level = talent['rank'] as int;
    final stat = OculusV2.stats[talent['stat']];
    return block(
      '${'ABC'[i]}  ·  ${talent['name']}  ${_oc2Roman[level]}',
      Icons.auto_awesome_outlined,
      [
        caption(
          '$stat  d${pg.faces(stat)}${talent['enhancedUsed'] == true ? '  ·  Potenziata già usata' : ''}',
        ),
        for (var r = 1; r <= level; r++) ...[
          if (_oc2Text(talent['forms'][r - 1]).isNotEmpty)
            caption('${_oc2Roman[r]}   ${talent['forms'][r - 1]}'),
          control(
            'Usa ${_oc2Roman[r]}',
            !writable || !pg.canUse(i, r)
                ? null
                : () {
                    selected = i;
                    rank = r;
                    clone = false;
                    safe = false;
                    jump(0);
                  },
            key: 'oc2-use-$i-$r',
          ),
        ],
        if (level < 3)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Passa a ${_oc2Roman[level + 1]}'),
            children: [
              for (var r = level + 1; r <= 3; r++)
                caption('${_oc2Roman[r]}   ${talent['forms'][r - 1]}'),
              control(
                'Registra impresa',
                !writable ? null : () => _train(i),
                key: 'oc2-train-$i',
              ),
            ],
          ),
      ],
      edit: () => _editSkill(i),
    );
  }

  (List<Widget>, List<Widget>) _arts() => (
    [
      block(
        pg.text('art').isEmpty ? 'La tua Art' : pg.text('art'),
        Icons.visibility_outlined,
        [
          if (pg.text('sign').isNotEmpty)
            caption('Segno libero · ${pg.text('sign')}'),
          caption(
            'Scegli una forma alla volta. I è libera salvo limiti. II e III condividono un uso per scena per Skill.',
          ),
          if (pg.text('deed').isNotEmpty)
            caption('Possibile impresa · ${pg.text('deed')}'),
        ],
        edit: () => edit('Art', {'art': 'Art', 'sign': 'Segno libero'}),
      ),
      for (var i = 0; i < 3; i++) _skill(i),
    ],
    [
      block(
        'Open  ·  ${pg.text('open').isEmpty ? 'da scrivere' : pg.text('open')}',
        Icons.nightlight_round,
        [
          if (pg.text('openText').isNotEmpty) caption(pg.text('openText')),
          if (!pg.openUnlocked) ...[
            caption(
              'Richiede una Skill a III e un’ulteriore impresa decisiva.',
            ),
            if (pg.canOpen)
              control('Impresa decisiva', writable ? () => _train(null) : null),
          ] else if (pg.flag('openUsed'))
            caption('Si riapre dopo una notte sicura.')
          else
            control(
              'Usa Open',
              writable && pg.awake
                  ? () async {
                      if (await confirm(
                        'Open',
                        'Conferma la preparazione e l’uso. Tornerà disponibile dopo il riposo sicuro.',
                        'Usa',
                      )) {
                        commit(() => pg.useOpen());
                      }
                    }
                  : null,
              main: true,
            ),
        ],
        edit: () => edit('Open', {
          'open': 'Nome',
          'openText': 'Preparazione ed effetto',
        }),
      ),
      block('Imprese', Icons.history_edu, [
        if ((pg.data['deeds'] as List).isEmpty)
          caption('Ogni impresa apre una Skill o una sua nuova forma.'),
        for (final d in (pg.data['deeds'] as List).whereType<Map>())
          caption(
            '${d['skill'] == null ? 'Open' : 'Skill ${'ABC'[readIntValue(d['skill']).clamp(0, 2)]} ${_oc2Roman[readIntValue(d['rank']).clamp(0, 3)]}'}   ·   ${d['text']}',
          ),
      ]),
    ],
  );
  Future<void> _advance() async {
    final picks = <String>{};
    String? stat;
    final level = pg.n('progress') == 2;
    final ok = await ask<bool>(
      (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => _OculusDialog(
          level ? 'Livello ${pg.n('level') + 1}' : 'Progresso',
          _oc2Column([
            caption(
              'Segna al massimo un progresso a sessione. Le missioni del Titolo sono indipendenti.',
            ),
            if (level) ...[
              sigil('Una Stat usata'),
              _oc2Wrap([
                for (final key in OculusV2.stats)
                  ChoiceChip(
                    label: Text(key),
                    selected: stat == key,
                    onSelected: pg.faces(key) == 20
                        ? null
                        : (_) => refresh(() => stat = key),
                  ),
              ]),
              if (stat == OculusV2.stats.first)
                caption(
                  'Ritira Resilienza + 3. Conserva il massimo maggiore e le ferite.',
                ),
              _oc2Specs(picks, () => refresh(() {}), pg: pg),
            ],
          ]),
          actions: [
            FilledButton(
              onPressed: level && (stat == null || picks.length != 2)
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: Text(level ? 'Sali di livello' : 'Segna'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      commit(() => pg.progress(stat: stat, picks: picks.toList()));
    }
  }

  Future<void> _diceEditor() async {
    final values = {
      for (final key in [...OculusV2.stats, ...OculusV2.subs])
        key: pg.faces(key),
    };
    var level = pg.n('level'), progress = pg.n('progress');
    final ok = await ask<bool>(
      (ctx) => _OculusDialog(
        'Correggi dadi e livello',
        _oc2Column([
          caption(
            'Trascrizione manuale. I dadi permanenti e la Vita si correggono separatamente. La Forza segue il livello.',
          ),
          pick<int>('Livello', level, {
            for (var i = 0; i <= 12; i++) i: '$i',
          }, (v) => level = v),
          const SizedBox(height: 10),
          pick<int>('Progressi', progress, {
            for (var i = 0; i <= 2; i++) i: '$i',
          }, (v) => progress = v),
          for (final stat in OculusV2.stats)
            for (final key in [stat, ...oculusAdventureSubtraits[stat]!]) ...[
              const SizedBox(height: 10),
              pick<int>(key, values[key]!, {
                for (final face in OculusV2.dice) face: 'd$face',
              }, (v) => values[key] = v),
            ],
        ]),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    if (ok == true) {
      commit(() {
        pg.data['level'] = level;
        pg.data['progress'] = progress;
        pg.data['forceDie'] = OculusV2.forceAt(level);
        values.forEach(pg.setDie);
      });
    }
  }

  Widget _story(
    String title,
    IconData icon,
    Map<String, String> labels, {
    List<Widget> extra = const [],
  }) => block(title, icon, [
    if (labels.keys.every((key) => pg.text(key).trim().isEmpty))
      caption(labels.values.join(' · ')),
    for (final key in labels.keys)
      if (pg.text(key).trim().isNotEmpty)
        caption('${labels[key]}  ·  ${pg.text(key)}'),
    ...extra,
  ], edit: () => edit(title, labels));

  Widget _track(String key, String label) => Row(
    children: [
      Expanded(child: Text('$label  ${pg.n(key)}/6')),
      IconButton(
        tooltip: 'Riduci $label',
        onPressed: !writable || pg.n(key) == 0
            ? null
            : () => commit(() => pg.changeTrack(key, -1)),
        icon: const Icon(Icons.remove_circle_outline),
      ),
      IconButton(
        tooltip: 'Aumenta $label',
        onPressed:
            !writable || pg.n(key) == 6 || key == 'red' && pg.flag('redImmune')
            ? null
            : () => commit(() => pg.changeTrack(key, 1)),
        icon: const Icon(Icons.add_circle_outline),
      ),
    ],
  );
  (List<Widget>, List<Widget>) _diary() => (
    [
      block(
        'Livello ${pg.n('level')} · Forza d${pg.n('forceDie')}',
        Icons.stairs_outlined,
        [
          if (pg.n('level') < 12)
            control(
              'Progressi  ${pg.n('progress')}/3  ·  +1',
              writable ? _advance : null,
              key: 'oc2-progress',
            ),
          for (final stat in OculusV2.stats) ...[
            const SizedBox(height: 6),
            sigil('$stat  d${pg.faces(stat)}'),
            caption(
              oculusAdventureSubtraits[stat]!
                  .map((key) => '$key d${pg.faces(key)}')
                  .join('  ·  '),
            ),
          ],
        ],
        edit: _diceEditor,
      ),
      _story('Origini', Icons.face_outlined, {
        'name': 'Nome',
        'player': 'Giocatore',
        'race': 'Stirpe',
        'trait': 'Tratto iniziale',
        'trait4': 'Tratto a livello 4',
        'trait8': 'Tratto a livello 8',
        'appearance': 'Aspetto',
        'forbiddenSight': 'Visione proibita',
      }),
      _story(
        'Titolo',
        Icons.workspace_premium_outlined,
        {
          'title': 'Titolo',
          'gift': 'Dono',
          'blind': 'Punto cieco',
          'activeMission': 'Missione attiva',
        },
        extra: [
          if (pg.text('gift').isNotEmpty)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: pg.flag('giftUsed'),
              onChanged: !writable
                  ? null
                  : (v) => commit(() => pg.data['giftUsed'] = v),
              title: const Text('Dono usato in scena'),
            ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Le dodici missioni'),
            children: [
              for (var i = 0; i < 12; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${i + 1}  ·  ${pg.data['missions'][i] == '' ? 'Da scrivere' : pg.data['missions'][i]}',
                  ),
                  trailing: const Icon(Icons.edit_note),
                  onTap: !writable
                      ? null
                      : () async {
                          final value = await prompt(
                            'Missione ${i + 1}',
                            initial: pg.data['missions'][i],
                            ok: 'Salva',
                          );
                          if (value != null) {
                            commit(() => pg.data['missions'][i] = value);
                          }
                        },
                ),
            ],
          ),
        ],
      ),
    ],
    [
      _story('Storia', Icons.history_edu, {
        'story': 'Storia',
        'wound': 'Ferita',
        'desire': 'Desiderio',
        'protectedPerson': 'Legame',
        'notes': 'Diario',
      }),
      _story('Equipaggiamento', Icons.shield_outlined, {
        'equipment': 'Arma, oggetti e ricordo',
        'armor': 'Protezione',
        'token': 'Pegno',
        'tokenText': 'Effetto del pegno',
      }),
      block('Tracciati facoltativi', Icons.blur_circular, [
        if (pg.flag('redImmune'))
          caption('Memoria di Sé · immune alla Corruzione Rossa'),
        _track('madness', 'Follia'),
        _track('red', 'Corruzione Rossa'),
        _track('purple', 'Corruzione Viola'),
      ]),
    ],
  );

  Future<void> _monster() async {
    if (!master) return;
    var search = '';
    final id = await ask<String>(
      (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          if (!master) return const SizedBox.shrink();
          final entries = oculusAdventureDrops
              .where((c) => _oc2Match(c['name'], search))
              .toList();
          return _OculusDialog(
            'Nuova carcassa',
            _oc2Column([
              caption(
                'Registra una volta sola ogni mostro sconfitto e accessibile.',
              ),
              _oc2Input('Cerca mostro', '', (v) => refresh(() => search = v)),
              if (entries.isEmpty) caption('Nessuna corrispondenza.'),
              if (entries.length > 20)
                caption(
                  'Prime 20 corrispondenze. Scrivi ancora per restringere la ricerca.',
                ),
              for (final e in entries.take(20))
                ListTile(
                  title: Text(e['name']),
                  trailing: const Icon(Icons.add),
                  onTap: () => Navigator.pop(ctx, e['id']),
                ),
            ]),
          );
        },
      ),
      masterOnly: true,
    );
    if (id != null) masterChange(() => pg._registerKill(id));
  }

  Future<void> _addItem() async {
    var name = '';
    var amount = 1;
    final ok = await ask<bool>(
      (ctx) => _OculusDialog(
        'Aggiungi allo zaino',
        _oc2Column([
          _oc2Input('Oggetto', name, (v) => name = v),
          _oc2Input('Quantità', '1', (v) => amount = int.tryParse(v) ?? 0),
        ]),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Aggiungi'),
          ),
        ],
      ),
    );
    if (ok == true && amount > 0) commit(() => pg.changeItem(name, amount));
  }

  Widget _carcass(int i) {
    final item = pg.kills[i] as Map;
    final source = pg._source(i);
    if (source == null) return caption('${item['name']} · voce fuori catalogo');
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      initiallyExpanded: i == pg.kills.length - 1,
      key: ValueKey(('carcass', i, pg.kills.length)),
      title: Text('${i + 1} · ${item['name']}'),
      subtitle: item['d6'] == null
          ? null
          : Text('d6   ${item['d6']} · ${item['stored'] ?? item['prize']}'),
      children: [
        _oc2Column([
          if (item['taken'] != true)
            control(
              'Prendi ${source['meat']}',
              writable ? () => masterChange(() => pg._meat(i)) : null,
            )
          else
            caption('Carne raccolta · ${source['meat']}'),
          if (item['d6'] == null)
            control(
              'Tira 1d6',
              writable ? () => masterChange(() => pg._drop(i)) : null,
              main: true,
              key: 'oc2-drop-$i',
            )
          else if (item['stored'] == null) ...[
            control(
              'Tieni ${item['prize']}',
              writable
                  ? () => masterChange(() => pg._storeDrop(i, salvage: false))
                  : null,
            ),
            control(
              'Smonta per ${source['material']}',
              writable
                  ? () => masterChange(() => pg._storeDrop(i, salvage: true))
                  : null,
            ),
          ],
        ]),
      ],
    );
  }

  String filter = '';
  bool possibleOnly = false;
  Widget _recipe(int index) {
    final r = oculusAdventureRecipes[index];
    final parts = (r['ingredients'] as List).cast<String>();
    final version = pg.n('bagVersion');
    final ready = pg.canCraft(index);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      key: ValueKey(('recipe', index)),
      title: Text(r['name']),
      subtitle: Text(parts.join(' · ')),
      leading: Icon(ready ? Icons.check_circle : Icons.build_outlined),
      children: [
        _oc2Column([
          caption(r['effect']),
          if (!ready)
            caption(
              "Mancano nello zaino · ${parts.where((n) => pg.count(n) == 0).join(' · ')}",
            ),
          control(
            'Crea',
            !writable || !ready
                ? null
                : () async {
                    if (await confirm(
                      r['name'],
                      'Consuma una unità di ${parts.join(' e ')}.',
                      'Crea oggetto',
                    )) {
                      commit(() {
                        if (!pg.craft(index, expectedVersion: version)) {
                          notice(
                            'Le scorte sono cambiate. Ricontrolla la ricetta.',
                          );
                        }
                      });
                    }
                  },
            main: true,
            key: 'oc2-craft-$index',
          ),
        ]),
      ],
    );
  }

  (List<Widget>, List<Widget>) _bag() {
    final matches = [
      for (var i = 0; i < oculusAdventureRecipes.length; i++)
        if ((!possibleOnly || pg.canCraft(i)) &&
            _oc2Match(
              '${oculusAdventureRecipes[i]['name']} ${oculusAdventureRecipes[i]['ingredients']}',
              filter,
            ))
          i,
    ];
    return (
      [
        if (master)
          block('Bottino', Icons.pets_outlined, [
            caption(
              'La carne è facoltativa. Un tiro per carcassa. 1–3 materiale, 4 arma, 5 armatura, 6 scudo.',
            ),
            control(
              'Nuova carcassa',
              writable ? _monster : null,
              key: 'oc2-kill',
              main: true,
            ),
            for (var i = pg.kills.length - 1; i >= 0; i--)
              if (pg.kills[i] is Map) _carcass(i),
          ]),
        if (master && h.realtimeAuthenticatedMaster)
          control('Assegna schede', () async {
            if (master && h.realtimeAuthenticatedMaster) {
              await h.showAssignSheetsDialog();
            }
          }),
        block('Zaino Oculus', Icons.backpack_outlined, [
          control('Aggiungi oggetto', writable ? _addItem : null),
          for (final key in pg.bag.keys)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${pg.count(key)} × $key'),
              subtitle: pg.data['effects'][key] is String
                  ? Text(pg.data['effects'][key])
                  : null,
              trailing: IconButton(
                tooltip: 'Usa $key',
                onPressed: !writable
                    ? null
                    : () => commit(() => pg.changeItem(key, -1)),
                icon: const Icon(Icons.remove_circle_outline),
              ),
            ),
        ]),
      ],
      [
        block('Ricette', Icons.handyman_outlined, [
          _oc2Input(
            'Oggetto o ingrediente',
            filter,
            (v) => setState(() => filter = v),
          ),
          _oc2Wrap([
            FilterChip(
              label: const Text('Solo disponibili'),
              selected: possibleOnly,
              onSelected: (v) => setState(() => possibleOnly = v),
            ),
          ]),
          if (matches.isEmpty) caption('Nessuna ricetta trovata.'),
          if (matches.length > 30)
            caption('Prime 30 ricette. Cerca per nome o ingrediente.'),
          for (final index in matches.take(30)) _recipe(index),
        ]),
      ],
    );
  }
}

bool _oc2Match(String label, String term) {
  String normal(String s) => s
      .toLowerCase()
      .replaceAll(RegExp("[’']"), '')
      .replaceAll(RegExp('[èé]'), 'e')
      .trim();
  return normal(label).contains(normal(term));
}
