import 'dart:async';
import 'dart:math';
import 'dart:ui' show AppExitResponse, FontFeature;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../widgets/oculum_lite_grimoire_panel.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../game/oculum_lite_alert_dialogue.dart';
import '../game/oculum_lite_audio.dart';
import '../game/oculum_lite_run.dart';
import '../services/oculum_lite_saves.dart';
import '../services/oculum_rl_release.dart';
import '../services/oculum_rl_download_stub.dart'
    if (dart.library.js_interop) '../services/oculum_rl_download_web.dart';
import '../services/oculum_rl_updates.dart';
import '../widgets/oculum_lite_alert_subtitle.dart';
import '../widgets/oculum_lite_arena.dart';
import '../widgets/oculum_lite_command_guide.dart';
import '../widgets/oculum_lite_attributes_panel.dart';
import '../widgets/oculum_lite_floor_map.dart';
import '../widgets/oculum_lite_ghost_possession.dart';
import '../widgets/oculum_lite_creator.dart';
import '../widgets/oculum_lite_ink_finishes.dart';
import '../widgets/oculum_lite_inventory_panel.dart';
import '../widgets/oculum_lite_merchant_greeting.dart';
import '../widgets/oculum_lite_eye_symbols_panel.dart';
import '../widgets/oculum_lite_routes.dart';
import '../widgets/oculum_lite_reysercth_dialog.dart';
import '../widgets/oculum_lite_rest_panel.dart';
import '../widgets/oculum_lite_reward_notice.dart';
import '../widgets/oculum_lunar_prologue.dart';
import '../widgets/oculum_rl_merchant.dart';
import '../widgets/oculum_rl_run_report.dart';

import 'oculum_lite_tct_local_page.dart';

const liteHeroLabels = {
  LiteHero.evasore: 'Schivata intangibile',
  LiteHero.duplicatore: 'Duplicatore',
  LiteHero.ashley: 'Ashley',
  LiteHero.scostubandito: 'Scostubandito',
  LiteHero.granScostumato: 'Gran Scostumato',
  LiteHero.dronePostea: 'Drone di Postea',
  LiteHero.sentinella: 'Sentinella di Pietra',
  LiteHero.babyForestDemon: 'Baby Forest Demon',
  LiteHero.curatorePeste: 'Curatore della Peste',
  LiteHero.pyrel: 'Pyrel',
  LiteHero.lithra: 'Lithra',
  LiteHero.luce: 'La tua Luce',
  LiteHero.ombra: 'La tua Ombra',
  LiteHero.veyrth: 'Veyrth',
  LiteHero.doppelganger: 'Doppelganger',
  LiteHero.cavaliereLunare: 'Cavaliere Elité Lunare',
  LiteHero.slimeBlu: 'Slime Blu',
  LiteHero.vampiro: 'Vampiro',
  LiteHero.reGoblin: 'Re Goblin',
  LiteHero.pollo: 'Pollo di Brace',
  LiteHero.polloMeccanico: 'Pollo Meccanico',
  LiteHero.vesanybel: 'Vesanybel',
  LiteHero.aerovyr: 'Aerovyr',
  LiteHero.vedettaEiva: 'Vedetta Eiva',
  LiteHero.raganella: 'Raganella del Muschio',
  LiteHero.pipistrello: 'Pipistrello di Pece',
  LiteHero.guardiaSolare: 'Guardia Solare',
  LiteHero.eliteSolare: 'Guardia Elité Solare',
  LiteHero.guardianoSolare: 'Guardiano Solare',
  LiteHero.aberrazioneSolare: 'Aberrazione d’Oro e Marmo',
  LiteHero.demoneMinore: 'Demone Minore',
  LiteHero.demoneIntermedio: 'Demone Intermedio',
  LiteHero.demoneMaggiore: 'Demone Maggiore Prediletto',
  LiteHero.diavolo: 'Diavolo delle Cinque Fiamme',
  LiteHero.ragnoSaldatore: 'Ragno Saldatore',
  LiteHero.rasvyr: 'Rasvyr',
  LiteHero.lupoDiVaitern: 'Lupo Lunare di Vaitern',
  LiteHero.pysciwarden: 'Pysciwarden',
  LiteHero.gablyn: 'Gablyn',
  LiteHero.funerys: 'Funerys',
  LiteHero.moscaCampana: 'Mosca Campana',
  LiteHero.solrel: 'Solrel',
  LiteHero.armadilloCorazzato: 'Armadillo Corazzato',
  LiteHero.pustryth: 'Pustryth',
  LiteHero.assassino: 'Assassino',
  LiteHero.scostubanditoErrato: 'Scostubandito errato',
  LiteHero.scostubanditoVeteranoErrato: 'Scostubandito veterano dell’errato',
  LiteHero.lusierTre: 'Lusier III',
  LiteHero.fabbro: 'Fabbro',
  LiteHero.brigantePet: 'Brigante dei pet',
  LiteHero.hires: 'Hires',
};
const liteWeaponLabels = {
  LiteWeapon.boomerang: 'Boomerang in legno',
  LiteWeapon.chakram: 'Chakram d’Iridio',
  LiteWeapon.spadaScudo: 'Spada e scudo',
  LiteWeapon.guanti: 'Guanti d’arme giganti',
  LiteWeapon.arco: 'Arco iniziale',
  LiteWeapon.scettro: 'Scettro magico',
  LiteWeapon.falceRunica: 'Falce runica',
  LiteWeapon.doppieLame: 'Doppie lame',
  LiteWeapon.carabinaImpulsi: 'Carabina a impulsi',
  LiteWeapon.piccaOssidiana: 'Picca d’ossidiana',
  LiteWeapon.balestraRunica: 'Balestra runica',
  LiteWeapon.fucileScostubandito: 'Fucile Scostubandito',
};
const liteBiomeLabels = {
  LiteBiome.campo: 'Campo Scostubanditi',
  LiteBiome.foresta: 'Foresta e radura',
  LiteBiome.dungeon: 'Regno Sotterraneo',
  LiteBiome.postea: 'Postea · Officina runica',
  LiteBiome.deserto: 'Deserto Divoratore',
  LiteBiome.orea: 'Orea Zalira',
};
const _posteaArtwork =
    'assets/oculum/theme_stories/webp/kingi_wrong_future_canon_20261119_f_cd1a4468.webp';
const _heroArtwork = 'assets/oculum/lite/personaggi-inchiostro.png';
const _weaponDetails = {
  LiteWeapon.boomerang: '+5 Danni · andata e ritorno',
  LiteWeapon.chakram: '+9 Danni · 9 m · andata e ritorno · 0,32 s',
  LiteWeapon.spadaScudo: '+6 Danni · +6 Scudo · +1 Difesa',
  LiteWeapon.guanti: '+10 Danni · mischia',
  LiteWeapon.arco: '+3 Danni · 10 m · 12 frecce',
  LiteWeapon.scettro: 'Attacco arcano · +15% ai Danni magici',
  LiteWeapon.falceRunica: 'Mischia · fendente ampio e richiamo',
  LiteWeapon.doppieLame: 'Mischia · due colpi rapidi e spostamento',
  LiteWeapon.carabinaImpulsi: 'Distanza · proiettile di energia runica',
  LiteWeapon.piccaOssidiana: '+9 Danni · affondo stretto da 4,3 m',
  LiteWeapon.balestraRunica: '+12 Danni · quadrello runico da 11 m',
  LiteWeapon.fucileScostubandito:
      '+5 Danni · tiro da 12 m o calcio del fucile da vicino',
};
String _gearDetail(LiteWeapon weapon) =>
    _weaponDetails[weapon] ??
    '+${weapon.damageBonus} Danni · ${weapon.technique}';
const _difficultyLabels = {
  LiteDifficulty.moltoFacile: 'Molto facile',
  LiteDifficulty.facile: 'Facile',
  LiteDifficulty.medio: 'Medio',
  LiteDifficulty.difficile: 'Difficile',
  LiteDifficulty.oculum: 'Oculum',
};

class _SetupHeroRoster extends StatefulWidget {
  const _SetupHeroRoster({
    required this.available,
    required this.selected,
    required this.onSelected,
  });

  final List<LiteHero> available;
  final LiteHero selected;
  final ValueChanged<LiteHero> onSelected;

  @override
  State<_SetupHeroRoster> createState() => _SetupHeroRosterState();
}

class _SetupHeroRosterState extends State<_SetupHeroRoster> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchable = widget.available.length > 8;
    final matches = widget.available.where(
      (hero) =>
          !searchable ||
          liteHeroLabels[hero]!.toLowerCase().contains(_query) ||
          hero.name.toLowerCase().contains(_query),
    );
    final choices = Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final hero in matches)
          ChoiceChip(
            label: Text(liteHeroLabels[hero]!),
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            visualDensity: const VisualDensity(horizontal: -1),
            selected: widget.selected == hero,
            onSelected: (_) => widget.onSelected(hero),
          ),
      ],
    );
    if (!searchable) return choices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          onChanged: (text) =>
              setState(() => _query = text.trim().toLowerCase()),
          decoration: InputDecoration(
            labelText: 'Cerca un personaggio',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Azzera la ricerca',
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 5),
        if (matches.isEmpty)
          const Text('Nessun personaggio sbloccato corrisponde alla ricerca.')
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 128),
            child: Scrollbar(
              controller: _scroll,
              child: SingleChildScrollView(controller: _scroll, child: choices),
            ),
          ),
      ],
    );
  }
}

class OculumLitePage extends StatefulWidget {
  const OculumLitePage({
    super.key,
    this.openRoom,
    this.openTctRoom,
    this.suspendUpdates = false,
  });

  final bool suspendUpdates;

  final Future<void> Function(int slot)? openRoom;
  final Future<void> Function(int slot)? openTctRoom;

  @override
  State<OculumLitePage> createState() => _OculumLitePageState();
}

class _OculumLitePageState extends State<OculumLitePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _gameFocus = FocusNode(debugLabel: 'Oculum RL arena');
  final _seed = TextEditingController();
  final _name = TextEditingController(text: 'Duplicatore');
  final _held = <LogicalKeyboardKey>{};
  final _slots = List<OculumLiteSaveSlot?>.filled(
    oculumLiteSaveSlotCount,
    null,
  );
  final _unreadable = <int>{};
  final _recovered = <int>{};
  Future<void> _writes = Future<void>.value();
  SharedPreferences? _preferences;
  OculumLiteSaveStore? _saveStore;
  late final Ticker _ticker;
  final _arenaFrame = ValueNotifier<int>(0);
  bool _wellPreviewOpen = false;
  final _audio = OculumLiteAudio();
  late final _alerts = LiteAlertPresenter(
    play: _audio.playAlert,
    playSpatial: _audio.playSpatialAlert,
    stop: _audio.stopAlert,
    speaking: () => _audio.alertSpeaking,
  );
  Duration? _lastFrame;
  Duration _lastHudCheck = Duration.zero;
  Object? _shownHud;
  double _saveTime = 0;
  Object? _checkpoint;
  bool _paused = false;
  bool _foreground = true;
  LiteRun? _merchantRun;
  bool _showSettings = false;
  bool _mapOpen = false;
  bool _attributePanelOpen = false;
  bool _inventoryGridOpen = false;
  bool _touchWalk = false;
  bool _busy = false;
  bool _openingRoom = false;
  final _updates = OculumRlUpdates();
  bool _restartingForUpdate = false;
  String? _attemptedUpdate;
  int? _activeSlot;
  int? _setupSlot;
  bool _replaceActiveSetup = false;
  LiteHero _hero = LiteHero.evasore;
  LiteWeapon _weapon = LiteWeapon.arco;
  LiteWeapon get _startingWeapon => _hero.startingWeapon(
    _weapon,
    assassinTactical: _setupFinish == LiteInkFinish.tattica,
  );
  LiteDifficulty _difficulty = LiteDifficulty.medio;
  static const _seedRangeHint = 'Inserisci un seed da 0 a 2.147.483.647.';
  int? get _setupSeed {
    final seed = int.tryParse(_seed.text.trim());
    return seed != null && seed >= 0 && seed <= 0x7fffffff ? seed : null;
  }

  LiteCompanion? _starterPet;
  List<LiteCompanion> get _starterPets {
    final seed = _setupSeed;
    if (seed == null) return const [];
    return LitePets.starterOffers(
      _progress.discoveredPets,
      LiteBiome.startingZone(seed),
      seed,
    );
  }

  OculumLiteAppearance _look = const OculumLiteAppearance();
  bool _usesCustomAttributes = false;
  LiteInkFinish _inkFinish = LiteInkFinish.canonica;
  LiteInkFinish get _setupFinish =>
      _inkFinish == LiteInkFinish.tattica && _hero != LiteHero.assassino
      ? LiteInkFinish.canonica
      : _inkFinish;
  OculumLiteAppearance get _selectedLook =>
      (_hero == LiteHero.duplicatore
              ? _look
              : oculumLiteDefaultAppearance(_hero))
          .copyWith(inkFinish: _setupFinish);
  Point<double> _touchDirection = const Point(0, 0);
  bool _pointerAiding = false;
  Point<double>? _aim;
  String? _storageMessage;
  String? _checkpointMessage;
  bool _saveFailed = false;
  bool _progressSaveFailed = false;
  final _slotProgress = List.filled(
    oculumLiteSaveSlotCount,
    const OculumLiteProgress(),
  );
  int _selectedProgressSlot = 0;
  OculumLiteProgress get _progress =>
      _slotProgress[_setupSlot ?? _activeSlot ?? _selectedProgressSlot];

  static const _progressSaveWarning =
      'Impossibile aggiornare gli sblocchi o la memoria IA. La partita è disponibile.';

  static final _gameTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xffc39b68),
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: const Color(0xff141117),
    fontFamily: 'Poppins',
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xff1b151d),
      titleTextStyle: TextStyle(
        fontFamily: 'Garamond',
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: Color(0xffebd2ad),
      ),
    ),
    useMaterial3: true,
  );

  OculumLiteSaveSlot? get _active {
    final index = _activeSlot;
    return index == null ? null : _slots[index];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_step);
    _updates.addListener(_maybeRestartForUpdate);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_active == null) return;
    if (_foreground) {
      _syncTicker();
      return;
    }
    _clearMovement();
    setState(() => _paused = true);
    _syncTicker();
    unawaited(_save());
  }

  @override
  Future<AppExitResponse> didRequestAppExit() async {
    if (_active == null) {
      await _writes;
      return AppExitResponse.exit;
    }
    _clearMovement();
    setState(() => _paused = true);
    _syncTicker();
    return await _save() ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  @override
  void dispose() {
    unawaited(_save());
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _alerts.dispose();
    _audio.dispose();
    _updates.dispose();
    _arenaFrame.dispose();
    _gameFocus.dispose();
    _seed.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final store = await OculumLiteSaveStore.open();
      final preferences = store.preferences;
      final entries = await Future.wait(
        List.generate(_slots.length, store.read),
      );
      final progression = await Future.wait([
        for (var i = 0; i < _slots.length; i++) store.readSlotProgress(i),
      ]);
      if (!mounted) return;
      if (entries.any(
        (entry) =>
            entry.save?.run.enemies.any(
              (enemy) => enemy.kind == LiteEnemyKind.arconte,
            ) ==
            true,
      )) {
        unawaited(
          precacheImage(OculumLiteArena.archonArt, context, onError: (_, _) {}),
        );
      }
      _unreadable.clear();
      _recovered.clear();
      for (var i = 0; i < _slots.length; i++) {
        final entry = entries[i];
        _slots[i] = entry.save;
        if (entry.unreadable) _unreadable.add(i);
        if (entry.recovered) _recovered.add(i);
        _slotProgress[i] = progression[i];
      }
      setState(() {
        _preferences = preferences;
        _saveStore = store;
        _audio.restorePreferences(preferences);
        _storageMessage = null;
      });
      if (!widget.suspendUpdates) _updates.start(preferences);
    } on Object {
      if (!mounted) return;
      setState(
        () => _storageMessage = 'Impossibile aprire i salvataggi di Oculum RL.',
      );
    }
  }

  Future<bool> _save([int? index]) async {
    final slot = index ?? _activeSlot;
    final store = _saveStore;
    if (slot == null || store == null || _slots[slot] == null) return true;
    try {
      final value = _slots[slot]!.encode();
      final carried = _slots[slot]!.run.supply.carriedId;
      final promised = _slots[slot]!.run.supply.promised;
      final run = _slots[slot]!.run;
      final enemyMemory = run.enemyMemoryCheckpoint;
      final observed = const OculumLiteProgress().recordRun(run);
      final characterId = _grimoireId(run.hero, slot, run.customAttributes);
      final layout = run.grimoireConfigured() ? run.grimoireSlots() : null;
      final task = _writes.then((_) async {
        await store.write(slot, value);
        final previousProgress = _slotProgress[slot];
        final progress = previousProgress
            .record(
              observed.bestClearedFloor,
              observed.unlockedHeroes,
              pets: observed.discoveredPets,
              slimeCounters: observed.slimeCounters,
              milestones: observed.milestoneFloors,
              megaPolloDefeated: observed.megaPolloDefeated,
              raysertchScientistVictory: observed.raysertchScientistVictory,
              ghostVictories: observed.ghostVictories,
            )
            .recordGrimoire(
              observed.grimoire.learnedArts,
              characterId: characterId,
              hero: run.hero,
              slots: layout,
            );
        final progressSaved = await store.writeRunProgress(
          slot,
          run,
          progress: progress,
          observed: observed,
          carried: carried,
          promised: promised,
          enemyMemory: enemyMemory,
        );
        final progressSaveFailed = !progressSaved;
        if (mounted &&
            (!identical(progress, previousProgress) ||
                _progressSaveFailed != progressSaveFailed)) {
          final rewards = progressSaveFailed
              ? const <LiteUnlockNotice>[]
              : liteNewUnlocks(
                  previousProgress,
                  progress,
                  (hero) => liteHeroLabels[hero]!,
                );
          setState(() {
            _slotProgress[slot] = progress;
            _progressSaveFailed = progressSaveFailed;
          });
          showLiteUnlocks(context, rewards);
        }
      });
      _writes = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
      await task;
      if (mounted && (_recovered.contains(slot) || _saveFailed)) {
        setState(() {
          _recovered.remove(slot);
          _saveFailed = false;
          _storageMessage = null;
        });
      }
      return true;
    } on Object {
      // Leave the last valid slot available if the platform write fails.
    }
    if (mounted) {
      setState(() {
        _saveFailed = true;
        _checkpointMessage = null;
        _storageMessage =
            'Salvataggio non riuscito. Riprova dal menu di pausa.';
      });
    }
    return false;
  }

  Future<void> _saveNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    final saved = await _save();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _checkpointMessage = saved ? 'Partita salvata.' : null;
    });
  }

  void _saveInventoryChange(bool Function() change) {
    if (_active?.run.soloOpenFrozen == true || !change()) return;
    setState(() => _checkpointMessage = null);
    unawaited(_save());
  }

  void _showPets() {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Compagni · Salvataggio ${_selectedProgressSlot + 1}'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final pet in LiteCompanion.values)
                if (pet.discovery case final condition?)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _progress.discoveredPets.contains(pet)
                          ? Icons.pets
                          : Icons.lock_outline,
                    ),
                    title: Text(pet.label),
                    subtitle: Text(condition),
                  ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showProgress() async {
    final store = _saveStore;
    if (store == null) return;
    final index = _selectedProgressSlot;
    String? failure;
    var buying = false;
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, redraw) => AlertDialog(
          scrollable: true,
          title: Text('Potenziamenti · Salvataggio ${index + 1}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Sigilli disponibili · ${_progress.unspent}'),
              Text(
                'Ottieni un Sigillo al primo completamento di ognuno di questi piani: ${LiteRun.sigilFloors.join(', ')}.',
              ),
              if (failure != null) Text(failure!),
              for (final upgrade in LitePermanentUpgrade.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(upgrade.label),
                  subtitle: Text(
                    'Grado ${_progress.upgrades[upgrade] ?? 0}/${LitePermanentUpgrade.maxRank} · ${upgrade.bonusPerRank} per grado nelle nuove run',
                  ),
                  trailing: TextButton(
                    onPressed: buying || _progress.buy(upgrade) == null
                        ? null
                        : () async {
                            final next = _progress.buy(upgrade);
                            if (buying || next == null) return;
                            redraw(() => buying = true);
                            try {
                              await _writes;
                              await store.writeSlotProgress(index, next);
                              if (mounted) {
                                setState(() {
                                  _slotProgress[index] = next;
                                  _progressSaveFailed = false;
                                });
                              }
                              failure = null;
                            } on Object {
                              failure = 'Acquisto non salvato.';
                            }
                            if (context.mounted) redraw(() => buying = false);
                          },
                    child: const Text('1 Sigillo'),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: buying ? null : () => Navigator.pop(dialog),
              child: const Text('Chiudi'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSetup(int index, {bool replaceActive = false}) {
    final previous = _slots[index];
    setState(() {
      _activeSlot = null;
      _selectedProgressSlot = index;
      _setupSlot = index;
      _replaceActiveSetup = replaceActive;
      _seed.text = (previous?.run.seed ?? Random().nextInt(0x7fffffff))
          .toString();
      final previousHero = previous?.run.hero ?? LiteHero.evasore;
      _hero = _slotProgress[index].canPlay(previousHero)
          ? previousHero
          : LiteHero.evasore;
      _weapon = _progress.startingWeapons.contains(previous?.startingWeapon)
          ? previous!.startingWeapon
          : LiteWeapon.arco;
      _starterPet = null;
      _difficulty = previous?.run.difficulty ?? LiteDifficulty.medio;
      final wasDuplicator = previous?.run.hero == LiteHero.duplicatore;
      _usesCustomAttributes = wasDuplicator && previous!.run.customAttributes;
      _name.text = wasDuplicator ? previous!.name : 'Duplicatore';
      _inkFinish = previous?.appearance.inkFinish ?? LiteInkFinish.canonica;
      _look = wasDuplicator
          ? previous!.appearance
          : const OculumLiteAppearance();
      _storageMessage = null;
    });
    _syncTicker();
  }

  void _cancelSetup() {
    if (_busy) return;
    setState(() => _setupSlot = null);
  }

  Future<void> _newRun() async {
    final index = _setupSlot;
    if (index == null ||
        _busy ||
        _unreadable.contains(index) ||
        !_slotProgress[index].canPlay(_hero))
      return;
    final previous = _slots[index];
    if (previous != null && !previous.run.finished && !_replaceActiveSetup)
      return;
    final seed = _setupSeed;
    if (seed == null) return;
    final biome = LiteBiome.startingZone(seed);
    final pet = _starterPet;
    final starterPet = _starterPets.contains(pet) ? pet : null;
    setState(() {
      _busy = true;
      _storageMessage = null;
    });
    LiteRestMemory? memory;
    try {
      memory = await _saveStore?.readRestMemory(slot: index);
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _storageMessage = 'Impossibile leggere il ricordo della Veggente.';
      });
      return;
    }
    if (!mounted) return;
    if (previous?.run case final previousRun?
        when previousRun.ghostVictories.isNotEmpty) {
      try {
        await _saveStore?.recordSlotRunReceipt(
          index,
          previousRun.slimeCreditId,
          const OculumLiteProgress().recordRun(previousRun),
        );
        _slotProgress[index] = _slotProgress[index].recordRun(previousRun);
      } on Object {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _storageMessage =
              'Impossibile salvare le vittorie del tentativo precedente.';
        });
        return;
      }
    }
    if (!mounted) return;
    if (_hero == LiteHero.cavaliereLunare) {
      await showOculumLunarPrologue(context);
      if (!mounted) return;
    }
    final runId = 'solo-${DateTime.now().microsecondsSinceEpoch}';
    LiteEnemyMemoryCheckpoint? enemyMemory;
    var archiveUnavailable = false;
    try {
      enemyMemory = await _saveStore?.prepareEnemyMemory(
        index,
        runId,
        _hero,
        _usesCustomAttributes,
        _difficulty,
      );
    } on Object {
      archiveUnavailable = true;
    }
    if (!mounted) return;
    final characterId = _grimoireId(_hero, index, _usesCustomAttributes);
    final grimoire = _progress.grimoire;
    _slots[index] = OculumLiteSaveSlot(
      run:
          LiteRun(
              seed: seed,
              explorationRoutes: true,
              suspendedRoutes: true,
              compassChambers: true,
              canonicalEncounters: true,
              cyclicFloorEncounters: true,
              bossShieldRules: true,
              rareRevivalSites: true,
              progressId: runId,
              hero: _hero,
              customAttributes: _usesCustomAttributes,
              assassinTactical: _setupFinish == LiteInkFinish.tattica,
              allowGlue: _progress.discoveredPets.contains(
                LiteCompanion.goblinColla,
              ),
              allowMechanicalChicken: _progress.canPlay(LiteHero.pollo),
              weapon: _startingWeapon,
              difficulty: _difficulty,
              biome: biome,
              upgrades: _progress.upgrades,
            )
            ..startEnemyMemory(enemyMemory)
            ..restoreProfileGhostVictories(_slotProgress[index].ghostVictories)
            ..restoreProfileGrimoire(
              grimoire.learnedArts,
              grimoire.hasLoadout(characterId, _hero) ||
                      _hero == LiteHero.duplicatore
                  ? grimoire.loadoutFor(characterId, _hero).actions
                  : null,
            ),
      name: _hero == LiteHero.duplicatore && _name.text.trim().isNotEmpty
          ? _name.text.trim()
          : liteHeroLabels[_hero]!,
      appearance: _selectedLook,
      attempt: (previous?.attempt ?? 0) + 1,
      startingWeapon: _startingWeapon,
      startingBiome: biome,
    );
    _slots[index]!.run.carryRaysertchVictory(
      _progress.raysertchScientistVictory,
    );
    if (starterPet != null) _slots[index]!.run.bringStarterPet(starterPet);
    if (memory != null) _slots[index]!.run.carryRestMemory(memory);
    final saved = await _save(index);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) {
      _enter(index);
      if (archiveUnavailable) {
        setState(() {
          _checkpointMessage = 'Archivio IA illeggibile. Memoria temporanea per questo tentativo.';
        });
      }
    } else {
      setState(() => _slots[index] = previous);
    }
  }

  void _enter(int index) {
    _slots[index]!.run
      ..allowMechanicalChicken = _slotProgress[index].canPlay(LiteHero.pollo)
      ..restoreProfileGhostVictories(_slotProgress[index].ghostVictories);
    setState(() {
      _selectedProgressSlot = index;
      _activeSlot = index;
      _setupSlot = null;
      _paused = false;
      _showSettings = false;
      _aim = null;
      _saveTime = 0;
      _checkpoint = _checkpointValues(_slots[index]!.run);
      _checkpointMessage = _recovered.contains(index)
          ? 'Partita recuperata dalla copia di sicurezza.'
          : null;
    });
    _syncTicker();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _activeSlot != null) _gameFocus.requestFocus();
    });
  }

  Future<void> _leaveRun() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _paused = true;
    });
    _clearMovement();
    _syncTicker();
    final saved = await _save();
    if (!mounted) return;
    if (!saved) {
      setState(() => _busy = false);
      return;
    }
    setState(() {
      _busy = false;
      _activeSlot = null;
    });
    _maybeRestartForUpdate();
  }

  Future<void> _setupNewRunFromSettings() async {
    final index = _activeSlot;
    if (index == null || _busy) return;
    setState(() => _busy = true);
    final saved = await _save(index);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) _showSetup(index, replaceActive: true);
  }

  Future<void> _retry() async {
    final old = _active;
    final index = _activeSlot;
    if (old == null || index == null || !old.run.finished || _busy) return;
    setState(() => _busy = true);
    final saved = await _save(index);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) _showSetup(index);
  }

  void _step(Duration elapsed) {
    final previous = _lastFrame;
    _lastFrame = elapsed;
    final run = _active?.run;
    if (previous == null ||
        run == null ||
        _paused ||
        _busy ||
        run.shopOpen ||
        run.finished) {
      return;
    }
    final dt = min(
      .05,
      (elapsed - previous).inMicroseconds / Duration.microsecondsPerSecond,
    );
    if (dt <= 0) return;
    bool held(LogicalKeyboardKey first, LogicalKeyboardKey second) =>
        _held.contains(first) || _held.contains(second);
    final moveX =
        (held(LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight)
            ? 1.0
            : 0.0) -
        (held(LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft)
            ? 1.0
            : 0.0);
    final moveY =
        (held(LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown)
            ? 1.0
            : 0.0) -
        (held(LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp) ? 1.0 : 0.0);
    final movement = Point<double>(
      moveX + _touchDirection.x,
      moveY + _touchDirection.y,
    );
    final wasCaptured = run.inBanditEscape;
    final hadRevivalToken = run.supply.token;
    final previousFieldPhase = run.fieldEvent?.phase;
    run.advanceFrame(
      dt,
      move: movement,
      walk:
          _touchWalk ||
          held(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.controlRight),
    );
    _audio.combatSounds(run);
    _audio.burstSound(run, 0);
    _audio.banditSpottingSound(run, 0);
    _alerts.update(run, viewerId: 0, playing: !run.finished);
    _arenaFrame.value++;
    _saveTime += dt;
    if (run.finished ||
        wasCaptured != run.inBanditEscape ||
        hadRevivalToken != run.supply.token ||
        (previousFieldPhase == LiteFieldEventPhase.active &&
            run.fieldEvent?.phase != previousFieldPhase) ||
        _saveTime >= 5) {
      _saveTime = 0;
      unawaited(_save());
    }
    if (run.finished ||
        elapsed - _lastHudCheck >= const Duration(milliseconds: 83)) {
      _lastHudCheck = elapsed;
      final checkpoint = _checkpointValues(run);
      if (_checkpoint != checkpoint) {
        _checkpoint = checkpoint;
        if (_saveTime > 0) {
          _saveTime = 0;
          unawaited(_save());
        }
      }
      _audio.update(run, playing: !run.finished);
      final hud = _hudValues(run);
      if (_shownHud != hud) {
        _shownHud = hud;
        setState(() {});
      }
    }
    if (run.finished) _syncTicker();
  }

  Object _checkpointValues(LiteRun run) => (
    run.inDesertEye,
    run.solarPhase,
    run.solarStairs,
    run.realm,
    run.actRoom,
    run.thirdRoom,
    run.secretDepth,
    run.powerWellClaimed,
    run.provokedFaunaRooms,
    run.stage,
    run.stageClear,
    run.ghostVictories.length,
    run.level,
    run.ownedWeapons.length,
    run.heldPropCharges(),
    run.revivalEyeCharges,
    run.vampireCoffinOpened,
    Object.hashAll(run.clones.map((ally) => (ally.id, ally.down))),
  );

  Object _hudValues(LiteRun run) {
    final quests = run.quests;
    return (
      run.floorWingTerrainAt(run.position),
      run.hp.ceil(),
      run.maxHp.ceil(),
      run.oculum.floor(),
      run.maxOculum.ceil(),
      run.shield.ceil(),
      run.floorOculumWard().ceil(),
      run.obser,
      run.eyeSymbolsOf(),
      run.level,
      run.weapon,
      run.dodgeCharges,
      run.message,
      run.finished,
      run.stage,
      run.finalBossPhase,
      run.arenaEvent?.notice,
      run.campFork,
      run.quietSteps,
      run.powerOffers.length,
      run.stageClear && run.hasPortalNearby,
      run.thirdThresholdFor(),
      run.canOpenShop,
      run.restStationNearby(),
      run.ghostBodyAttackName(),
      run.canUseGhostBodyOpen(),
      run.canEnterBossRush,
      run.arrows,
      run.reloading,
      run.openRoomsRemaining(),
      run.soloOpenFrozen,
      run.canOpenVampireCoffin(),
      run.vampireCoffinOpened,
      run.canRecruitWildPet() ? run.wildPetEncounter?.species : null,
      (run.vampireCoffinPosition?.distanceTo(run.position) ?? 4) < 3.5,
      run.canOpenFloorChest(),
      run.canUseFieldEvent() ||
              run.fieldEvent?.phase == LiteFieldEventPhase.active
          ? run.fieldEvent?.command
          : null,
      run.nearLooseRock(),
      run.heldProp(),
      run.heldPropCharges(),
      run.revivalEyeCharges,
      run.revivalEyePosition?.distanceTo(run.position).floor().clamp(0, 4),
      run.weaponArtCooldown.ceil(),
      run.banditRounds,
      run.banditDodgeReady,
      run.trialSecondsLeft,
      run.blockResistance.ceil(),
      run.blocking,
      run.fallenAllyNearby != null,
      (run.rescueProgress * 20).floor(),
      run.reloadingDuringRescue,
      Object.hashAll(
        run.clones
            .where((ally) => ally.companion != null)
            .map((ally) => (ally.id, ally.hp.ceil(), ally.down)),
      ),
      Object.hashAll(run.combatWeaponSlots()),
      Object.hashAll([
        for (var slot = 0; slot < liteScrollKeys.length; slot++)
          if (run.combatScrollAt(slot) case final item?)
            (
              slot,
              item,
              run.combatScrollCopies(item),
              run.combatScrollAvailable(slot),
            ),
      ]),
      run.learnedScrolls.length,
      quests[0].current,
      quests[1].current,
      quests[2].current,
    );
  }

  void _clearMovement() {
    _active?.run.setAttackHeld(false);
    _held.clear();
    _touchDirection = const Point(0, 0);
    _pointerAiding = false;
    _active?.run.endRescue();
    _active?.run.setBlocking(false);
  }

  void _syncTicker() {
    final run = _active?.run;
    final playing =
        run != null &&
        !_paused &&
        !_mapOpen &&
        !_attributePanelOpen &&
        !_inventoryGridOpen &&
        !_busy &&
        !run.finished &&
        !run.shopOpen;
    final shopping =
        _foreground &&
        run != null &&
        !run.finished &&
        (identical(run, _merchantRun) || run.shopOpen && !_paused);
    _audio.update(run, playing: playing, shopping: shopping);
    _alerts.update(run, viewerId: 0, playing: playing);
    if (playing == _ticker.isActive) return;
    _lastFrame = null;
    _lastHudCheck = Duration.zero;
    if (playing) {
      _shownHud = null;
      _ticker.start();
    } else {
      _ticker.stop();
      _arenaFrame.value++;
    }
  }

  Point<double> _targetFor(LiteRun run) =>
      _aim ?? run.position + const Point<double>(1, 0);

  Point<double> _dashTargetFor(LiteRun run) =>
      run.usesSuspendedFloor ? _aim ?? run.position : _targetFor(run);

  void _closeShop(LiteRun run) {
    _audio.stopMerchantGreeting();
    setState(run.closeShop);
    _syncTicker();
    _gameFocus.requestFocus();
  }

  bool _ghostBodyInteraction(LiteRun run) =>
      run.canUseGhostBodyRest() ||
      run.restStationNearby() != null ||
      run.canOpenShop ||
      run.hasPortalNearby;

  KeyEventResult _keyEvent(FocusNode _, KeyEvent event) {
    final run = _active?.run;
    if (run == null) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (event is KeyDownEvent) run.wakeIdleScene();
    if (key == LogicalKeyboardKey.keyF) {
      if (event is KeyUpEvent || event is KeyDownEvent) {
        if (event is KeyUpEvent || !run.soloOpenFrozen) {
          setState(() => run.setBlocking(event is KeyDownEvent && !_paused));
        }
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyR && run.isGhost()) {
      if (event is KeyDownEvent && !_paused && !run.shopOpen) {
        if (run.hasControlledGhostBody() && _ghostBodyInteraction(run)) {
          unawaited(_interact(run));
        } else {
          setState(run.tapGhostPossession);
        }
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyR && event is KeyUpEvent) {
      _releaseRescue(run);
      return KeyEventResult.handled;
    }
    const motion = [
      LogicalKeyboardKey.keyW,
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyS,
      LogicalKeyboardKey.keyD,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.controlRight,
    ];
    if (motion.contains(key)) {
      if (event is KeyUpEvent) {
        _held.remove(key);
      } else if (!_paused && !run.shopOpen) {
        _held.add(key);
      }
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.keyI && !run.finished) {
      unawaited(_openInventoryGrid(run));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (run.shopOpen) {
        _closeShop(run);
        if (key == LogicalKeyboardKey.escape) _togglePause(showSettings: true);
      } else {
        _togglePause(showSettings: key == LogicalKeyboardKey.escape);
      }
      return KeyEventResult.handled;
    }
    if (_paused || run.shopOpen || run.finished) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      run.dash(_dashTargetFor(run));
      return KeyEventResult.handled;
    }
    if (run.soloOpenFrozen) return KeyEventResult.handled;
    final point = _targetFor(run);
    final grimoireSlot = liteGrimoireKeyboardSlot(key);
    if (grimoireSlot >= 0 && run.grimoireConfigured()) {
      run.useGrimoire(grimoireSlot, point);
    } else if (key == LogicalKeyboardKey.keyC &&
        run.hero == LiteHero.assassino) {
      _saveInventoryChange(() => run.toggleAssassinBox());
    } else if (key == LogicalKeyboardKey.space) {
      _saveInventoryChange(() => run.useOpen(point));
    } else if (key == LogicalKeyboardKey.keyE) {
      _saveInventoryChange(() => run.useLearnedArt(point));
    } else if (key == LogicalKeyboardKey.keyZ && run.extraArt() != null) {
      _saveInventoryChange(() => run.useLearnedArt(point, null, true));
    } else if (key == LogicalKeyboardKey.keyG) {
      _saveInventoryChange(() => run.useWeaponArt(_targetFor(run)));
    } else if (key == LogicalKeyboardKey.keyQ &&
        run.hero == LiteHero.reGoblin) {
      _saveInventoryChange(run.royalCall);
    } else if (key == LogicalKeyboardKey.keyQ &&
        run.hero == LiteHero.slimeBlu) {
      _saveInventoryChange(() => run.slimeDash(point));
    } else if (key == LogicalKeyboardKey.keyV) {
      _saveInventoryChange(() => run.special(point));
    } else if (key == LogicalKeyboardKey.keyB &&
        run.hero == LiteHero.lusierTre) {
      _saveInventoryChange(run.callSolarRetinue);
    } else if (key == LogicalKeyboardKey.keyB &&
        run.hero == LiteHero.scostubandito) {
      _saveInventoryChange(() => run.throwBanditBomb(point));
    } else if (key == LogicalKeyboardKey.digit4) {
      run.switchWeapon();
    } else if (key == LogicalKeyboardKey.keyR) {
      if (!_tryRescue(run)) unawaited(_interact(run));
    } else {
      const scrollKeys = [
        LogicalKeyboardKey.keyQ,
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
      ];
      final which = scrollKeys.indexOf(key);
      if (which < 0) return KeyEventResult.ignored;
      run.castScroll(which, point);
    }
    return KeyEventResult.handled;
  }

  static String _grimoireId(LiteHero hero, int slot, bool custom) =>
      custom ? 'solo-custom:' + slot.toString() : 'hero:' + hero.name;

  void _useGrimoireOrDefault(LiteRun run, int slot, Point<double> target) {
    run.wakeIdleScene();
    if (run.isGhost()) {
      if (slot == 0) {
        run.ghostPunch(target);
      } else {
        run.ghostTalent(target);
      }
    } else if (slot == 0 && run.hasLooseRock()) {
      run.attack(target);
    } else if (run.grimoireConfigured()) {
      run.useGrimoire(slot, target);
    } else if (slot == 0) {
      run.attack(target);
    } else {
      run.special(target);
    }
  }

  Future<void> _openGrimoire(LiteRun run) async {
    final wasPaused = _paused;
    if (!wasPaused) _togglePause();
    try {
      await showOculumLiteGrimoire(
        context,
        run: run,
        onAssign: (slot, action) =>
            _saveInventoryChange(() => run.assignGrimoire(slot, action)),
      );
    } finally {
      if (mounted && !wasPaused && _paused) _togglePause();
    }
  }

  Future<void> _openInventoryGrid(LiteRun run) async {
    bool canEdit() =>
        identical(_active?.run, run) && !run.finished && !run.soloOpenFrozen;
    if (_inventoryGridOpen || !canEdit()) return;
    _inventoryGridOpen = true;
    _clearMovement();
    _syncTicker();
    bool changeInventory(bool Function() action) {
      var changed = false;
      _saveInventoryChange(() => changed = action());
      if (changed) _arenaFrame.value++;
      return changed;
    }

    try {
      await showLiteInventoryGrid(
        context,
        refresh: _arenaFrame,
        read: run.inventoryGrid,
        canEdit: canEdit,
        onPlace: (item, destination) =>
            changeInventory(() => run.placeInventoryItem(item, destination)),
        onDrop: (item) => changeInventory(() => run.dropInventoryItem(item)),
        onPickUp: (id) => changeInventory(() => run.pickUpInventoryDrop(id)),
        readQuickSlots: run.quickSlots,
        onQuickWeapon: (slot, item) =>
            changeInventory(() => run.assignQuickWeapon(slot, item)),
        onQuickScroll: (item) =>
            changeInventory(() => run.assignQuickScroll(item)),
      );
    } finally {
      _inventoryGridOpen = false;
      if (mounted) {
        _syncTicker();
        _gameFocus.requestFocus();
      }
    }
  }

  void _togglePause({bool showSettings = false}) {
    _clearMovement();
    setState(() {
      _paused = !_paused;
      _showSettings = showSettings && _paused;
      if (!_paused) _checkpointMessage = null;
    });
    _syncTicker();
    if (_paused) unawaited(_save());
    if (!_paused) _gameFocus.requestFocus();
  }

  void _adjustAudio(VoidCallback apply) {
    setState(apply);
    _audio.applyVolumes();
    _syncTicker();
  }

  void _saveAudio() {
    final settings = _preferences;
    if (settings == null) return;
    unawaited(
      settings.setDouble(
        OculumLiteAudio.preferenceKey('musica'),
        _audio.musicVolume,
      ),
    );
    unawaited(
      settings.setDouble(
        OculumLiteAudio.preferenceKey('effetti'),
        _audio.effectsVolume,
      ),
    );
    unawaited(
      settings.setBool(OculumLiteAudio.preferenceKey('muto'), _audio.muted),
    );
  }

  Future<void> _interact(LiteRun run) async {
    if (_paused || run.finished || run.shopOpen) return;
    if (run.banditRopes() > 0 ||
        run.gripRemaining() > 0 ||
        run.canChallengeBaghest) {
      _saveInventoryChange(run.interact);
      return;
    }
    if (run.canOpenVampireCoffin()) {
      _saveInventoryChange(run.openVampireCoffin);
      return;
    }
    if (run.canRecruitWildPet()) {
      _saveInventoryChange(run.recruitWildPet);
      return;
    }
    if (run.canOpenFloorChest()) {
      _saveInventoryChange(run.openFloorChest);
      return;
    }
    if (run.canUseFieldEvent()) {
      _saveInventoryChange(run.useFieldEvent);
      return;
    }
    if (run.nearLooseRock()) {
      _saveInventoryChange(run.pickUpLooseRock);
      return;
    }
    if (run.canSpeakToVampire()) {
      _togglePause();
      final pact = await showLiteVampirePact(context);
      if (!mounted) return;
      if (pact != null) _saveInventoryChange(() => run.acceptVampirePact(pact));
      _togglePause();
      return;
    }
    if (run.canSpeakToReysercth()) {
      final choice = await _visitMerchant(
        run,
        () => showLiteReysercth(context, run),
      );
      if (!mounted) return;
      if (choice != null) {
        _saveInventoryChange(() => run.acceptReysercthMod(choice, null));
      }
      return;
    }
    if (run.canEnterBossRush) {
      _saveInventoryChange(run.enterBossRush);
      _gameFocus.requestFocus();
      return;
    }
    if (run.canSpeakToBountyHunter()) {
      final contract = await _visitMerchant(
        run,
        () => showLiteBountyHunter(context, run),
      );
      if (!mounted) return;
      if (contract != null) {
        _saveInventoryChange(() => run.hireBounty(contract));
      }
      return;
    }
    if (run.canSpeakToRarePetVendor()) {
      final buy = await _visitMerchant(
        run,
        () => showLiteRarePetVendor(context, run),
      );
      if (!mounted) return;
      if (buy == true) _saveInventoryChange(run.buyRarePet);
      return;
    }
    if (run.canSpeakToPetTrader()) {
      final trade = await _visitMerchant(
        run,
        () => showLitePetTrader(context, run),
      );
      if (!mounted) return;
      if (trade != null) {
        _saveInventoryChange(() => run.tradePet(trade.$1, trade.$2));
      }
      return;
    }
    if (run.restStationNearby() case final station?) {
      await _openRestHub(run, station: station);
      return;
    }
    if (run.canChooseActTwo) {
      _saveInventoryChange(() => run.enterSecondAct(run.seededRealm));
      _gameFocus.requestFocus();
      return;
    }
    if ((run.inBanditEscape || run.inDesertEye) && run.hasPortalNearby) {
      _saveInventoryChange(run.advance);
      _aim = null;
      return;
    }
    if (run.inThirdAct && run.hasPortalNearby) {
      _saveInventoryChange(
        run.inSecretAct ? run.advanceSecretAct : run.advanceThirdAct,
      );
      _aim = null;
      return;
    }
    if (run.nextActTwoRoom && run.hasPortalNearby) {
      _saveInventoryChange(run.advanceActTwo);
      _aim = null;
      return;
    }
    if (run.canEnterSolarDungeon) {
      _saveInventoryChange(run.enterSolarDungeon);
      _aim = null;
      return;
    }
    if (run.solarBossWaiting && run.hasPortalNearby) {
      _saveInventoryChange(run.enterSolarBoss);
      _aim = null;
      return;
    }
    if (!run.stageClear || !run.hasPortalNearby) {
      final hadRistoro = run.restUsed;
      setState(() => run.interact());
      if (!hadRistoro && run.restUsed) unawaited(_save());
      if (run.shopOpen) _clearMovement();
      _syncTicker();
      return;
    }
    if (run.awaitsRestHub) {
      _saveInventoryChange(run.enterRestHub);
      _aim = null;
      return;
    }
    _togglePause();
    final destination = await chooseOculumLiteRoute(
      context,
      run,
      fixedDestination: true,
    );
    if (!mounted) return;
    final changed = destination != null && run.advance(destination);
    setState(() {
      _aim = null;
      _paused = false;
    });
    _syncTicker();
    _gameFocus.requestFocus();
    if (changed) {
      _checkpoint = _checkpointValues(run);
      _saveTime = 0;
      unawaited(_save());
    }
  }

  Future<void> _openAttributes(LiteRun run) async {
    if (_attributePanelOpen || run.soloOpenFrozen) return;
    _attributePanelOpen = true;
    _clearMovement();
    _syncTicker();
    try {
      await showLiteAttributePanel(
        context,
        refresh: _arenaFrame,
        read: () => (
          scores: run.attributesOf(),
          freePoints: run.customAttributes ? run.freeAttributePoints() : null,
          canSpend: !run.finished && !run.hostDown,
        ),
        onSpend: (attribute) => _saveInventoryChange(() {
          if (!run.spendAttributePoint(attribute)) return false;
          _arenaFrame.value++;
          return true;
        }),
      );
    } finally {
      _attributePanelOpen = false;
      if (mounted) {
        _syncTicker();
        _gameFocus.requestFocus();
      }
    }
  }

  Future<void> _openEyeSymbols(LiteRun run) async {
    _togglePause();
    await showLiteEyeSymbolsPanel(
      context,
      read: () => (run: run, fighter: null, canAct: true),
      buy: (upgrade) =>
          _saveInventoryChange(() => run.buyEyeRelicUpgrade(upgrade)),
    );
    if (!mounted) return;
    _togglePause();
    _gameFocus.requestFocus();
  }

  Future<void> _openRelics(LiteRun run) async {
    _togglePause();
    await showLiteActRelics(
      context,
      read: () => (run: run, canEdit: run.stageClear),
      take: (relic, _) => _saveInventoryChange(() => run.takeActRelic(relic)),
      move: (index, direction, _) =>
          _saveInventoryChange(() => run.moveActRelic(index, direction)),
    );
    if (!mounted) return;
    _togglePause();
    _gameFocus.requestFocus();
  }

  Future<T> _visitMerchant<T>(LiteRun run, Future<T> Function() open) async {
    final wasPaused = _paused;
    _merchantRun = run;
    if (!wasPaused) {
      _togglePause();
    } else {
      _syncTicker();
    }
    try {
      return await open();
    } finally {
      _merchantRun = null;
      _audio.stopMerchantGreeting();
      if (mounted && identical(_active?.run, run)) {
        if (_foreground && !wasPaused && _paused) {
          _togglePause();
        } else {
          _syncTicker();
        }
      }
    }
  }

  Future<void> _openRestHub(LiteRun run, {LiteRestStation? station}) =>
      _visitMerchant(
        run,
        () => showLiteRestHub(
          context,
          world: () => run,
          initialStation: station,
          openInventory: () => unawaited(_openInventoryGrid(run)),
          playVoice: _audio.playMerchantGreeting,
          buy: (item) => _saveInventoryChange(() => run.buyRestItem(item)),
          buyTemper: (offer) =>
              _saveInventoryChange(() => run.buyWeaponTemper(offer.stamp)),
          buyExpansion: (offer) => _saveInventoryChange(
            () => run.buyInventoryExpansion(offer.rank, offer.arena),
          ),
          buySignature: (item) =>
              _saveInventoryChange(() => run.buySignature(item)),
          equipWeapon: (item) =>
              _saveInventoryChange(() => run.equipFromForge(item)),
          fuseWeapons: (primary, secondary) =>
              _saveInventoryChange(() => run.fuseWeapons(primary, secondary)),
          splitWeapons: () => _saveInventoryChange(run.splitWeapons),
          equip: (item) => _saveInventoryChange(() => run.equipRestArt(item)),
          remember: (item) =>
              _saveInventoryChange(() => run.rememberRestItem(item)),
          exchange: () => _saveInventoryChange(run.exchangeLunarPiece),
        ),
      );

  bool _tryRescue(LiteRun run) {
    if (_paused ||
        run.finished ||
        run.shopOpen ||
        (run.banditRopes() > 0 || run.gripRemaining() > 0) ||
        run.canOpenVampireCoffin() ||
        run.fallenAllyNearby == null) {
      return false;
    }
    setState(() => run.beginRescue());
    return true;
  }

  void _releaseRescue(LiteRun run) {
    if (run.rescuing) setState(run.endRescue);
  }

  Widget? _contextAction(LiteRun run) {
    final String label;
    if (run.banditRopes() > 0) {
      label = 'Premi R · Corde: ${run.banditRopes()}';
    } else if (run.gripRemaining() > 0) {
      label = 'Premi R · Presa di Baghest: ${run.gripRemaining()}';
    } else if (run.canChallengeBaghest) {
      label = 'R · Sfida Baghest';
    } else if (run.rescuing) {
      final progress = (run.rescueProgress * 100).floor();
      label = run.reloadingDuringRescue
          ? 'Soccorso e ricarica $progress%'
          : 'Soccorso $progress%';
    } else if (run.canOpenVampireCoffin()) {
      label = 'R · Apri la bara';
    } else if (run.fallenAllyNearby != null) {
      label = 'Tieni R · Soccorri';
    } else if (run.canRecruitWildPet()) {
      label = 'R · Avvicina ${run.wildPetEncounter!.species.label}';
    } else if (run.canOpenFloorChest()) {
      label = 'R · Apri il baule';
    } else if (run.canUseFieldEvent()) {
      label = run.fieldEvent!.command;
    } else if (run.nearLooseRock()) {
      label = 'R · Raccogli l’oggetto';
    } else if (run.canSpeakToVampire()) {
      label = 'R · Parla col Vampiro';
    } else if (run.canSpeakToReysercth()) {
      label = 'R · $liteResertchWorkshopLabel';
    } else if (run.canEnterBossRush) {
      label = 'R · Entra nella Boss Rush';
    } else if (run.canSpeakToBountyHunter()) {
      label = 'R · Cacciatore di taglie';
    } else if (run.canSpeakToRarePetVendor()) {
      label = 'R · Parla con la Brigante dei pet';
    } else if (run.canSpeakToPetTrader()) {
      label = 'R · Parla col Bandito dei pet';
    } else if (run.restStationNearby() case final station?) {
      label = station == LiteRestStation.forge && run.partyHasSmith
          ? 'R · Usa la forgia'
          : 'R · Parla con ${run.restStationName(station)}';
    } else if (run.canEnterSolarDungeon) {
      label = 'R · Scendi le scale d’oro';
    } else if (run.solarBossWaiting && run.hasPortalNearby) {
      label = 'R · Sfida il Guardiano Solare';
    } else if (run.canChooseActTwo) {
      label = 'R · Entra nell’Atto II';
    } else if (run.inBanditEscape && run.hasPortalNearby) {
      label = 'R · Prosegui la fuga';
    } else if (run.inDesertEye && run.hasPortalNearby) {
      label = 'R · Ritorna al Deserto Divoratore';
    } else if (run.inThirdAct && run.hasPortalNearby) {
      label = run.inSecretAct
          ? 'R · Prossimo piano segreto'
          : 'R · Prossima sala dell’Atto III';
    } else if (run.nextActTwoRoom && run.hasPortalNearby) {
      label = 'R · Prosegui nell’Atto II';
    } else if (run.hasPortalNearby) {
      label = run.awaitsRestHub
          ? 'R · Entra nella Sala di ristoro'
          : 'R · Attraversa';
    } else if (run.canUseAnnexArenaGate()) {
      label = 'R · Entra nell’arena';
    } else if (run.canRest) {
      label = 'R · Ristoro';
    } else if (run.canOpenShop) {
      label = 'R · Mercante';
    } else if (run.weapon == LiteWeapon.pistolaRicognitore &&
        run.pistolRounds() < run.pistolCapacity()) {
      label = run.pistolReloading()
          ? 'Pistola · Ricarica…'
          : 'R · Ricarica pistola';
    } else if (run.hasBow() && run.arrows < LiteRun.bowCapacity) {
      label = run.reloading ? 'Ricarica…' : 'R · Ricarica';
    } else {
      return null;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _pointerAiding = _tryRescue(run),
      onTapCancel: () {
        _releaseRescue(run);
        _pointerAiding = false;
      },
      onTap: () {
        if (!_pointerAiding &&
            (run.fallenAllyNearby == null || run.canOpenVampireCoffin())) {
          unawaited(_interact(run));
        }
        _releaseRescue(run);
        _pointerAiding = false;
      },
      child: IgnorePointer(child: _action(label, () {})),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = _active;
    return Theme(
      data: _gameTheme,
      child: PopScope(
        canPop: active == null && _setupSlot == null,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (active != null) {
            unawaited(_leaveRun());
          } else if (_setupSlot != null) {
            _cancelSetup();
          }
        },
        child: Scaffold(
          appBar: active != null
              ? null
              : AppBar(
                  title: const Text('Oculum RL'),
                  leading: _setupSlot == null
                      ? null
                      : IconButton(
                          onPressed: _busy ? null : _cancelSetup,
                          tooltip: 'Annulla',
                          icon: const Icon(Icons.arrow_back),
                        ),
                  actions: [
                    if (_setupSlot == null && kIsWeb)
                      const _OculumRlDownloads(),
                    if (_setupSlot == null &&
                        _updates.supported &&
                        !widget.suspendUpdates)
                      IconButton(
                        tooltip: 'Aggiornamenti',
                        onPressed: _showUpdates,
                        icon: const Icon(Icons.system_update_alt_outlined),
                      ),
                    IconButton(
                      tooltip: 'Impostazioni audio',
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => StatefulBuilder(
                          builder: (context, refresh) => AlertDialog(
                            scrollable: true,
                            title: const Text('Audio'),
                            content: _audioSettings(refresh: refresh),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Chiudi'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                  ],
                ),
          body: SafeArea(
            child: active == null
                ? _setupSlot == null
                      ? _lobby()
                      : _setup()
                : Focus(
                    focusNode: _gameFocus,
                    autofocus: true,
                    onKeyEvent: _keyEvent,
                    onFocusChange: (hasFocus) {
                      if (!hasFocus) _clearMovement();
                    },
                    child: _fight(active),
                  ),
          ),
        ),
      ),
    );
  }

  bool get _safeToRestart =>
      _activeSlot == null &&
      _setupSlot == null &&
      !_openingRoom &&
      !_busy &&
      (ModalRoute.of(context)?.isCurrent ?? false);

  void _maybeRestartForUpdate() {
    final ready = _updates.ready;
    if (!mounted ||
        widget.suspendUpdates ||
        !_updates.automatic ||
        ready == null ||
        _attemptedUpdate == '$ready' ||
        !_safeToRestart) {
      return;
    }
    unawaited(_restartForUpdate());
  }

  Future<void> _restartForUpdate() async {
    if (_restartingForUpdate || !_safeToRestart) return;
    _restartingForUpdate = true;
    _attemptedUpdate = '${_updates.ready}';
    final navigator = Navigator.of(context);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text('Riavvio Oculum RL'),
            content: Text('Sto verificando l’avvio della nuova versione.'),
          ),
        ),
      ),
    );
    await _writes;
    final started = await _updates.launch();
    if (started) {
      exitForOculumRlUpdate();
      return;
    }
    if (!mounted) return;
    navigator.pop();
    _restartingForUpdate = false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'La nuova versione non si è avviata. Puoi continuare a giocare.',
        ),
      ),
    );
  }

  Future<void> _showUpdates() async {
    final restart = await showDialog<bool>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: _updates,
        builder: (context, _) => AlertDialog(
          title: const Text('Aggiornamenti'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${_updates.edition.label} · $oculumRlVersion'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aggiornamenti automatici'),
                value: _updates.automatic,
                onChanged: _updates.setAutomatic,
              ),
              if (_updates.message case final message?) Text(message),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _updates.checking ? null : _updates.check,
              child: const Text('Controlla ora'),
            ),
            if (_updates.ready != null)
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Riavvia ora'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Chiudi'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (restart == true) {
      await _restartForUpdate();
    } else {
      _maybeRestartForUpdate();
    }
  }

  Future<void> _openTctModes() async {
    final online = await showDialog<bool>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Tutti contro tutti'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Locale con controller'),
          ),
          if (widget.openTctRoom != null)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Stanza online'),
            ),
        ],
      ),
    );
    if (!mounted || online == null) return;
    if (online) {
      await widget.openTctRoom!(_selectedProgressSlot);
    } else {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => OculumLiteTctLocalPage(
            profiles: List.unmodifiable(_slotProgress),
            initialProfile: _selectedProgressSlot,
            heroNames: liteHeroLabels,
          ),
        ),
      );
    }
    if (mounted) _maybeRestartForUpdate();
  }

  Widget _lobby() {
    final firstFree = List.generate(
      _slots.length,
      (i) => i,
    ).where((i) => _slots[i] == null && !_unreadable.contains(i)).firstOrNull;
    final primaryStyle = FilledButton.styleFrom(
      foregroundColor: const Color(0xff21151d),
      backgroundColor: const Color(0xffe6be83),
      minimumSize: const Size(0, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    );
    final modeStyle = OutlinedButton.styleFrom(
      foregroundColor: const Color(0xfff0e2ee),
      backgroundColor: const Color(0xff251d32),
      side: const BorderSide(color: Color(0xff63516c)),
      minimumSize: const Size(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    );
    final toolStyle = TextButton.styleFrom(
      foregroundColor: const Color(0xffe5cda9),
      alignment: AlignmentDirectional.centerStart,
      minimumSize: const Size(0, 48),
    );
    final play = FilledButton.icon(
      key: const ValueKey('oculum-lite-play'),
      style: primaryStyle,
      onPressed: _saveStore == null || firstFree == null
          ? null
          : () => _showSetup(firstFree),
      icon: const Icon(Icons.play_arrow),
      label: const Text('Gioca subito'),
    );
    final modes = [
      if (widget.openRoom != null)
        OutlinedButton.icon(
          style: modeStyle,
          onPressed: _openingRoom || _saveStore == null
              ? null
              : () async {
                  setState(() => _openingRoom = true);
                  try {
                    await widget.openRoom!(_selectedProgressSlot);
                    if (mounted) await _load();
                  } finally {
                    if (mounted) {
                      setState(() => _openingRoom = false);
                      _maybeRestartForUpdate();
                    }
                  }
                },
          icon: const Icon(Icons.groups_outlined),
          label: const Text('Online'),
        ),
      OutlinedButton.icon(
        key: const ValueKey('oculum-lite-tct'),
        style: modeStyle.copyWith(
          backgroundColor: const WidgetStatePropertyAll(Color(0xff302030)),
          side: const WidgetStatePropertyAll(
            BorderSide(color: Color(0xff735163)),
          ),
        ),
        onPressed: _saveStore == null ? null : _openTctModes,
        icon: const Icon(Icons.sports_martial_arts),
        label: const Text('Tutti contro tutti'),
      ),
    ];
    final saves = DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xff1a1521),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xff4a3b4e)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Salvataggi',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontFamily: 'Garamond',
                        fontWeight: FontWeight.w700,
                        color: const Color(0xffebd2ad),
                      ),
                    ),
                  ),
                  Expanded(
                    child: DropdownButton<int>(
                      value: _selectedProgressSlot,
                      isDense: true,
                      isExpanded: true,
                      items: [
                        for (var i = 0; i < _slots.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              'Sblocchi · Slot ${i + 1}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _busy || _saveStore == null
                          ? null
                          : (index) {
                              if (index != null) {
                                setState(() => _selectedProgressSlot = index);
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < _slots.length; i++) ...[
              const Divider(height: 1, color: Color(0xff3d3040)),
              _slotTile(i),
            ],
          ],
        ),
      ),
    );
    final tools = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton.icon(
          style: toolStyle,
          onPressed:
              _saveStore == null || _unreadable.contains(_selectedProgressSlot)
              ? null
              : _showProgress,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text('Potenziamenti permanenti'),
        ),
        TextButton.icon(
          style: toolStyle,
          onPressed: _saveStore == null ? null : _showPets,
          icon: const Icon(Icons.pets),
          label: const Text('Compagni'),
        ),
        const Divider(height: 14, color: Color(0xff3d3040)),
        if (_saveStore != null)
          TextButton.icon(
            style: toolStyle,
            onPressed: _busy ? null : _reviewRunUnlocks,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Verifica gli sblocchi'),
          ),
        TextButton.icon(
          style: toolStyle.copyWith(
            foregroundColor: const WidgetStatePropertyAll(Color(0xffe7a5a9)),
          ),
          onPressed: _saveStore == null || _busy ? null : _deleteRuns,
          icon: const Icon(Icons.delete_sweep_outlined),
          label: const Text('Cancella tutti i salvataggi'),
        ),
      ],
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(.65, -.88),
          radius: 1.12,
          colors: [Color(0xff231b30), Color(0xff100e18)],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1056),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 740;
              final padding = wide ? 28.0 : 14.0;
              return ListView(
                padding: EdgeInsets.fromLTRB(padding, padding, padding, 28),
                children: [
                  _lobbyCover(wide: wide),
                  SizedBox(height: wide ? 16 : 12),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 4, child: play),
                        for (final mode in modes) ...[
                          const SizedBox(width: 12),
                          Expanded(flex: 3, child: mode),
                        ],
                      ],
                    )
                  else ...[
                    play,
                    for (final mode in modes) ...[
                      const SizedBox(height: 8),
                      mode,
                    ],
                  ],
                  if (_saveStore == null && _storageMessage == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(),
                    ),
                  if (_storageMessage case final String message)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(message),
                    ),
                  if (_saveStore == null && _storageMessage != null)
                    TextButton(onPressed: _load, child: const Text('Riprova')),
                  if (_progressSaveFailed) const Text(_progressSaveWarning),
                  SizedBox(height: wide ? 24 : 18),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 7, child: saves),
                        const SizedBox(width: 24),
                        Expanded(flex: 4, child: tools),
                      ],
                    )
                  else ...[
                    saves,
                    const SizedBox(height: 18),
                    tools,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _lobbyCover({required bool wide}) {
    final border = BorderRadius.circular(11);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: border,
        border: Border.all(color: const Color(0xff836345)),
      ),
      child: ClipRRect(
        borderRadius: border,
        child: SizedBox(
          height: wide ? 212 : 164,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xff161223),
                        Color(0xff362641),
                        Color(0xff432b37),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  left: constraints.maxWidth * (wide ? .43 : .15),
                  child: Image.asset(
                    _heroArtwork,
                    fit: BoxFit.cover,
                    alignment: Alignment(.2, wide ? -.68 : -.53),
                    cacheWidth: wide ? 1000 : 640,
                    excludeFromSemantics: true,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      stops: wide ? const [0, .45, .8] : const [0, .27, .73],
                      colors: const [
                        Color(0xfa160f1d),
                        Color(0xc61a1526),
                        Color(0x00161124),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 31 : 17,
                    0,
                    wide ? 31 : 17,
                    wide ? 25 : 16,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(
                        width: 52,
                        child: Divider(height: 1, color: Color(0xffc49766)),
                      ),
                      const SizedBox(height: 9),
                      FittedBox(
                        alignment: AlignmentDirectional.centerStart,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Oculum RL',
                          style: TextStyle(
                            fontFamily: 'Garamond',
                            fontSize: wide ? 70 : 43,
                            height: .98,
                            color: const Color(0xfff5dfb9),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Campagna · 36 piani',
                        style: TextStyle(color: Color(0xffeadac6)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteRuns([int? index]) async {
    final store = _saveStore;
    if (_busy || store == null) return;
    final all = index == null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          all ? 'Cancella tutti i salvataggi' : 'Elimina questo salvataggio',
        ),
        content: Text(
          all
              ? 'Verranno cancellate le partite locali, le copie di sicurezza e i progressi di questo profilo. Tornerai ai personaggi base.'
              : 'Verranno eliminati la partita, gli sblocchi e la copia di sicurezza di questo salvataggio.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(all ? 'Cancella' : 'Elimina'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy) return;
    setState(() => _busy = true);
    try {
      await _writes;
      if (index == null) {
        await store.deleteAllSlots();
      } else {
        await store.deleteSlot(index);
      }
      if (!mounted) return;
      setState(() {
        for (final slot
            in index == null
                ? List.generate(_slots.length, (i) => i)
                : [index]) {
          _slots[slot] = null;
          _slotProgress[slot] = const OculumLiteProgress();
          _unreadable.remove(slot);
          _recovered.remove(slot);
        }
        _progressSaveFailed = false;
        _storageMessage = all
            ? 'Profilo ripristinato ai personaggi base.'
            : 'Salvataggio eliminato.';
      });
    } on Object {
      if (!mounted) return;
      _unreadable.clear();
      _recovered.clear();
      await _load();
      if (mounted)
        setState(
          () => _storageMessage =
              'Eliminazione interrotta. Controlla gli slot rimasti.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewRunUnlocks() async {
    final store = _saveStore;
    if (_busy || store == null) return;
    setState(() => _busy = true);
    final index = _selectedProgressSlot;
    try {
      await _writes;
      final evidence = await store.reviewSlotUnlocks(index);
      if (!mounted) return;
      final removed = LiteHero.values
          .where(
            (hero) =>
                evidence.before.canPlay(hero) && !evidence.after.canPlay(hero),
          )
          .map((hero) => liteHeroLabels[hero]!)
          .toList();
      final removedWeapons = evidence.before.startingWeapons
          .where((item) => !evidence.after.startingWeapons.contains(item))
          .map((item) => item.label)
          .toList();
      final removedPets = evidence.before.discoveredPets
          .difference(evidence.after.discoveredPets)
          .map((pet) => pet.label);
      final missing = [...removed, ...removedWeapons, ...removedPets];
      final apply = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Sblocchi · Salvataggio ${index + 1}'),
          content: SingleChildScrollView(
            child: Text(
              missing.isEmpty
                  ? 'Run verificate: ${evidence.runs}. Gli sblocchi risultano confermati.'
                  : 'Run verificate: ${evidence.runs}. Questi sblocchi non risultano dalle run disponibili: ${missing.join(', ')}. Applica la correzione solo se queste sono le run che vuoi usare per il ricalcolo.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Chiudi'),
            ),
            if (missing.isNotEmpty)
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Applica correzione'),
              ),
          ],
        ),
      );
      if (!mounted || apply != true) return;
      await store.writeSlotProgress(index, evidence.after);
      if (mounted) setState(() => _slotProgress[index] = evidence.after);
    } on Object {
      if (mounted)
        setState(
          () => _storageMessage = 'Impossibile verificare tutti gli sblocchi dai salvataggi disponibili.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _slotTile(int index) {
    final slot = _slots[index];
    final protected = _unreadable.contains(index);
    final progress = _slotProgress[index];
    final hasUnlocks =
        progress.bestClearedFloor >= 0 ||
        progress.unlockedHeroes.isNotEmpty ||
        progress.discoveredPets.isNotEmpty ||
        progress.slimeKills > 0 ||
        !progress.grimoire.isEmpty;
    final icon = Icon(
      slot == null ? Icons.bookmark_border : Icons.bookmark,
      color: const Color(0xffbb9571),
    );
    final title = Text(slot == null ? 'Salvataggio ${index + 1}' : slot.name);
    final subtitle = Text(
      protected
          ? 'Dati illeggibili. Slot preservato.'
          : slot == null
          ? hasUnlocks
                ? 'Progressi online · Nessuna run locale'
                : 'Libero'
          : slot.run.victorious
          ? 'Campagna completata · Tentativo ${slot.attempt}'
          : '${liteBiomeLabels[slot.run.biome]} · Piano ${slot.run.visibleCampaignFloor}/${slot.run.visibleCampaignFloors} · Tentativo ${slot.attempt}'
                '${_recovered.contains(index) ? ' · Copia di sicurezza' : ''}',
    );
    final actions = [
      if (slot == null)
        OutlinedButton(
          onPressed: protected || _saveStore == null || _busy
              ? null
              : () => _showSetup(index),
          child: const Text('Nuova run'),
        )
      else
        FilledButton.tonal(
          onPressed: _busy ? null : () => _enter(index),
          child: const Text('Continua'),
        ),
      if (slot != null || protected || hasUnlocks)
        IconButton(
          tooltip: 'Elimina salvataggio',
          icon: const Icon(Icons.delete_outline),
          onPressed: _busy ? null : () => _deleteRuns(index),
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 430;
        if (!compact || (slot == null && !protected && !hasUnlocks)) {
          return ListTile(
            contentPadding: compact
                ? const EdgeInsets.symmetric(horizontal: 6)
                : null,
            leading: icon,
            title: title,
            subtitle: subtitle,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: actions),
          );
        }
        final text = Theme.of(context).textTheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  icon,
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DefaultTextStyle.merge(
                          style: text.bodyLarge,
                          child: title,
                        ),
                        const SizedBox(height: 3),
                        DefaultTextStyle.merge(
                          style: text.bodySmall?.copyWith(
                            color: const Color(0xffcfbfd0),
                          ),
                          child: subtitle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _setup() {
    final index = _setupSlot!;
    final seed = _setupSeed;
    final biome = seed == null ? null : LiteBiome.startingZone(seed);
    final firstFloorLabel = biome == null
        ? _seedRangeHint
        : 'Primo piano · ${biome.label}';
    final previous = _slots[index];
    final heading = previous == null
        ? 'Nuova run'
        : 'Tentativo ${previous.attempt + 1}';
    final theme = _gameTheme;
    const gold = Color(0xffe6bc89);
    const pale = Color(0xfff4e3cd);
    const muted = Color(0xffceacaa);
    const edge = Color(0xff634047);
    final heroName = _hero == LiteHero.evasore
        ? 'Evasore'
        : liteHeroLabels[_hero]!;
    final roster = Theme(
      data: theme.copyWith(
        chipTheme: theme.chipTheme.copyWith(
          backgroundColor: const Color(0xff211824),
          selectedColor: const Color(0xff603044),
          checkmarkColor: gold,
          side: const BorderSide(color: edge),
          labelStyle: const TextStyle(
            color: pale,
            fontFamily: 'Poppins',
            fontSize: 13,
          ),
        ),
      ),
      child: _SetupHeroRoster(
        available: LiteHero.values.where(_progress.canPlay).toList(),
        selected: _hero,
        onSelected: (hero) => setState(() => _hero = hero),
      ),
    );
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heroName,
          style: theme.textTheme.displaySmall?.copyWith(
            color: pale,
            fontFamily: 'Garamond',
            fontSize: 36,
            fontWeight: FontWeight.w600,
            height: 1.03,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _hero.talentName,
          style: theme.textTheme.titleSmall?.copyWith(color: gold),
        ),
        if (_hero == LiteHero.duplicatore) ...[
          const SizedBox(height: 8),
          Tooltip(
            message: 'Prova aspetto, movimento e attacchi',
            child: OutlinedButton.icon(
              onPressed: _editAppearance,
              icon: const Icon(Icons.palette_outlined),
              label: const Text('Personalizza in 2D'),
            ),
          ),
        ],
      ],
    );
    const field = InputDecoration(
      filled: true,
      fillColor: Color(0xff211824),
      enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: edge)),
      focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: gold)),
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
    final difficulty = DropdownButtonFormField<LiteDifficulty>(
      initialValue: _difficulty,
      decoration: field.copyWith(labelText: 'Difficoltà'),
      items: [
        for (final level in LiteDifficulty.values)
          DropdownMenuItem(
            value: level,
            child: Text(_difficultyLabels[level]!),
          ),
      ],
      onChanged: (level) {
        if (level != null) setState(() => _difficulty = level);
      },
    );
    Widget controls(bool compact) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hero.fixedWeapon == null)
          DropdownButtonFormField<LiteWeapon>(
            isExpanded: true,
            initialValue: _weapon,
            decoration: field.copyWith(labelText: 'Equipaggiamento iniziale'),
            items: [
              for (final weapon in _progress.startingWeapons)
                DropdownMenuItem(
                  value: weapon,
                  child: Text(liteWeaponLabels[weapon] ?? weapon.label),
                ),
            ],
            onChanged: (weapon) {
              if (weapon != null) setState(() => _weapon = weapon);
            },
          ),
        if (compact) ...[
          if (_hero.fixedWeapon == null) const SizedBox(height: 8),
          difficulty,
        ],
        if (_hero == LiteHero.doppelganger)
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.back_hand_outlined),
            title: Text('A mani nude'),
            subtitle: Text(
              'Clic sinistro per attaccare. Cambia mosse quando copi una creatura.',
            ),
          )
        else if (_hero.bodyOnly)
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.pets_outlined),
            title: Text('Armamento naturale'),
            subtitle: Text('Attacca con il corpo, senza equipaggiare un’arma.'),
          )
        else
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _weaponIcon(_startingWeapon),
            title: Text(_gearDetail(_startingWeapon)),
            subtitle: _hero.fixedWeapon != null
                ? Text('${_startingWeapon.label} · Arma iniziale')
                : null,
          ),
        if (!compact) difficulty,
      ],
    );
    final abilityDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Abilità',
          style: theme.textTheme.titleMedium?.copyWith(color: gold),
        ),
        const SizedBox(height: 6),
        Text(switch (_hero) {
          LiteHero.evasore => 'Destro: schivata intangibile. A ogni uccisione, 50% di recuperare il 6% della Vita massima. Trova più pergamene.',
          LiteHero.duplicatore => 'Destro: crea un clone. Costa il 2% della Vita massima e puoi tenere due cloni contemporaneamente.',
          LiteHero.ashley => 'Destro: allunga il braccio a molla e colpisce a 4,2 m. Il pugno infligge 14 Danni base e si ricarica in 3,4 secondi.',
          LiteHero.scostubandito => 'Clic destro · Pugno con 25% di critico. G · Fucile schivata. B · Lancia una bomba (2 Oculum). Lo Scudo respinge i nemici vicini se resiste e si rigenera alla prima rottura del piano.',
          LiteHero.pyrel =>
            'Destro · Palla di fuoco che rimbalza su pareti e nemici.',
          LiteHero.lithra =>
            'Destro · Spezza il terreno in linea e colpisce chi ci sta sopra.',
          LiteHero.luce =>
            'Destro · Affondo a lunga portata. L’Open rinforza lo Scudo.',
          LiteHero.ombra => 'Destro · Scatto intangibile. L’Open mantiene il velo per 3 secondi.',
          LiteHero.veyrth =>
            'Destro · Sfera cava. Con Spazio lanci un anello di sfere.',
          LiteHero.lusierTre => 'Lancia tre carte per attacco. Riserva di 12, recupera 3 carte al secondo. Premi B per evocare due Guardie e un’Elité (5 Oculum). Fino al piano 6, i colpi a segno battono mostri comuni in 1 attacco, Elité in 2 e boss in 3.',
          LiteHero.cavaliereLunare => 'Destro o V evoca due Guardie Lunari. Spada e scudo raddoppiati, Blocco a 300.',
          LiteHero.slimeBlu => 'Q rende invisibile durante lo scatto. Mira da vicino e ripeti il clic destro per mantenere l’assorbimento e recuperare Vita e Oculum.',
          LiteHero.polloMeccanico => 'Tre raggi inseguono i nemici. Clic destro/V spara tre uova meccaniche alle spalle. Spazio ne potenzia le esplosioni.',
          LiteHero.pollo =>
            'Click · Beccata. Destro o V · Tre uova alle spalle.',
          LiteHero.raganella => 'Click · Linguata. Destro o V · Colpo a 4,1 m.',
          LiteHero.pipistrello =>
            'Click · Artigli. Destro o V · Ultrasuono respingente.',
          LiteHero.reGoblin => 'Destro o V · Stordisci con un colpo, recupero 1,8 s. Q · Rialza gli alleati entro 10 m al 50% Vita.',
          LiteHero.vampiro => 'Ogni colpo respinge. Destro per diventare un pipistrello intangibile per 3 s. Spazio scatena la forma di sangue.',
          LiteHero.doppelganger => 'A mani nude. Destro · Mira a un nemico a 7 m per copiarlo. Boss ed eco sono esclusi. Se perdi la forma torni con il 65% della Vita che avevi prima.',
          LiteHero.curatorePeste => 'Destro · Evoca uno scheletro con la falce e uno con l’arco. Le tue uccisioni e quelle degli scheletri recuperano l’8% della Vita massima e 10 Resistenza del blocco.',
          _ => 'Clic destro · ${_hero.talentName}',
        }),
        const SizedBox(height: 8),
        Text(
          'Destro o V per la skill. Spazio · ${_hero.openName} · 5 Oculum. ${_hero.openDescription} '
          'Effetto principale triplicato. Dopo l’uso, si ricarica per due stanze di combattimento.',
        ),
      ],
    );
    final extra = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OculumLiteStarterPetPicker(
          offers: _starterPets,
          selected: _starterPet,
          onChanged: (pet) => setState(() => _starterPet = pet),
        ),
        if (biome == LiteBiome.postea)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                _posteaArtwork,
                height: 132,
                width: double.infinity,
                fit: BoxFit.cover,
                alignment: const Alignment(0, .16),
                cacheWidth: 720,
                semanticLabel: 'Officine di Postea con motori runici',
              ),
            ),
          ),
        TextField(
          controller: _seed,
          enabled: !_busy,
          onChanged: (_) => setState(() {
            if (_setupSeed != null && !_starterPets.contains(_starterPet)) {
              _starterPet = null;
            }
          }),
          decoration: const InputDecoration(labelText: 'Seed'),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Premi ogni cinque piani'),
          children: [
            for (final floor in [5, 10, 15, 20, 25, 30, 35])
              ExpansionTile(
                title: Text('$floor piani superati'),
                children: [
                  for (final reward in liteMilestoneRewards.where(
                    (entry) => entry.floors == floor,
                  ))
                    OculumLiteRewardTile(
                      name:
                          reward.weapon?.label ?? liteHeroLabels[reward.hero]!,
                      detail: reward.difficulty.label,
                      unlocked: _progress.unlocked(reward),
                    ),
                ],
              ),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Achievement personaggi'),
          children: [
            for (final hero in LiteHero.values.where(
              (hero) => hero.unlockHint != null,
            ))
              ListTile(
                leading: Icon(
                  _progress.canPlay(hero)
                      ? Icons.check_circle_outline
                      : Icons.lock_outline,
                ),
                title: Text(liteHeroLabels[hero]!),
                subtitle: Text(
                  hero == LiteHero.slimeBlu
                      ? '${hero.unlockHint!} ${_progress.slimeKills}/10'
                      : hero.unlockHint!,
                ),
              ),
          ],
        ),
      ],
    );
    final start = FilledButton.icon(
      key: const ValueKey('oculum-lite-start-run'),
      onPressed: _busy || seed == null ? null : _newRun,
      style: FilledButton.styleFrom(
        backgroundColor: gold,
        foregroundColor: const Color(0xff221418),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
      ),
      icon: const Icon(Icons.play_arrow),
      label: const Text('Inizia la run'),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomRight,
          colors: [Color(0xff23141e), Color(0xff120e18), Color(0xff0f0c14)],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1056),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final compact = bounds.maxWidth < 710;
              final inset = compact ? 16.0 : 28.0;
              final look = OculumLiteInkFinishPicker(
                selected: _setupFinish,
                assassinTacticalAvailable: _hero == LiteHero.assassino,
                onChanged: (finish) => setState(() => _inkFinish = finish),
              );
              final portraitHeight = compact
                  ? (bounds.maxHeight * .34).clamp(190.0, 260.0).toDouble()
                  : (bounds.maxHeight * .53).clamp(310.0, 420.0).toDouble();
              final closerEvasore =
                  _hero == LiteHero.evasore &&
                  LiteWeapon.starters.contains(_startingWeapon);
              final preview = OculumLiteHeroPreview(
                hero: _hero,
                weapon: _startingWeapon,
                appearance: _selectedLook,
                showClone: _hero == LiteHero.duplicatore,
              );
              final portrait = Container(
                key: const ValueKey('oculum-lite-character-portrait'),
                height: portraitHeight,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  border: Border.all(color: edge),
                  borderRadius: BorderRadius.circular(14),
                  gradient: const RadialGradient(
                    center: Alignment(0, -.18),
                    radius: .9,
                    colors: [
                      Color(0xff6a3545),
                      Color(0xff281722),
                      Color(0xff130f18),
                    ],
                    stops: [0, .56, 1],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x2dffffff)],
                        stops: [.48, 1],
                      ).createShader(bounds),
                      child: Image.asset(
                        'assets/oculum/lite/terreno-campo-tile-ink.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomCenter,
                        cacheWidth: 640,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Semantics(
                      image: true,
                      label: 'Anteprima di $heroName',
                      child: closerEvasore
                          ? Transform.translate(
                              offset: Offset(0, -portraitHeight * .045),
                              child: Transform.scale(
                                scale: 1.18,
                                alignment: Alignment.bottomCenter,
                                child: preview,
                              ),
                            )
                          : preview,
                    ),
                  ],
                ),
              );
              final settings = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identity,
                  SizedBox(height: compact ? 8 : 20),
                  controls(compact),
                ],
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        inset,
                        compact ? 12 : 22,
                        inset,
                        18,
                      ),
                      children: [
                        Text(
                          '$heading · Salvataggio ${index + 1}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Scegli il personaggio',
                          style:
                              (compact
                                      ? theme.textTheme.headlineMedium
                                      : theme.textTheme.displaySmall)
                                  ?.copyWith(
                                    color: pale,
                                    fontFamily: 'Garamond',
                                    fontSize: compact ? 31 : 44,
                                    fontWeight: FontWeight.w600,
                                    height: 1.06,
                                  ),
                        ),
                        if (_replaceActiveSetup)
                          const Text(
                            'Iniziando una nuova run sostituisci questo salvataggio.',
                          ),
                        const SizedBox(height: 10),
                        if (compact) ...[
                          portrait,
                          const SizedBox(height: 12),
                          roster,
                          const SizedBox(height: 10),
                          settings,
                          const SizedBox(height: 16),
                          look,
                          const SizedBox(height: 16),
                          abilityDetails,
                        ] else ...[
                          roster,
                          const SizedBox(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    portrait,
                                    const SizedBox(height: 12),
                                    look,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    settings,
                                    const SizedBox(height: 16),
                                    abilityDetails,
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 20),
                        const Divider(color: edge, height: 1),
                        const SizedBox(height: 6),
                        extra,
                      ],
                    ),
                  ),
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      color: Color(0xff1a111c),
                      border: Border(top: BorderSide(color: edge)),
                    ),
                    child: SafeArea(
                      top: false,
                      minimum: EdgeInsets.fromLTRB(inset, 8, inset, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_storageMessage case final String message)
                            Text(message),
                          if (_progressSaveFailed)
                            const Text(_progressSaveWarning),
                          if (compact) ...[
                            Text(
                              firstFloorLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            start,
                          ] else
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    firstFloorLabel,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: muted,
                                    ),
                                  ),
                                ),
                                start,
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _editAppearance() async {
    final selected = await editOculumLiteAppearance(
      context,
      appearance: _look,
      weapon: _weapon,
      name: _name.text,
    );
    if (!mounted || selected == null) return;
    _name.text = selected.name;
    setState(() {
      _look = selected.appearance;
      _usesCustomAttributes = true;
    });
  }

  void _setActiveInkFinish(LiteInkFinish finish) {
    final slot = _activeSlot;
    final active = _active;
    if (slot == null ||
        active == null ||
        active.run.assassinTactical ||
        finish == LiteInkFinish.tattica ||
        active.appearance.inkFinish == finish) {
      return;
    }
    setState(
      () => _slots[slot] = active.withAppearance(
        active.appearance.copyWith(inkFinish: finish),
      ),
    );
    unawaited(_save(slot));
  }

  Widget _fight(OculumLiteSaveSlot active) => Column(
    children: [
      Expanded(child: _fightArena(active)),
      OculumLiteCommandGuide(run: active.run, cooperative: false),
    ],
  );

  Widget _ghostPossessionOverlay(LiteRun run) => ValueListenableBuilder<int>(
    valueListenable: _arenaFrame,
    builder: (context, _, _) {
      if (!run.isGhost()) return const SizedBox.shrink();
      final possession = run.ghostPossessionStatus();
      final canPossess = possession != null || run.canTapGhostPossession();
      final blockedReason = canPossess
          ? null
          : run.ghostPossessionBlockedReason();
      if (!canPossess && blockedReason == null) return const SizedBox.shrink();
      return Align(
        alignment: const Alignment(0, .28),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: OculumLiteGhostPossession(
            status: possession,
            blockedReason: blockedReason,
            releaseShortcutTaken:
                possession?.controlling == true && _ghostBodyInteraction(run),
            onStabilize: run.canStabilizeGhostBody()
                ? () {
                    _saveInventoryChange(
                      () => run.useLearnedArt(_targetFor(run)),
                    );
                    _gameFocus.requestFocus();
                  }
                : null,
            onTap: () {
              setState(run.tapGhostPossession);
              _gameFocus.requestFocus();
            },
          ),
        ),
      );
    },
  );

  Widget _fightArena(OculumLiteSaveSlot active) {
    final run = active.run;
    final terrain = run.floorWingTerrainAt(run.position);
    final place = terrain == LiteFloorWingTerrain.local
        ? liteBiomeLabels[run.biome]
        : terrain.label;
    final modalOpen = _paused || run.shopOpen || run.finished;
    final blocked = modalOpen || run.soloOpenFrozen;
    final contextualAction = blocked ? null : _contextAction(run);
    final threshold = blocked ? null : run.thirdThresholdFor();
    final isGhost = run.isGhost();
    final possession = isGhost ? run.ghostPossessionStatus() : null;
    final body = possession?.controlling == true ? possession : null;
    final life = body?.bodyLife ?? run.hp;
    final maxLife = body?.bodyMaxLife ?? run.maxHp;
    final bodyOpen = run.ghostBodyOpenName();
    final campaignLength = run.visibleCampaignFloors;
    final encounter = switch (run.encounter) {
      LiteEncounter.ordinary => '',
      LiteEncounter.elite => ' · Élite',
      LiteEncounter.miniBoss => ' · Mini-boss',
      LiteEncounter.boss => ' · Boss',
      LiteEncounter.finalBoss => ' · Finale',
    };
    final bossPhase = run.bossStatus;
    return LayoutBuilder(
      builder: (context, size) {
        final compact =
            size.maxWidth < 680 ||
            defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS;
        return Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              onPointerSignal: (event) {
                if (!blocked &&
                    !run.soloOpenFrozen &&
                    event is PointerScrollEvent &&
                    event.scrollDelta.dy != 0) {
                  setState(
                    () => run.switchWeapon(event.scrollDelta.dy > 0 ? 1 : -1),
                  );
                }
              },
              child: OculumLiteArena(
                run: run,
                view: _arenaFrame,
                appearance: active.appearance,
                onAim: (target) {
                  if (blocked || run.soloOpenFrozen) return;
                  _aim = target;
                  run.lookAt(target);
                },
                onAttack: blocked
                    ? null
                    : (target) {
                        if (run.soloOpenFrozen) return;
                        _gameFocus.requestFocus();
                        if (run.powerWellAt(target)) {
                          unawaited(_showWell(run));
                        } else {
                          _useGrimoireOrDefault(run, 0, target);
                        }
                      },
                onAttackHeld: blocked
                    ? null
                    : (held) => run.setAttackHeld(
                        held &&
                            (!run.grimoireConfigured() ||
                                run.grimoireSlots()[0]?.kind ==
                                    LiteGrimoireActionKind.weapon),
                      ),
                onTalent: blocked
                    ? null
                    : (target) {
                        if (run.soloOpenFrozen) return;
                        _gameFocus.requestFocus();
                        _useGrimoireOrDefault(run, 1, target);
                      },
              ),
            ),
            if (!blocked &&
                (run.hasFloorMap || run.secretRadarChamber() != null))
              Positioned(
                left: 9,
                top: 100,
                child: OculumLiteFloorMap(
                  key: ValueKey(run.inputArena),
                  run: run,
                  tiny: compact,
                  view: _arenaFrame,
                  onOpen: (open) {
                    if (!mounted) return;
                    _mapOpen = open;
                    _clearMovement();
                    _syncTicker();
                    if (!open) _gameFocus.requestFocus();
                  },
                  onMark: () => unawaited(_save()),
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Material(
                color: const Color(0xe61b151d),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${body?.targetName ?? active.name} · $place',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${run.arenaLabel}$encounter$bossPhase'
                              '${run.arenaSpeed > 1 ? ' · Ritmo +${run.arenaSpeedBonus}%' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Vita ${life.ceil()}/${maxLife.ceil()} · Oculum ${run.oculum.floor()}/${run.maxOculum.ceil()} · Scudo ${run.shield.ceil()} · Obser ${run.obser}'
                              '${run.rareFloorBuffRank(LiteRareFloorBuff.scudoOculum) == 0 ? '' : ' · Scudo Oculum ${run.floorOculumWard().ceil()}'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (run.irideHealingVisible())
                              Text(
                                'Iride a Spirale · ${run.irideHealsRemaining()}/3 cure disponibili',
                              ),
                            if (run.heldProp() case final carried?)
                              Text(
                                '${carried.label} · ${run.heldPropCharges()} lanci · Clic sinistro',
                              ),
                            if (run.vampireCoffinPosition case final coffin?
                                when coffin.distanceTo(run.position) < 3.5)
                              Text(
                                run.vampireCoffinOpened
                                    ? 'Bara del Vampiro · Aperta'
                                    : 'Bara del Vampiro · ${run.revivalEyeCharges}/12 cariche',
                              ),
                            if (run.revivalEyePosition case final eye?
                                when eye.distanceTo(run.position) < 3.5)
                              Text(
                                'Occhio di Rinascita · ${run.revivalEyeCharges}/12 cariche'
                                '${run.revivalEyeCanAct ? ' · Calpestalo' : ''}',
                              ),
                            if (run.campFork)
                              const Text(
                                'Nord · Mercante    Sud · Fianco della palizzata',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Color(0xfff2c58d),
                                  fontSize: 11,
                                ),
                              ),
                            if (run.quietSteps)
                              const Text(
                                'Passo silenzioso',
                                style: TextStyle(fontSize: 11),
                              ),
                            if (run.arenaEvent case final event?)
                              Text(
                                event.notice,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xfff1c58b),
                                  fontSize: 11,
                                ),
                              ),
                            if (run.weapon == LiteWeapon.arco)
                              Text(
                                'Frecce ${run.arrows}/${LiteRun.bowCapacity}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            if (run.weapon == LiteWeapon.pistolaRicognitore)
                              Text(
                                run.pistolReloading()
                                    ? 'Pistola · Ricarica…'
                                    : 'Pistola ${run.pistolRounds()}/${run.pistolCapacity()}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            OculumLitePlayerLifeBar(value: life / maxLife),
                          ],
                        ),
                      ),
                      OculumLiteAttributesButton(
                        freePoints: run.customAttributes
                            ? run.freeAttributePoints()
                            : null,
                        onPressed: () => unawaited(_openAttributes(run)),
                      ),
                      IconButton(
                        tooltip: 'Grimorio',
                        onPressed: () => unawaited(_openGrimoire(run)),
                        icon: const Icon(Icons.auto_stories_outlined),
                      ),
                      IconButton(
                        tooltip: 'Inventario e pausa',
                        onPressed: _togglePause,
                        icon: const Icon(Icons.inventory_2_outlined),
                      ),
                      IconButton(
                        tooltip: 'Impostazioni · Esc',
                        onPressed: () => _togglePause(showSettings: true),
                        icon: const Icon(Icons.settings_outlined),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (run.missions.isNotEmpty && !run.finished)
              Positioned(
                top: run.weapon == LiteWeapon.arco ? 92 : 77,
                right: 10,
                child: IgnorePointer(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: compact ? size.maxWidth * .52 : 275,
                    ),
                    child: Material(
                      color: const Color(0xc3221921),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final quest in run.missions)
                              Text(
                                '${quest.complete ? '✓ ' : ''}${quest.name}  ${quest.current}/${quest.target}',
                                style: const TextStyle(fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (!blocked)
              Positioned(
                bottom: 2,
                left: 4,
                right: 4,
                child: Column(
                  children: [
                    OculumLiteAlertSubtitle(presenter: _alerts),
                    if (run.powerOffers.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () => _showPowerOffers(run),
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Scegli un potenziamento'),
                      ),
                    if (run.hasPowerWell && !run.powerWellClaimed)
                      TextButton.icon(
                        onPressed: () => _showWell(run),
                        icon: const Icon(Icons.water_drop_outlined),
                        label: const Text('Offerte del pozzo'),
                      ),
                    OculumLiteCompanionStatus(run: run),
                    OculumLiteTrialStatus(run: run),
                    if (run.fieldEvent case final event?
                        when event.phase == LiteFieldEventPhase.active)
                      Text(
                        event.command,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xfff6ce77)),
                      ),
                    if (run.message.isNotEmpty)
                      Material(
                        color: const Color(0xcc1b151d),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Text(
                            run.message,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (compact)
                          _movementPad()
                        else
                          const SizedBox(width: 6),
                        Flexible(
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 3,
                            runSpacing: 2,
                            children: [
                              if (compact)
                                _action(
                                  isGhost
                                      ? run.ghostBodyAttackName() ??
                                            'Pugno spettrale'
                                      : run.grimoireConfigured()
                                      ? liteGrimoireActionName(
                                          run.grimoireSlots()[0],
                                          run.hero,
                                        )
                                      : 'Attacco',
                                  () => _useGrimoireOrDefault(
                                    run,
                                    0,
                                    _targetFor(run),
                                  ),
                                ),
                              if (compact)
                                _action(
                                  _touchWalk ? 'Cammino ✓' : 'Cammina',
                                  () =>
                                      setState(() => _touchWalk = !_touchWalk),
                                ),
                              if (compact)
                                _action(
                                  isGhost
                                      ? run.ghostTalentName()
                                      : run.grimoireConfigured()
                                      ? liteGrimoireActionName(
                                          run.grimoireSlots()[1],
                                          run.hero,
                                        )
                                      : run.hero.talentName,
                                  () => _useGrimoireOrDefault(
                                    run,
                                    1,
                                    _targetFor(run),
                                  ),
                                ),
                              if (!isGhost || bodyOpen != null)
                                _action(
                                  run.openRoomsRemaining() > 0
                                      ? 'Open · ${run.openRoomsRemaining()} ${run.openRoomsRemaining() == 1 ? 'stanza' : 'stanze'}'
                                      : isGhost
                                      ? 'Spazio · $bodyOpen · ${LiteRun.granSummonCost} Oculum'
                                      : 'Open ${run.openGrade} · ${run.hero.openName}',
                                  (isGhost
                                          ? !run.canUseGhostBodyOpen()
                                          : run.restHub ||
                                                run.openRoomsRemaining() > 0)
                                      ? null
                                      : () => _saveInventoryChange(
                                          () => run.useOpen(_targetFor(run)),
                                        ),
                                ),
                              if (run.hero == LiteHero.lusierTre)
                                _action(
                                  'B · Scorta · ${run.supply.lusierCards}/12 carte',
                                  () => _saveInventoryChange(
                                    run.callSolarRetinue,
                                  ),
                                ),
                              if (run.hero == LiteHero.scostubandito)
                                _action(
                                  run.banditRounds > 0
                                      ? 'Infusi · ${run.banditRounds}'
                                      : 'Fucile schivata · G',
                                  () => _saveInventoryChange(
                                    run.banditRifleSkill,
                                  ),
                                ),
                              if (run.hero == LiteHero.scostubandito)
                                _action(
                                  run.bombCooldown > 0
                                      ? 'Bomba · ${run.bombCooldown.ceil()} s'
                                      : 'Bomba · B',
                                  () => _saveInventoryChange(
                                    () => run.throwBanditBomb(_targetFor(run)),
                                  ),
                                ),
                              OculumLiteBlockControl(
                                resistance: run.blockResistance,
                                capacity: run.maxBlockResistance,
                                briganteHits: run.hero == LiteHero.brigantePet
                                    ? run.briganteGuardHits()
                                    : null,
                                active: run.blocking,
                                exposed: run.blockExposed,
                                onHeld: (held) =>
                                    setState(() => run.setBlocking(held)),
                              ),
                              if (compact)
                                _action(
                                  'Scatto',
                                  () => run.dash(_dashTargetFor(run)),
                                ),
                              if (run.hero == LiteHero.assassino)
                                _action(
                                  run.assassinBoxActive
                                      ? 'C · Esci dal cespuglio'
                                      : 'C · Mimetizzati nel cespuglio',
                                  () => _saveInventoryChange(
                                    () => run.toggleAssassinBox(),
                                  ),
                                ),
                              if (run.hero == LiteHero.reGoblin)
                                _action(
                                  'Richiamo reale · Q',
                                  () => _saveInventoryChange(run.royalCall),
                                ),
                              if (run.hero == LiteHero.slimeBlu)
                                _action(
                                  'Scia invisibile · Q',
                                  () => run.slimeDash(_targetFor(run)),
                                ),
                              if (run.hero != LiteHero.doppelganger)
                                for (var i = 0; i < liteScrollKeys.length; i++)
                                  if (run.grimoireConfigured()
                                      ? run.grimoireSlots()[i + 2] != null
                                      : run.combatScrollAt(i) != null)
                                    _scrollAction(run, i),
                              if (run.hasActiveWeaponTechnique() &&
                                  run.hero != LiteHero.scostubandito)
                                Tooltip(
                                  message: '3 Oculum · recupero 4,2 s',
                                  child: FilledButton.tonal(
                                    onPressed: run.weaponArtCooldown > 0
                                        ? null
                                        : () => _saveInventoryChange(
                                            () => run.useWeaponArt(
                                              _targetFor(run),
                                            ),
                                          ),
                                    child: Text(
                                      run.weaponArtCooldown > 0
                                          ? 'G · ${run.weaponArtCooldown.ceil()} s'
                                          : 'G · ${run.weaponArtLabel()}',
                                    ),
                                  ),
                                ),
                              if (run.activeArt() case final art?
                                  when !run.restHub)
                                _action(
                                  'E · ${art.label}',
                                  () => _saveInventoryChange(
                                    () => run.useLearnedArt(_targetFor(run)),
                                  ),
                                ),
                              if (run.extraArt() case final art?
                                  when !run.restHub)
                                _action(
                                  'Z · ${art.label}',
                                  () => _saveInventoryChange(
                                    () => run.useLearnedArt(
                                      _targetFor(run),
                                      null,
                                      true,
                                    ),
                                  ),
                                ),
                              if (run.posteaOrganizationInteraction()
                                  case final action?)
                                _action(
                                  action.label,
                                  () => _saveInventoryChange(
                                    run.interactPosteaOrganization,
                                  ),
                                ),
                              if (run.restStationNearby() case final station?
                                  when run.restHub)
                                _action(
                                  'Botteghe',
                                  () => _openRestHub(run, station: station),
                                ),
                              if (run.eyeSymbolsOf() > 0 ||
                                  run.secretRelics().isNotEmpty)
                                _action(
                                  'Simboli degli Occhi · ${run.eyeSymbolsOf()}',
                                  () => _openEyeSymbols(run),
                                ),
                              if (run.canClaimActRelic ||
                                  run.actRelics.isNotEmpty)
                                _action('Reliquie', () => _openRelics(run)),
                              if (!run.usesSuspendedFloor && run.nearDashPad())
                                _action(
                                  'Shift · Aggancia la pedana',
                                  () => run.dash(_dashTargetFor(run)),
                                ),
                              if (threshold != null)
                                OculumLiteThresholdOmen(room: threshold),
                              ?contextualAction,
                              if (compact && run.canSwitchCombatWeapon())
                                _action(
                                  'Cambia arma',
                                  () => run.switchWeapon(),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (!compact)
                      Text(
                        '${liteWeaponLabels[run.weapon] ?? run.weapon.label} · WASD movimento · clic attacco · '
                        'destro/V talento · Spazio Open · F blocco · G arma · Ctrl cammina · Shift scatto · E Art'
                        '${run.banditDodgeReady ? ' · Prossimo scatto intangibile' : ''}'
                        '${run.hero == LiteHero.evasore ? ' · Schivate ${run.dodgeCharges}' : ''}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ),
              ),
            if (compact && !modalOpen && run.soloOpenCanResume)
              Positioned(
                bottom: 2,
                left: 4,
                right: 4,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _movementPad(),
                    _action('Scatto', () => run.dash(_dashTargetFor(run))),
                  ],
                ),
              ),
            if (!blocked) _ghostPossessionOverlay(run),
            if (modalOpen)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Card(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                run.canEnterThirdAct
                                    ? 'L’Arconte è caduto'
                                    : run.victorious
                                    ? 'Campagna completata'
                                    : run.dead
                                    ? 'Fine della run'
                                    : run.shopOpen
                                    ? 'Mercante'
                                    : _showSettings
                                    ? 'Impostazioni'
                                    : 'Inventario',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              if (_storageMessage case final String message)
                                Text(message),
                              if (_checkpointMessage case final String message)
                                Text(message),
                              if (_progressSaveFailed)
                                const Text(_progressSaveWarning),
                              if (!run.finished)
                                Text(
                                  'Livello ${run.level} · EXP ${run.exp} · Ascension Dust ${run.ascensionDust} · Obser ${run.obser}',
                                ),
                              if (run.finished) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      run.victorious
                                          ? Icons.workspace_premium_outlined
                                          : Icons.route_outlined,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${run.difficulty.label} · ${run.milestoneFloors}/$campaignLength piani superati',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: (run.milestoneFloors / campaignLength)
                                      .clamp(0.0, 1.0),
                                  semanticsLabel: 'Piani superati',
                                ),
                                const SizedBox(height: 12),
                                Text(run.message),
                                const SizedBox(height: 6),
                                Text(
                                  '${active.name} · Livello ${run.level} · Seed ${run.seed}',
                                ),
                                Text(
                                  '${run.exp} EXP · ${run.ascensionDust} Ascension Dust · ${run.obser} Obser',
                                ),
                                const SizedBox(height: 8),
                                if (run.canEnterSecretAct)
                                  FilledButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _saveInventoryChange(() {
                                            if (!run.enterSecretAct()) {
                                              return false;
                                            }
                                            _aim = null;
                                            _syncTicker();
                                            return true;
                                          }),
                                    child: const Text(
                                      'Apri il varco dei 33 piani segreti',
                                    ),
                                  ),
                                if (run.canEnterThirdAct)
                                  FilledButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _saveInventoryChange(() {
                                            if (!run.enterThirdAct())
                                              return false;
                                            _aim = null;
                                            _syncTicker();
                                            return true;
                                          }),
                                    child: const Text('Entra nell’Atto III'),
                                  ),
                                FilledButton(
                                  onPressed: _busy ? null : _retry,
                                  child: Text(
                                    run.victorious
                                        ? 'Nuova run'
                                        : 'Nuovo tentativo',
                                  ),
                                ),
                              ] else if (run.shopOpen) ...[
                                OculumRlMerchant(
                                  key: ValueKey(run.stage),
                                  goblin: (run.seed + run.stage).isOdd,
                                ),
                                LiteMerchantGreeting(
                                  key: ValueKey((run.seed, run.stage)),
                                  shopkeeper: (run.seed + run.stage).isOdd
                                      ? LiteShopkeeper.goblin
                                      : LiteShopkeeper.armaiola,
                                  playVoice: _audio.playMerchantGreeting,
                                ),
                                Text(run.message),
                                if (run.inventoryExpansionOffer()
                                    case final offer?)
                                  LiteInventoryExpansionTile(
                                    offer: offer,
                                    balance: run.obser,
                                    buy: (offer) => _saveInventoryChange(
                                      () => run.buyInventoryExpansion(
                                        offer.rank,
                                        offer.arena,
                                      ),
                                    ),
                                  ),
                                TextButton.icon(
                                  onPressed: () =>
                                      unawaited(_openInventoryGrid(run)),
                                  icon: const Icon(Icons.inventory_2_outlined),
                                  label: const Text('Griglia inventario'),
                                ),
                                OutlinedButton.icon(
                                  icon: const Image(
                                    image: OculumLiteArena.potionArt,
                                    width: 29,
                                    height: 29,
                                    excludeFromSemantics: true,
                                  ),
                                  onPressed:
                                      run.obser < LiteRun.potionPrice ||
                                          run.hp >= run.maxHp
                                      ? null
                                      : () =>
                                            _saveInventoryChange(run.buyPotion),
                                  label: const Text(
                                    'Foglia di Linfa Viva · ${LiteRun.potionPrice} Obser',
                                  ),
                                ),
                                if (run.hero == LiteHero.evasore)
                                  OutlinedButton.icon(
                                    icon: const Image(
                                      image: OculumLiteArena.dodgeArt,
                                      width: 29,
                                      height: 29,
                                      excludeFromSemantics: true,
                                    ),
                                    onPressed:
                                        run.obser < LiteRun.dodgeUpgradePrice
                                        ? null
                                        : () => _saveInventoryChange(
                                            run.buyDodgeUpgrade,
                                          ),
                                    label: const Text(
                                      'Potenzia la schivata · ${LiteRun.dodgeUpgradePrice} Obser',
                                    ),
                                  ),
                                Tooltip(
                                  message: LiteRestItem.token.effect,
                                  child: OutlinedButton.icon(
                                    icon: const Image(
                                      image: OculumLiteArena.revivalTokenArt,
                                      width: 29,
                                      height: 29,
                                      excludeFromSemantics: true,
                                    ),
                                    onPressed:
                                        run.canBuyRestItem(
                                              LiteRestItem.token,
                                            ) &&
                                            run.canFitRestItem(
                                              LiteRestItem.token,
                                            )
                                        ? () => _saveInventoryChange(
                                            () => run.buyRestItem(
                                              LiteRestItem.token,
                                            ),
                                          )
                                        : null,
                                    label: Text(
                                      run.supply.token
                                          ? 'Gettone di Rinascita · pronto'
                                          : run.canBuyRestItem(
                                                  LiteRestItem.token,
                                                ) &&
                                                !run.canFitRestItem(
                                                  LiteRestItem.token,
                                                )
                                          ? 'Gettone di Rinascita · Griglia piena'
                                          : 'Gettone di Rinascita · ${run.restPrice(LiteRestItem.token)} Obser',
                                    ),
                                  ),
                                ),
                                Tooltip(
                                  message: LiteRestItem.radarSegreto.effect,
                                  child: OutlinedButton.icon(
                                    icon: const Image(
                                      image: OculumLiteArena.radarArt,
                                      width: 29,
                                      height: 29,
                                      excludeFromSemantics: true,
                                    ),
                                    onPressed:
                                        run.canBuyRestItem(
                                          LiteRestItem.radarSegreto,
                                        )
                                        ? () => _saveInventoryChange(
                                            () => run.buyRestItem(
                                              LiteRestItem.radarSegreto,
                                            ),
                                          )
                                        : null,
                                    label: Text(
                                      run.supply.hasSecretRadar
                                          ? 'Radar Segreto · ${run.supply.secretRadarRemaining} rimaste'
                                          : 'Radar Segreto · ${LiteRestItem.radarSegreto.basePrice} Obser',
                                    ),
                                  ),
                                ),
                                if (run.restItemInStock(
                                  LiteRestItem.occhioAnima,
                                ))
                                  Tooltip(
                                    message: LiteRestItem.occhioAnima.effect,
                                    child: OutlinedButton.icon(
                                      icon: Image(
                                        image: OculumLiteArena.restItemArt(
                                          LiteRestItem.occhioAnima,
                                        ),
                                        width: 29,
                                        height: 29,
                                        excludeFromSemantics: true,
                                      ),
                                      onPressed:
                                          run.canBuyRestItem(
                                            LiteRestItem.occhioAnima,
                                          )
                                          ? () => _saveInventoryChange(
                                              () => run.buyRestItem(
                                                LiteRestItem.occhioAnima,
                                              ),
                                            )
                                          : null,
                                      label: Text(
                                        '${LiteRestItem.occhioAnima.label} · '
                                        '${switch (run.supply) {
                                          LiteRestLoadout(soulEyeSpent: true) => 'consumato',
                                          LiteRestLoadout(hasSoulEye: true) => 'acquistato',
                                          _ => '${run.restPrice(LiteRestItem.occhioAnima)} Obser',
                                        }}',
                                      ),
                                    ),
                                  ),
                                if (run.faunaAggressive)
                                  Tooltip(
                                    message:
                                        LiteRestItem.perdonoMadreNatura.effect,
                                    child: OutlinedButton(
                                      onPressed:
                                          run.canBuyRestItem(
                                            LiteRestItem.perdonoMadreNatura,
                                          )
                                          ? () => _saveInventoryChange(
                                              () => run.buyRestItem(
                                                LiteRestItem.perdonoMadreNatura,
                                              ),
                                            )
                                          : null,
                                      child: Text(
                                        'Perdono di Madre Natura · ${run.restPrice(LiteRestItem.perdonoMadreNatura)} Obser',
                                      ),
                                    ),
                                  ),
                                for (final weapon in run.shopWeapons)
                                  Tooltip(
                                    message:
                                        run.canBuyWeapon(weapon) &&
                                            !run.canFitInventoryWeapon(weapon)
                                        ? LiteRunInventoryGrid.noInventorySpace
                                        : _gearDetail(weapon),
                                    child: OutlinedButton.icon(
                                      onPressed:
                                          !run.canBuyWeapon(weapon) ||
                                              !run.canFitInventoryWeapon(weapon)
                                          ? null
                                          : () => _saveInventoryChange(
                                              () => run.buyWeapon(weapon),
                                            ),
                                      icon: _weaponIcon(weapon, size: 28),
                                      label: Text(
                                        '${liteWeaponLabels[weapon]} · ${run.priceForWeapon(weapon)} Obser'
                                        '${run.canBuyWeapon(weapon) && !run.canFitInventoryWeapon(weapon) ? ' · Griglia piena' : ''}',
                                      ),
                                    ),
                                  ),
                                if (run.supply.lunarPieces > 0)
                                  FilledButton.tonal(
                                    onPressed: () => _saveInventoryChange(
                                      run.exchangeLunarPiece,
                                    ),
                                    child: Text(
                                      'Scambia frammento lunare · 60 Obser (${run.supply.lunarPieces})',
                                    ),
                                  ),
                                FilledButton(
                                  onPressed: () => _closeShop(run),
                                  child: const Text('Torna al piano'),
                                ),
                              ] else if (_showSettings) ...[
                                _audioSettings(),
                                if (active.run.assassinTactical)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(LiteInkFinish.tattica.label),
                                    subtitle: const Text(
                                      'Costume scelto prima della run',
                                    ),
                                  )
                                else
                                  OculumLiteInkFinishPicker(
                                    selected: active.appearance.inkFinish,
                                    onChanged: _setActiveInkFinish,
                                  ),
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _showSettings = false),
                                  child: const Text('Apri inventario'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : _setupNewRunFromSettings,
                                  icon: const Icon(Icons.restart_alt),
                                  label: const Text('Nuova run'),
                                ),
                                FilledButton(
                                  onPressed: _togglePause,
                                  child: const Text('Riprendi'),
                                ),
                              ] else ...[
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () =>
                                        setState(() => _showSettings = true),
                                    icon: const Icon(Icons.settings_outlined),
                                    label: const Text('Impostazioni'),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      unawaited(_openInventoryGrid(run)),
                                  icon: const Icon(Icons.inventory_2_outlined),
                                  label: const Text('Griglia inventario'),
                                ),
                                if (run.activePowers.isNotEmpty) ...[
                                  Text(
                                    'Potenziamenti della run',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  for (final power in run.activePowers)
                                    ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        '${power.label} · Grado ${run.powerRank(power)}/3',
                                      ),
                                      subtitle: Text(
                                        power.descriptionAt(
                                          run.powerRank(power),
                                          hero: run.hero,
                                        ),
                                      ),
                                    ),
                                ],
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: _weaponIcon(run.weapon),
                                  title: Text(
                                    'In uso: ${liteWeaponLabels[run.weapon] ?? run.weapon.label}',
                                  ),
                                  subtitle: Text(
                                    '${_gearDetail(run.weapon)}\n'
                                    'Portata con i bonus · ${run.weaponReach(run.weapon).toStringAsFixed(1).replaceFirst('.', ',')} m',
                                  ),
                                ),
                                for (
                                  var i = run.campaignQuickSlots ? 1 : 0;
                                  i <
                                      (run.campaignQuickSlots &&
                                              run.hero != LiteHero.duplicatore
                                          ? 1
                                          : run.equippedScrolls.length);
                                  i++
                                )
                                  DropdownButtonFormField<LiteScroll>(
                                    isExpanded: true,
                                    initialValue: run.equippedScrolls[i],
                                    decoration: InputDecoration(
                                      labelText: ['Q', '1', '2', '3'][i],
                                    ),
                                    items: [
                                      for (final scroll in LiteScroll.values)
                                        DropdownMenuItem(
                                          value: scroll,
                                          child: Text(
                                            '${scroll.label} · ${run.scrolls[scroll.index]}'
                                            '${run.learnedScrolls.contains(scroll) ? ' · appresa' : ''}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    onChanged: (scroll) {
                                      if (scroll != null) {
                                        _saveInventoryChange(
                                          () => run.equipScroll(i, scroll),
                                        );
                                      }
                                    },
                                  ),
                                FilledButton(
                                  onPressed: _togglePause,
                                  child: const Text('Riprendi'),
                                ),
                              ],
                              OutlinedButton(
                                onPressed: _busy ? null : _saveNow,
                                child: const Text('Salva ora'),
                              ),
                              OculumRlCopyRunReport(
                                run: run,
                                role: OculumRlReportRole.solo,
                              ),
                              TextButton(
                                onPressed: _busy ? null : _leaveRun,
                                child: const Text(
                                  'Salva e torna ai salvataggi',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _showWell(LiteRun run) async {
    if (_wellPreviewOpen || !run.hasPowerWell) return;
    _wellPreviewOpen = true;
    _clearMovement();
    final arena = run.inputArena;
    final chosen = await showOculumLiteWell(context, run, canChoose: true);
    _wellPreviewOpen = false;
    if (!mounted || !identical(_active?.run, run)) return;
    if (chosen != null) {
      _saveInventoryChange(() => run.claimPowerWell(chosen, arena: arena));
    }
    _gameFocus.requestFocus();
  }

  Future<void> _showPowerOffers(LiteRun run) async {
    _clearMovement();
    final chosen = await chooseOculumLitePower(context, run);
    if (!mounted || !identical(_active?.run, run) || chosen == null) return;
    if (run.choosePowerUp(chosen)) {
      setState(() {});
      _audio.playEffect('ricompensa');
      unawaited(_save());
    }
    _gameFocus.requestFocus();
  }

  Widget _audioSettings({StateSetter? refresh}) {
    void update(VoidCallback apply) {
      _adjustAudio(apply);
      refresh?.call(() {});
    }

    const ink = Color(0xff19141e);
    const edge = Color(0xff58443b);
    const bronze = Color(0xffd5aa76);

    Widget volume(
      IconData icon,
      String label,
      double current,
      ValueChanged<double> change,
    ) => Padding(
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: bronze),
              const SizedBox(width: 8),
              Expanded(child: Text(label)),
              Text(
                '${(100 * current).round()}%',
                style: const TextStyle(
                  color: bronze,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Semantics(
            label: label,
            child: Slider(
              value: current,
              activeColor: bronze,
              onChanged: _audio.muted ? null : change,
              onChangeEnd: (_) => _saveAudio(),
              semanticFormatterCallback: (value) => '${(100 * value).round()}%',
            ),
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: ink,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: edge),
            borderRadius: BorderRadius.circular(13),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 13),
                secondary: Icon(
                  _audio.muted ? Icons.volume_off_outlined : Icons.headphones,
                  color: bronze,
                ),
                title: const Text('Silenzia tutto'),
                value: _audio.muted,
                onChanged: (value) {
                  update(() => _audio.muted = value);
                  _saveAudio();
                },
              ),
              const Divider(height: 1, color: edge),
              volume(
                Icons.music_note_outlined,
                'Musica',
                _audio.musicVolume,
                (value) => update(() => _audio.musicVolume = value),
              ),
              const Divider(height: 1, indent: 13, endIndent: 13, color: edge),
              volume(
                Icons.graphic_eq,
                'Effetti sonori',
                _audio.effectsVolume,
                (value) => update(() => _audio.effectsVolume = value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 5,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: _audio.muted || _audio.effectsVolume == 0
                  ? null
                  : () => _audio.playEffect('clash'),
              icon: const Icon(Icons.volume_up_outlined),
              label: const Text('Prova effetti'),
            ),
            TextButton(
              onPressed: () {
                update(() {
                  _audio.musicVolume = OculumLiteAudio.defaultMusicVolume;
                  _audio.effectsVolume = OculumLiteAudio.defaultEffectsVolume;
                });
                _saveAudio();
              },
              child: const Text('Ripristina volumi predefiniti'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _action(String label, VoidCallback? tap) => FilledButton.tonal(
    style: FilledButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    onPressed: tap,
    child: Text(label),
  );

  Widget _scrollAction(LiteRun run, int index) {
    if (run.grimoireConfigured()) {
      final action = run.grimoireSlots()[index + 2];
      return _action(
        liteGrimoireBindings[index + 2] +
            ' · ' +
            liteGrimoireActionName(action, run.hero),
        action == null
            ? null
            : () => run.useGrimoire(index + 2, _targetFor(run)),
      );
    }
    final scroll = run.combatScrollAt(index)!;
    final copies = run.combatScrollCopies(scroll);
    final isArt = run.combatScrollUsesArt(index, scroll);
    final available = run.combatScrollAvailable(index);
    return Tooltip(
      message: '${scroll.label} · ${scroll.cost} Oculum',
      child: _action(
        liteScrollKeys[index] +
            ' · ' +
            scroll.label +
            ' · ' +
            (isArt && available ? 'Art' : copies.toString()),
        available ? () => run.castScroll(index, _targetFor(run)) : null,
      ),
    );
  }

  Widget _weaponIcon(LiteWeapon weapon, {double size = 46}) {
    if (weapon == LiteWeapon.armamentoNaturale)
      return Icon(Icons.pets_outlined, size: size);
    return OculumLiteWeaponIcon(weapon: weapon, size: size);
  }

  Widget _movementPad() => Semantics(
    label: 'Movimento',
    child: GestureDetector(
      onPanDown: (event) => _movePad(event.localPosition),
      onPanUpdate: (event) => _movePad(event.localPosition),
      onPanEnd: (_) => _touchDirection = const Point(0, 0),
      onPanCancel: () => _touchDirection = const Point(0, 0),
      onTapUp: (_) => _touchDirection = const Point(0, 0),
      child: const SizedBox.square(
        dimension: 78,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xd0453543),
          ),
          child: Icon(Icons.open_with),
        ),
      ),
    ),
  );

  void _movePad(Offset offset) {
    final delta = offset - const Offset(39, 39);
    _touchDirection = delta.distance < 7
        ? const Point(0, 0)
        : Point(delta.dx / delta.distance, delta.dy / delta.distance);
  }
}

class _OculumRlDownloads extends StatelessWidget {
  const _OculumRlDownloads();

  @override
  Widget build(BuildContext context) {
    const base = 'https://github.com/$oculumRlRepository/releases';
    final hasVersion = OculumRlVersion.parse(oculumRlVersion) != null;
    const tag = 'oculum-rl-v$oculumRlVersion';
    final page = hasVersion ? '$base/tag/$tag' : base;
    const files = {
      'Windows': 'Oculum-RL-Windows.zip',
      'Windows Test': 'Oculum-RL-Windows-Test.zip',
      'Android APK': 'Oculum-RL-Android-debug.apk',
      'Web ZIP': 'Oculum-RL-Web.zip',
      'Sorgenti': 'Oculum-RL-Sorgenti.zip',
    };
    return PopupMenuButton<String>(
      tooltip: 'Download Oculum RL',
      icon: const Icon(Icons.download_outlined),
      onSelected: openOculumRlDownload,
      itemBuilder: (_) => [
        PopupMenuItem(value: page, child: const Text('Pagina download')),
        if (hasVersion)
          for (final entry in files.entries)
            PopupMenuItem(
              value: '$base/download/$tag/${entry.value}',
              child: Text(entry.key),
            ),
      ],
    );
  }
}
