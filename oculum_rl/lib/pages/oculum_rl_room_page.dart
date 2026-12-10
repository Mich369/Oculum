import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../game/oculum_lite_campaign_admission.dart';
import '../game/oculum_lite_coop.dart';
import '../game/oculum_lite_room_heroes.dart';
import '../game/oculum_lite_run.dart';
import '../game/oculum_lite_tct_catalog.dart';
import '../game/oculum_lite_tct_match.dart';
import '../game/oculum_lite_tct_online.dart';
import '../services/oculum_lite_saves.dart';
import '../services/oculum_rl_cloud_config.dart';
import '../services/oculum_save_profile.dart';
import '../widgets/oculum_lite_appearance.dart';
import '../widgets/oculum_lite_creator.dart';
import '../widgets/oculum_lite_ink_finishes.dart';
import '../widgets/oculum_lite_rest_panel.dart';
import '../widgets/oculum_lite_reward_notice.dart';
import '../widgets/oculum_lite_room_character_setup.dart';
import '../widgets/oculum_lunar_prologue.dart';
import 'oculum_lite_coop_page.dart';
import 'oculum_lite_page.dart' show liteHeroLabels;

Future<Supabase>? _onlineGame;

Future<Supabase> _cloud() => _onlineGame ??=
    Supabase.initialize(
      url: const String.fromEnvironment(
        'OculumSupabaseUrl',
        defaultValue: oculumDefaultSupabaseUrl,
      ),
      publishableKey: const String.fromEnvironment(
        'OculumSupabasePublishableKey',
        defaultValue: oculumDefaultSupabasePublishableKey,
      ),
      authOptions: FlutterAuthClientOptions(
        localStorage: SharedPreferencesLocalStorage(
          persistSessionKey: oculumProfiledStorageKey(
            'oculum-rl-online-session',
          ),
        ),
      ),
    ).onError((error, stack) {
      _onlineGame = null;
      Error.throwWithStackTrace(
        error ?? StateError('Connessione non disponibile'),
        stack,
      );
    });

typedef _Seat = ({
  String name,
  LiteHero hero,
  LiteWeapon weapon,
  OculumLiteAppearance? appearance,
  Map<LitePermanentUpgrade, int> upgrades,
  bool ready,
  bool customAttributes,
  bool allowGlue,
  LiteCompanion? pet,
  bool allowMechanicalChicken,
  bool raysertchScientistVictory,
  Set<String> ghostVictories,
  LiteRestMemory? memory,
  Set<LiteLearnedArt> grimoireArts,
  List<LiteGrimoireAction?>? grimoireSlots,
  Map<String, Set<String>> tctOffers,
});

class OculumRlRoomPage extends StatefulWidget {
  const OculumRlRoomPage({super.key, this.initialSlot = 0, this.mode})
    : assert(mode != LiteTctMode.local);

  final int initialSlot;
  final LiteTctMode? mode;

  @override
  State<OculumRlRoomPage> createState() => _OculumRlRoomPageState();
}

class _OculumRlRoomPageState extends State<OculumRlRoomPage> {
  bool get _onlineTct => widget.mode == LiteTctMode.online;
  bool _roomModeConfirmed = false;
  bool _masterSharesHeroes = false;
  final _code = TextEditingController();
  final _name = TextEditingController(text: 'Viandante');
  final _password = TextEditingController();
  final _email = TextEditingController();
  final _loginPassword = TextEditingController();
  final _seedInput = TextEditingController();
  final _seats = <String, _Seat>{};
  final _campaignReadySessions = <String, String>{};
  LiteCampaignReadyCheck? _campaignReadyCheck;
  bool _campaignReadyIntent = false;
  final _contributedHeroes = LiteRoomHeroes();
  Set<LiteHero> _sharedHeroes = const {};
  final _retryRoster = <LiteHero>{};
  String? _retriedRun;
  List<Map<String, dynamic>> _pending = [];
  final _random = Random.secure();
  late final _sessionId =
      'rl-${List.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
  SupabaseClient? _client;
  RealtimeChannel? _channel;
  Timer? _heartbeat;
  Timer? _admission;
  Timer? _reconnect;
  int _linkGeneration = 0;
  int _epoch = 0;
  bool _checkpointBusy = false;
  int _nextNewRunCheckpointMs = 0;
  int _nextRegularCheckpointMs = 0;
  (String, bool, bool, int, int, int, bool, int, int, int)? _checkpointMilestone;
  (String, LiteTctPhase, int, int, int)? _tctCheckpointMilestone;
  int _failedMilestoneFloors = 0;
  int _failedClearedFloor = -1;
  String? _room;
  bool _roomUsesLease = false;
  String? _role;
  String? _masterSession;
  String? _hostAccount;
  String _status = '';
  String _runId = '';
  String? _lunarIntroShownFor;
  bool _showingLunarIntro = false;
  bool _busy = false;
  bool _connected = false;
  bool _reading = false;
  LiteHero _hero = LiteHero.evasore;
  OculumLiteAppearance _look = const OculumLiteAppearance();
  bool _usesCustomAttributes = false;
  LiteInkFinish _inkFinish = LiteInkFinish.canonica;
  LiteInkFinish get _setupFinish =>
      _inkFinish == LiteInkFinish.tattica && _hero != LiteHero.assassino
      ? LiteInkFinish.canonica
      : _inkFinish;
  LiteWeapon get _startingWeapon => _hero.startingWeapon(
    _weapon,
    assassinTactical: _setupFinish == LiteInkFinish.tattica,
  );
  OculumLiteAppearance get _selectedLook =>
      (_hero == LiteHero.duplicatore
              ? _look
              : oculumLiteDefaultAppearance(_hero))
          .copyWith(inkFinish: _setupFinish);
  LiteWeapon _weapon = LiteWeapon.arco;
  LiteDifficulty _difficulty = LiteDifficulty.medio;
  LiteBiome _biome = LiteBiome.campo;
  LiteCompanion? _starterPet;
  List<LiteCompanion> get _starterPets =>
      LitePets.starterOffers(_progress.discoveredPets, _biome, _seed);
  bool _observer = false;
  int _seed = 0;
  OculumLiteCoop? _run;
  final _handledMemoryIds = <String>{};
  final _coopSlotBindings = <String, Future<int?>>{};
  late int _progressSlot = widget.initialSlot;
  bool _loadingProgress = true;
  String? _unlockStream;
  OculumLiteProgress _progress = const OculumLiteProgress();
  Iterable<LiteHero> get _availableRoomHeroes => LiteRoomHeroes.available(
    _progress,
    shared: _master ? _contributedHeroes.shared : _sharedHeroes,
    retry: _retryRoster,
  );
  bool _savingUnlocks = false;
  final _failedPets = <LiteCompanion>{};
  int _failedSlimeCredit = 0;
  bool _failedMegaPolloUnlock = false;
  bool _failedRaysertchVictoryCredit = false;
  int _nextGhostVictoryWrite = 0;
  final _failedUnlocks = <LiteHero>{};

  String? get _account => _client?.auth.currentUser?.id;
  bool get _master => _role == 'master';
  String get _displayName =>
      _name.text.trim().isEmpty ? 'Viandante' : _name.text.trim();

  @override
  void initState() {
    super.initState();
    _seed = _random.nextInt(0x7fffffff);
    _seedInput.text = '$_seed';
    _biome = LiteBiome.startingZone(_seed);
    unawaited(_loadProgress(_progressSlot));
  }

  Future<void> _loadProgress(int index) async {
    try {
      final store = await OculumLiteSaveStore.open();
      final progress = await store.readSlotProgress(index);
      if (!mounted || _progressSlot != index) return;
      setState(() {
        _progress = progress;
        _resetUnavailableHero();
        if (!_progress.startingWeapons.contains(_weapon)) {
          _weapon = LiteWeapon.arco;
        }
        _starterPet = null;
        _loadingProgress = false;
        _status = '';
      });
    } on Object {
      if (!mounted || _progressSlot != index) return;
      setState(() {
        _progress = const OculumLiteProgress();
        _hero = LiteHero.evasore;
        _weapon = LiteWeapon.arco;
        _starterPet = null;
        _loadingProgress = false;
        _status = 'Sblocchi del salvataggio illeggibili.';
      });
    }
    if (_connected && _runId.isEmpty) unawaited(_publishMyHeroes());
  }

  Future<int?> _bindProgressSlot(String participantRunId, int preferred) async {
    try {
      final store = await OculumLiteSaveStore.open();
      final index = await store.bindCoopRunSlot(participantRunId, preferred);
      if (mounted && index != null && index != _progressSlot) {
        setState(() => _progressSlot = index);
        await _loadProgress(index);
      }
      return index;
    } on Object {
      _coopSlotBindings.remove(participantRunId);
      if (mounted) {
        setState(
          () => _status = 'Impossibile associare la run al salvataggio.',
        );
      }
      return null;
    }
  }

  Future<void> _open({required bool host}) async {
    final code = _code.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9_-]{4,32}$').hasMatch(code)) {
      setState(
        () => _status = 'Inserisci un codice stanza da 4 a 32 caratteri.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Apertura della stanza…';
    });
    try {
      final client = (await _cloud()).client;
      _client = client;
      if (_email.text.trim().isNotEmpty && _loginPassword.text.isNotEmpty) {
        await client.auth.signInWithPassword(
          email: _email.text.trim(),
          password: _loginPassword.text,
        );
        _loginPassword.clear();
      } else if (client.auth.currentSession == null) {
        await client.auth.signInAnonymously();
      }
      if (!mounted) return;
      final password = _password.text;
      final parameters = <String, dynamic>{
        'p_code': code,
        'p_name': _displayName,
        'p_as_master': host,
        if (password.isNotEmpty) 'p_password': password,
      };
      Object? result;
      try {
        result = await client
            .rpc('oculum_rl_open_room', params: parameters)
            .timeout(const Duration(seconds: 15));
      } on PostgrestException catch (error) {
        // Older servers have no RL lease RPC. Never retry a denial through VTT.
        if (error.code != 'PGRST202' && error.code != '42883') rethrow;
        result = await client
            .rpc(
              password.isEmpty
                  ? 'oculum_open_room'
                  : 'oculum_open_room_with_password',
              params: parameters,
            )
            .timeout(const Duration(seconds: 15));
      }
      if (!mounted) return;
      if (result is! Map || result['roomId'] is! String) {
        throw const FormatException('Risposta della stanza non valida.');
      }
      final room = result['roomId'] as String;
      if (_room != null && _room != room) {
        _run?.dispose();
        _run = null;
        _runId = '';
        _epoch = 0;
        _masterSession = _hostAccount = null;
        _roomModeConfirmed = false;
        _masterSharesHeroes = false;
        _seats.clear();
        _campaignReadySessions.clear();
        _campaignReadyIntent = false;
        _contributedHeroes.clear();
        _sharedHeroes = const {};
        _retryRoster.clear();
        _retriedRun = null;
      }
      _room = room;
      _roomUsesLease = result['rlManaged'] == true;
      if (result['status'] == 'approved') {
        await _subscribe('${result['role']}');
      } else if (result['status'] == 'pending') {
        setState(() => _status = 'Ingresso richiesto. Attendi il Master.');
        _admission = Timer.periodic(
          const Duration(seconds: 2),
          (_) => _checkAdmission(),
        );
      } else {
        setState(() => _status = 'Ingresso rifiutato.');
      }
    } on PostgrestException catch (error) {
      if (mounted) {
        setState(
          () => _status = error.code == 'P0002'
              ? 'Stanza scaduta o non trovata. Controlla il codice con il Master.'
              : 'Apertura fallita. Controlla rete, codice o password.',
        );
      }
    } on Exception {
      if (mounted) {
        setState(() => _status = 'Apertura fallita. Controlla la rete.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkAdmission() async {
    if (_reading || _client == null || _room == null) return;
    _reading = true;
    try {
      final data = await _client!
          .from('oculum_room_members')
          .select('role,status')
          .eq('room_id', _room!)
          .eq('user_id', _account!)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (!mounted || data == null) return;
      if (data['status'] == 'approved') {
        _admission?.cancel();
        await _subscribe('${data['role']}');
      } else if (data['status'] == 'denied') {
        _admission?.cancel();
        setState(() => _status = 'Ingresso rifiutato.');
      }
    } on Exception {
      if (mounted) {
        setState(() => _status = 'In attesa della risposta della stanza.');
      }
    } finally {
      _reading = false;
    }
  }

  Future<void> _presence() async {
    await _client!
        .rpc(
          _roomUsesLease ? 'oculum_rl_touch_room' : 'oculum_touch_room_session',
          params: {
            'p_room': _room,
            'p_session': _sessionId,
            'p_presence': {'playerName': _displayName},
          },
        )
        .timeout(const Duration(seconds: 10));
  }

  Future<void> _subscribe(String role) async {
    if (!mounted) return;
    _role = role;
    final generation = ++_linkGeneration;
    _reconnect?.cancel();
    _heartbeat?.cancel();
    final previous = _channel;
    _channel = null;
    if (previous != null) {
      try {
        await _client!
            .removeChannel(previous)
            .timeout(const Duration(seconds: 4));
      } on Exception {
        // The previous channel's callbacks are already detached.
      }
    }
    if (!mounted || generation != _linkGeneration) return;
    final channel = _client!.channel(
      'oculum_secure_$_room',
      opts: const RealtimeChannelConfig(private: true, ack: true),
    );
    _channel = channel;
    channel.onBroadcast(
      event: 'oculum_rl_live',
      callback: (data) {
        if (mounted && identical(_channel, channel)) {
          _receive(
            data['payload'] is Map<String, dynamic> ? data['payload'] : data,
          );
        }
      },
    );
    channel.subscribe((state, error) {
      if (!mounted || !identical(_channel, channel)) return;
      if (state == RealtimeSubscribeStatus.subscribed) {
        _reconnect?.cancel();
        unawaited(_register(channel, ++_linkGeneration));
      } else if (state == RealtimeSubscribeStatus.closed ||
          state == RealtimeSubscribeStatus.channelError ||
          state == RealtimeSubscribeStatus.timedOut) {
        _pauseLink(channel);
      }
    });
  }

  void _pauseLink(RealtimeChannel channel) {
    final generation = ++_linkGeneration;
    _heartbeat?.cancel();
    _reconnect?.cancel();
    _run?.setTransportReady(false);
    setState(() {
      _connected = false;
      _status = 'Connessione interrotta. Riconnessione in corso…';
    });
    _reconnect = Timer(const Duration(seconds: 3), () async {
      if (!_currentLink(channel, generation) || _connected) return;
      if (_roomUsesLease) {
        try {
          await _presence();
        } on Exception catch (error) {
          if (_currentLink(channel, generation) && _handleExpiredRoom(error))
            return;
        }
      }
      if (_currentLink(channel, generation) && !_connected) {
        unawaited(_subscribe(_role!));
      }
    });
  }

  bool _currentLink(RealtimeChannel channel, int generation) =>
      mounted && identical(_channel, channel) && generation == _linkGeneration;

  Future<Object?> _checkpoint(String action, {Map<String, Object>? snapshot}) =>
      _client!
          .rpc(
            'oculum_rl_checkpoint',
            params: {
              'p_room': _room,
              'p_session': _sessionId,
              'p_action': action,
              if (action == 'save') 'p_epoch': _epoch,
              if (snapshot != null) 'p_snapshot': snapshot,
            },
          )
          .timeout(const Duration(seconds: 6));

  Future<void> _register(RealtimeChannel channel, int generation) async {
    try {
      await _presence();
      if (!_currentLink(channel, generation)) return;
      if (_master) {
        final first = _epoch == 0;
        if (first) {
          final existing = await _checkpoint('read');
          if (!_currentLink(channel, generation)) return;
          if (existing case {'snapshot': {'lobby': final Map lobby}}) {
            if (!LiteTctOnlineRoster.matchesRoom(
              lobby['mode'],
              onlineTct: _onlineTct,
            )) {
              _showDifferentRoomMode();
              return;
            }
          }
        }
        final saved = await _checkpoint(first ? 'claim' : 'read');
        if (!_currentLink(channel, generation)) return;
        if (saved is! Map ||
            saved['epoch'] is! int ||
            saved['hostSession'] != _sessionId) {
          _showSuperseded();
          return;
        }
        final epoch = saved['epoch'] as int;
        if (first &&
            !restoreLiteMasterCheckpoint(
              saved['snapshot'],
              (snapshot) => _restoreCheckpoint(snapshot, epoch),
            )) {
          _showUnreadableCheckpoint();
          return;
        }
        _epoch = epoch;
        _masterSession = _sessionId;
      }
      if (!_currentLink(channel, generation)) return;
      setState(() {
        _connected = true;
        _status = 'Stanza ${_code.text.trim().toUpperCase()} aperta.';
      });
      _run?.setTransportReady(true);
      _heartbeat?.cancel();
      var cycle = 0;
      _heartbeat = Timer.periodic(const Duration(seconds: 3), (_) {
        if (!_currentLink(channel, generation)) return;
        if (_runId.isEmpty) {
          if (_master) {
            unawaited(_checkPending());
            final before = _contributedHeroes.shared;
            if (_contributedHeroes.expire(DateTime.now().toUtc())) {
              _roomHeroesChanged(before);
            }
          } else if (!_roomModeConfirmed && cycle % 4 == 0) {
            unawaited(_publishMyHeroes(requestSnapshot: true));
          } else if (_masterSharesHeroes && !_observer && cycle % 12 == 0) {
            unawaited(_publishMyHeroes());
          }
        }
        if (_master && cycle % 2 == 0 && _run?.active == true) {
          unawaited(_saveCheckpoint());
        }
        if (cycle++ % 6 == 0) unawaited(_refreshPresence());
      });
      if (_master) {
        await _announce();
        unawaited(_checkPending());
      } else {
        await _publishMyHeroes(requestSnapshot: true);
      }
    } on Object catch (error) {
      if (_currentLink(channel, generation) && !_handleExpiredRoom(error)) {
        _pauseLink(channel);
      }
    }
  }

  bool _restoreCheckpoint(Map<dynamic, dynamic> saved, int epoch) {
    final lobby = saved['lobby'] as Map;
    final id = lobby['runId'];
    final seats = lobby['seats'];
    final owner = _account;
    if (id is! String || id.isEmpty || owner == null || seats is! Map) {
      return false;
    }
    final snapshot = Map<String, dynamic>.from(saved['world'] as Map);
    if (!LiteTctOnlineRoster.matchesRoom(
          lobby['mode'],
          onlineTct: _onlineTct,
        ) ||
        _onlineTct != (snapshot['tctMatch'] != null)) {
      return false;
    }
    final hostSeat = _parseSeat(seats[owner]);
    snapshot.putIfAbsent(
      'customAttributes',
      () => hostSeat?.customAttributes ?? false,
    );
    snapshot.putIfAbsent(
      'assassinTactical',
      () =>
          hostSeat != null &&
          _usesTacticalLook(hostSeat.hero, hostSeat.appearance),
    );
    if (!_onlineTct && snapshot['fighters'] is List) {
      final fighters = snapshot['fighters'] as List;
      snapshot['fighters'] = [
        for (final raw in fighters)
          if (raw case final Map entry)
            _normalizeSavedSeat(entry, _parseSeat(seats[entry['account']]))
          else
            raw,
      ];
    }
    final world = LiteRun.fromJson(snapshot, enableCompassChambers: true);
    if (world.playerCount < 2 ||
        world.coopFighters.length != world.playerCount - 1) {
      return false;
    }
    final tctRoster = _onlineTct
        ? LiteTctOnlineRoster(
            owner,
            seats.keys.whereType<String>().where(
              (account) => _parseSeat(seats[account])?.ready == true,
            ),
          )
        : null;
    if (tctRoster != null && !tctRoster.matches(world.tctMatch, id, owner)) {
      return false;
    }
    _seed = world.seed;
    _difficulty = world.difficulty;
    _biome = world.biome;
    _setSeats(seats);
    _setRetryRoster(lobby['retryRoster']);
    if (!_onlineTct && lobby['newRunLobby'] == true) {
      _retriedRun = id;
      _runId = '';
      _setRematchSeats(world);
      _status = 'Nuova run approvata. Scegli il personaggio e premi Pronto.';
      return true;
    }
    _runId = id;
    _lunarIntroShownFor = id;
    world.suspendCoopControls();
    _run = OculumLiteCoop(
      runId: id,
      localAccount: owner,
      localSessionId: _sessionId,
      epoch: epoch,
      authority: world,
      tctRoster: tctRoster,
      send: _send,
    );
    return true;
  }

  Map<dynamic, dynamic> _normalizeSavedSeat(
    Map<dynamic, dynamic> entry,
    _Seat? seat,
  ) => {
    ...entry,
    'customAttributes':
        entry['customAttributes'] ?? seat?.customAttributes ?? false,
    'assassinTactical':
        entry['assassinTactical'] ??
        (seat != null && _usesTacticalLook(seat.hero, seat.appearance)),
  };

  void _showSuperseded() {
    _heartbeat?.cancel();
    _reconnect?.cancel();
    _run?.setTransportReady(false);
    setState(() {
      _connected = false;
      _status = 'La stanza è aperta in un’altra sessione del Master.';
    });
  }

  void _showUnreadableCheckpoint() {
    _heartbeat?.cancel();
    _reconnect?.cancel();
    _run?.setTransportReady(false);
    setState(() {
      _connected = false;
      _status =
          'Salvataggio della stanza illeggibile. Aprila con la versione che lo ha creato.';
    });
  }

  void _showDifferentRoomMode() {
    _heartbeat?.cancel();
    _reconnect?.cancel();
    _run?.setTransportReady(false);
    setState(() {
      _roomModeConfirmed = false;
      _connected = false;
      _status = 'La stanza usa un’altra modalità. Riaprila dal menu corretto.';
    });
  }

  Future<bool> _saveCheckpoint() async {
    final play = _run;
    final world = play?.authority;
    if (!_connected || !_master || world == null || _checkpointBusy)
      return false;
    _checkpointBusy = true;
    final generation = _linkGeneration;
    try {
      final lobby = _lobbyPacket();
      if (play?.newRunDecision == true) lobby['newRunLobby'] = true;
      await _checkpoint(
        'save',
        snapshot: {'lobby': lobby, 'world': world.toJson()},
      );
      return mounted && generation == _linkGeneration;
    } on Exception catch (error) {
      if (mounted && generation == _linkGeneration) {
        if (error is PostgrestException &&
            error.message == 'Oculum RL host session changed') {
          _showSuperseded();
        } else {
          setState(
            () => _status = 'Checkpoint online in attesa di salvataggio.',
          );
        }
      }
      return false;
    } finally {
      _checkpointBusy = false;
    }
  }

  bool _handleExpiredRoom(Object error) {
    if (!_roomUsesLease ||
        error is! PostgrestException ||
        error.code != 'P0002')
      return false;
    _linkGeneration++;
    _heartbeat?.cancel();
    _reconnect?.cancel();
    _admission?.cancel();
    final previous = _channel;
    _channel = null;
    if (previous != null) unawaited(_client!.removeChannel(previous));
    _run?.dispose();
    setState(() {
      _run = null;
      _room = null;
      _role = null;
      _roomUsesLease = false;
      _connected = false;
      _runId = '';
      _epoch = 0;
      _masterSession = _hostAccount = null;
      _roomModeConfirmed = false;
      _masterSharesHeroes = false;
      _seats.clear();
      _campaignReadySessions.clear();
      _campaignReadyIntent = false;
      _contributedHeroes.clear();
      _sharedHeroes = const {};
      _retryRoster.clear();
      _retriedRun = null;
      _status = 'Stanza scaduta dopo tre ore di inattività.';
    });
    return true;
  }

  Future<void> _refreshPresence() async {
    final generation = _linkGeneration;
    try {
      await _presence();
    } on Exception catch (error) {
      if (mounted &&
          generation == _linkGeneration &&
          !_handleExpiredRoom(error)) {
        setState(() => _status = 'Connessione in attesa di ripresa.');
      }
    }
  }

  Future<void> _checkPending() async {
    if (_reading || !_master) return;
    _reading = true;
    try {
      final rows = await _client!
          .from('oculum_room_members')
          .select('user_id,display_name')
          .eq('room_id', _room!)
          .eq('status', 'pending')
          .timeout(const Duration(seconds: 8));
      if (mounted) setState(() => _pending = rows);
    } on Exception {
      // Keep the confirmed roster if polling for pending requests times out.
    } finally {
      _reading = false;
    }
  }

  Future<void> _decide(String uid, bool allow) async {
    try {
      await _client!
          .rpc(
            'oculum_decide_room_member',
            params: {
              'p_room': _room,
              'p_user': uid,
              'p_allow': allow,
              'p_role': 'player',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (mounted) {
        setState(() => _pending.removeWhere((row) => row['user_id'] == uid));
      }
    } on Exception {
      if (mounted) {
        setState(() => _status = 'Impossibile confermare questa richiesta.');
      }
    }
  }

  Future<bool> _send(Map<String, dynamic> fields) async {
    if (!_connected || !mounted || _room == null) return false;
    try {
      return await _client!
              .rpc(
                'oculum_rl_live',
                params: {
                  'p_room': _room,
                  'p_session': _sessionId,
                  'p_packet': {
                    'epoch': _epoch,
                    if (_onlineTct) 'mode': LiteTctOnlineRoster.roomKind,
                    ...fields,
                  },
                },
              )
              .timeout(const Duration(seconds: 3)) ==
          true;
    } on Exception catch (error) {
      if (mounted &&
          _connected &&
          _master &&
          error is PostgrestException &&
          error.message == 'Oculum RL host session changed') {
        _showSuperseded();
      }
      return false;
    }
  }

  static Map<String, dynamic> _seatData(_Seat seat) => {
    'name': seat.name,
    'hero': seat.hero.name,
    'weapon': seat.weapon.name,
    'ready': seat.ready,
    'customAttributes': seat.customAttributes,
    if (seat.allowGlue) 'allowGlue': true,
    if (seat.pet case final pet?) 'pet': pet.name,
    if (seat.allowMechanicalChicken) 'allowMechanicalChicken': true,
    if (seat.raysertchScientistVictory) 'raysertchScientistVictory': true,
    if (seat.ghostVictories.isNotEmpty)
      'ghostVictories': seat.ghostVictories.toList(),
    if (seat.memory case final memory?) 'restMemory': memory.frame,
    if (seat.upgrades.isNotEmpty)
      'upgrades': LitePermanentUpgrade.encode(seat.upgrades),
    if (seat.appearance case final look?) 'look': look.toJson(),
    if (seat.grimoireArts.isNotEmpty)
      'grimoireArts': seat.grimoireArts.map((art) => art.name).toList(),
    if (seat.grimoireSlots case final slots?)
      'grimoireSlots': slots.map((action) => action?.key).toList(),
    if (seat.tctOffers.isNotEmpty)
      'tctOffers': {
        for (final entry in seat.tctOffers.entries)
          entry.key: entry.value.toList(),
      },
  };
  static _Seat? _parseSeat(Object? value) {
    if (value is! Map || value['name'] is! String || value['ready'] is! bool) {
      return null;
    }
    final name = value['name'] as String;
    if (name.isEmpty || name.length > 32) return null;
    final hero = LiteHero.values
        .where((item) => item.name == value['hero'])
        .firstOrNull;
    final selectedWeapon = LiteWeapon.values
        .where(
          (item) =>
              (LiteWeapon.starters.contains(item) || item.isMilestone) &&
              item.name == value['weapon'],
        )
        .firstOrNull;
    if (hero == null) return null;
    final rawLook = value['look'];
    final proposedLook = rawLook is Map && rawLook.isNotEmpty
        ? OculumLiteAppearance.fromJson(rawLook)
        : null;
    final tactical = _usesTacticalLook(hero, proposedLook);
    final look = proposedLook?.inkFinish == LiteInkFinish.tattica && !tactical
        ? proposedLook!.copyWith(inkFinish: LiteInkFinish.canonica)
        : proposedLook;
    final defaultWeapon = hero.startingWeapon(
      LiteWeapon.arco,
      assassinTactical: tactical,
    );
    if (selectedWeapon == null && value['weapon'] != defaultWeapon.name) {
      return null;
    }
    return (
      name: name,
      hero: hero,
      weapon: hero.startingWeapon(
        selectedWeapon ?? LiteWeapon.arco,
        assassinTactical: tactical,
      ),
      appearance: look,
      ready: value['ready'] as bool,
      customAttributes:
          hero == LiteHero.duplicatore &&
          (value['customAttributes'] is bool
              ? value['customAttributes'] == true
              : look != null &&
                    !look.sameAs(
                      const OculumLiteAppearance(),
                      includeInkFinish: false,
                    )),
      pet: LiteCompanion.values
          .where((pet) => pet.discovery != null && pet.name == value['pet'])
          .firstOrNull,
      allowGlue: value['allowGlue'] == true,
      allowMechanicalChicken: value['allowMechanicalChicken'] == true,
      raysertchScientistVictory: value['raysertchScientistVictory'] == true,
      ghostVictories: OculumLiteProgress.readGhostVictories(
        value['ghostVictories'],
      ),
      memory: LiteRestMemory.read(value['restMemory']),
      upgrades: LitePermanentUpgrade.read(value['upgrades']),
      grimoireArts: {
        if (value['grimoireArts'] case final List names
            when names.length <= LiteLearnedArt.values.length)
          for (final art in LiteLearnedArt.values)
            if (names.contains(art.name) &&
                !LiteHero.values.any(
                  (hero) => LiteLearnedArt.fixedFor(hero) == art,
                ))
              art,
      },
      grimoireSlots: switch (value['grimoireSlots']) {
        List slots when slots.length == 6 =>
          slots.map(LiteGrimoireAction.tryRead).toList(),
        _ => null,
      },
      tctOffers: LiteTctOnlineRoster.readOffers(value['tctOffers']),
    );
  }

  static bool _usesTacticalLook(
    LiteHero hero,
    OculumLiteAppearance? appearance,
  ) =>
      hero == LiteHero.assassino &&
      appearance?.inkFinish == LiteInkFinish.tattica;

  Map<String, Object> _lobbyPacket() => {
    'kind': 'lobbySnapshot',
    if (_onlineTct) 'mode': LiteTctOnlineRoster.roomKind,
    'runId': _runId,
    'seed': _seed,
    'difficulty': _difficulty.name,
    'biome': _biome.name,
    'roomHeroes': LiteRoomHeroes.write(_availableRoomHeroes),
    if (_retryRoster.isNotEmpty)
      'retryRoster': _retryRoster.map((hero) => hero.name).toList(),
    if (_retriedRun case final id?) 'retriedRun': id,
    'seats': {
      for (final entry in _seats.entries) entry.key: _seatData(entry.value),
    },
  };

  Future<bool> _announce() => _send(_lobbyPacket());

  Future<bool> _publishMyHeroes({bool requestSnapshot = false}) {
    if (_master) return _announce();
    return _send({
      'kind': 'lobbyHello',
      if (requestSnapshot) 'requestSnapshot': true,
      'roomHeroes': _observer || _loadingProgress || _runId.isNotEmpty
          ? null
          : LiteRoomHeroes.write(LiteRoomHeroes.available(_progress)),
    });
  }

  void _resetUnavailableHero() {
    if (!_availableRoomHeroes.contains(_hero)) _hero = LiteHero.evasore;
  }

  void _roomHeroesChanged(Set<LiteHero> before) {
    setState(() {
      _resetUnavailableHero();
      final available = _availableRoomHeroes.toSet();
      _seats.updateAll((_, seat) {
        if (!seat.ready ||
            !before.contains(seat.hero) ||
            available.contains(seat.hero)) {
          return seat;
        }
        return _parseSeat({..._seatData(seat), 'ready': false})!;
      });
    });
    unawaited(_announce());
  }

  void _setRetryRoster(Object? names) {
    _retryRoster
      ..clear()
      ..addAll(
        LiteHero.values.where(
          (hero) => names is List && names.contains(hero.name),
        ),
      );
  }

  void _setSeats(Map seats) {
    _campaignReadySessions.clear();
    _seats.clear();
    for (final entry in seats.entries) {
      final seat = _parseSeat(entry.value);
      if (entry.key is String && seat != null)
        _seats[entry.key as String] = seat;
    }
  }

  void _receive(Map<String, dynamic> data) {
    final uid = data['account'], from = data['session'], role = data['role'];
    if (uid is! String || from is! String || from == _sessionId) return;
    final kind = data['kind'];
    if (kind is! String) return;
    if (kind.startsWith('play')) {
      if (!LiteTctOnlineRoster.matchesRoom(
        data['mode'],
        onlineTct: _onlineTct,
      )) {
        return;
      }
      if (_master && kind == 'playJoin') unawaited(_announce());
      _run?.receive(
        data,
        account: uid,
        sessionId: from,
        verifiedMaster: role == 'master' && from == _masterSession,
      );
      return;
    }
    if (_master && kind == 'lobbyHello') {
      if (!_onlineTct && data.containsKey('campaignReadyAck')) {
        _campaignReadyCheck?.acknowledge(
          account: uid,
          session: from,
          role: role is String ? role : '',
          token: data['campaignReadyAck'],
          epoch: data['epoch'],
        );
        return;
      }
      final before = _contributedHeroes.shared;
      final changed =
          _runId.isEmpty &&
          role == 'player' &&
          uid != _account &&
          LiteTctOnlineRoster.matchesRoom(data['mode'], onlineTct: _onlineTct) &&
          data.containsKey('roomHeroes') &&
          _contributedHeroes.update(
            uid,
            from,
            data['roomHeroes'],
            DateTime.now().toUtc(),
          );
      if (changed) {
        _roomHeroesChanged(before);
      } else if (data['requestSnapshot'] == true ||
          !data.containsKey('roomHeroes')) {
        unawaited(_announce());
      }
    } else if (_master && kind == 'lobbySeat' && _runId.isEmpty) {
      if ((!_onlineTct &&
              (role != 'player' || uid == _account || data['epoch'] != _epoch)) ||
          !LiteTctOnlineRoster.matchesRoom(
            data['mode'],
            onlineTct: _onlineTct,
          )) {
        return;
      }
      final seat = _parseSeat(data['seat']);
      if (data['observer'] != true &&
          seat != null &&
          seat.ready &&
          data.containsKey('roomHeroes') &&
          !_availableRoomHeroes.contains(seat.hero) &&
          !LiteRoomHeroes.read(data['roomHeroes']).contains(seat.hero)) {
        unawaited(_announce());
        return;
      }
      if (data['observer'] == true) {
        _campaignReadySessions.remove(uid);
        setState(() => _seats.remove(uid));
      } else if (seat != null &&
          (_seats.containsKey(uid) || _seats.length < LiteRun.maxCoopPlayers)) {
        if (!_onlineTct && seat.ready) {
          _campaignReadySessions[uid] = from;
        } else {
          _campaignReadySessions.remove(uid);
        }
        setState(() => _seats[uid] = seat);
      }
      unawaited(_announce());
    } else if (!_master && role == 'master' && kind == 'lobbySnapshot') {
      final epoch = data['epoch'] is int ? data['epoch'] as int : 0;
      if ((_hostAccount != null && _hostAccount != uid) ||
          epoch < _epoch ||
          (epoch == _epoch &&
              _masterSession != null &&
              _masterSession != from)) {
        return;
      }
      if (!LiteTctOnlineRoster.matchesRoom(
        data['mode'],
        onlineTct: _onlineTct,
      )) {
        _showDifferentRoomMode();
        return;
      }
      if (!_onlineTct && data.containsKey('campaignReadyCheck')) {
        final challenge = data['campaignReadyCheck'];
        if (_runId.isEmpty &&
            _connected &&
            !_observer &&
            _campaignReadyIntent &&
            _hostAccount == uid &&
            _masterSession == from &&
            _epoch == epoch &&
            epoch > 0 &&
            challenge is String &&
            challenge.isNotEmpty &&
            challenge.length <= 64) {
          unawaited(_send({'kind': 'lobbyHello', 'campaignReadyAck': challenge}));
        }
        return;
      }
      final seed = data['seed'];
      final runId = data['runId'];
      final seats = data['seats'];
      if (seed is! int ||
          runId is! String ||
          seats is! Map ||
          seats.length > LiteRun.maxCoopPlayers ||
          runId.length > 100) {
        return;
      }
      final publishHeroes =
          runId.isEmpty &&
          (_epoch != epoch || _masterSession != from || _runId.isNotEmpty);
      setState(() {
        _roomModeConfirmed = true;
        _masterSession = from;
        _hostAccount = uid;
        _epoch = epoch;
        _seed = seed;
        _difficulty =
            LiteDifficulty.values
                .where((item) => item.name == data['difficulty'])
                .firstOrNull ??
            _difficulty;
        _biome =
            LiteBiome.values
                .where((item) => item.name == data['biome'])
                .firstOrNull ??
            _biome;
        if (_runId != runId) {
          _campaignReadyIntent = false;
          if (runId.isEmpty && data['retriedRun'] == _runId) {
            _run?.acceptRetryLobby();
          }
          _run?.stop();
          _run = null;
        }
        _runId = runId;
        _setRetryRoster(data['retryRoster']);
        _setSeats(seats);
        _masterSharesHeroes = data.containsKey('roomHeroes');
        _sharedHeroes = LiteRoomHeroes.read(data['roomHeroes']);
        if (runId.isEmpty) _resetUnavailableHero();
      });
      _run?.adoptAuthority(epoch);
      if (publishHeroes && _masterSharesHeroes && !_observer) {
        unawaited(_publishMyHeroes());
      }
    }
  }

  Future<void> _ready() async {
    final uid = _account;
    if (uid == null ||
        _loadingProgress ||
        !_availableRoomHeroes.contains(_hero) ||
        (!_master && !_roomModeConfirmed)) {
      return;
    }
    final selectedHero = _hero;
    final selectedSlot = _progressSlot;
    LiteRestMemory? memory;
    try {
      if (!_onlineTct) {
        final store = await OculumLiteSaveStore.open();
        memory = await store.readRestMemory(slot: selectedSlot);
      }
    } on Object {
      if (mounted)
        setState(
          () => _status = 'Impossibile leggere il ricordo della Veggente.',
        );
    }
    if (!mounted ||
        !_connected ||
        _account != uid ||
        _runId.isNotEmpty ||
        _hero != selectedHero ||
        _progressSlot != selectedSlot ||
        !_availableRoomHeroes.contains(selectedHero)) {
      return;
    }
    final grimoire = _progress.grimoire;
    final custom = _hero == LiteHero.duplicatore && _usesCustomAttributes;
    final characterId = _grimoireId(_hero, custom);
    final seat = (
      name: _displayName,
      hero: _hero,
      weapon: _startingWeapon,
      appearance:
          _hero == LiteHero.duplicatore ||
              _setupFinish != LiteInkFinish.canonica
          ? _selectedLook
          : null,
      upgrades: _progress.upgrades,
      customAttributes: custom,
      grimoireArts: grimoire.learnedArts,
      tctOffers: _onlineTct
          ? LiteTctCatalog.admission('profile', _progress).unlockedShops
          : const <String, Set<String>>{},
      grimoireSlots:
          grimoire.hasLoadout(characterId, _hero) ||
              _hero == LiteHero.duplicatore
          ? grimoire.loadoutFor(characterId, _hero).actions
          : null,
      allowGlue: _progress.discoveredPets.contains(LiteCompanion.goblinColla),
      allowMechanicalChicken: _progress.canPlay(LiteHero.pollo),
      raysertchScientistVictory:
          !_onlineTct && _progress.raysertchScientistVictory,
      ghostVictories: _onlineTct ? const <String>{} : _progress.ghostVictories,
      memory: memory,
      ready: _seats[uid]?.ready != true,
      pet: _starterPets.contains(_starterPet) ? _starterPet : null,
    );
    if (_master) {
      setState(() => _seats[uid] = seat);
      await _announce();
    } else {
      final readyForCampaign = !_onlineTct && !_observer && seat.ready;
      _campaignReadyIntent = readyForCampaign;
      final sent = await _send({
        'kind': 'lobbySeat',
        'roomHeroes': LiteRoomHeroes.write(LiteRoomHeroes.available(_progress)),
        'seat': _seatData(seat),
        'observer': !_onlineTct && _observer,
      });
      if (!sent && mounted) {
        if (readyForCampaign) _campaignReadyIntent = false;
        setState(() => _status = 'Impossibile confermare il personaggio.');
      }
    }
  }

  Future<void> _editAppearance() async {
    final selected = await editOculumLiteAppearance(
      context,
      appearance: _look,
      weapon: _weapon,
      name: _displayName,
    );
    if (!mounted || selected == null || _runId.isNotEmpty) return;
    _name.text = selected.name;
    setState(() {
      _look = selected.appearance;
      _usesCustomAttributes = true;
    });
  }

  Future<Map<String, _Seat>?> _confirmCampaignSeats(String host) async {
    final room = _room;
    final generation = _linkGeneration;
    final roster = Map<String, _Seat>.of(_seats);
    final sessions = {
      for (final account in roster.keys)
        if (account != host) account: _campaignReadySessions[account],
    };
    final check = LiteCampaignReadyCheck(
      token: List.generate(
        12,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join(),
      epoch: _epoch,
      sessions: sessions,
    );
    bool stillInLobby() =>
        mounted &&
        _master &&
        _connected &&
        _room == room &&
        _account == host &&
        _masterSession == _sessionId &&
        _epoch == check.epoch &&
        _linkGeneration == generation &&
        _runId.isEmpty;

    setState(() {
      _campaignReadyCheck = check;
      _status = 'Verifica dei giocatori pronti…';
    });
    try {
      final broadcast = await _send({
        'kind': 'lobbySnapshot',
        'campaignReadyCheck': check.token,
      });
      if (!stillInLobby()) return null;
      if (!broadcast) {
        setState(() => _status = 'Verifica non inviata. Riprova ad avviare.');
        return null;
      }
      final missing = await check.missingAfter(const Duration(seconds: 4));
      if (!stillInLobby()) return null;
      if (roster.length != _seats.length ||
          roster.entries.any((seat) => _seats[seat.key] != seat.value) ||
          sessions.entries.any(
            (seat) => _campaignReadySessions[seat.key] != seat.value,
          )) {
        setState(() => _status = 'I posti sono cambiati. Riprova ad avviare.');
        return null;
      }
      if (missing.isEmpty) {
        setState(() => _status = 'Giocatori confermati.');
        return roster;
      }
      final names = [for (final account in missing) roster[account]!.name];
      setState(() {
        for (final account in missing) {
          _campaignReadySessions.remove(account);
          _seats.remove(account);
        }
        _status =
            'Nessuna risposta da ${names.join(', ')}. '
            'I posti sono liberi. Chi rientra deve premere Pronto.';
      });
      unawaited(_announce());
      return null;
    } finally {
      if (mounted && identical(_campaignReadyCheck, check)) {
        setState(() => _campaignReadyCheck = null);
      }
    }
  }

  Future<void> _start() async {
    final uid = _account;
    final mine = _seats[uid];
    if (!_master ||
        !_connected ||
        _epoch <= 0 ||
        _runId.isNotEmpty ||
        uid == null ||
        mine == null ||
        _showingLunarIntro ||
        _campaignReadyCheck != null ||
        _seats.length < 2 ||
        _seats.values.any((seat) => !seat.ready)) {
      return;
    }
    if (!_onlineTct && mine.hero == LiteHero.cavaliereLunare) {
      setState(() => _showingLunarIntro = true);
      await showOculumLunarPrologue(context);
      if (!mounted) return;
      setState(() => _showingLunarIntro = false);
      if (!_connected ||
          _account != uid ||
          _seats[uid] != mine ||
          _runId.isNotEmpty ||
          _seats.length < 2 ||
          _seats.values.any((seat) => !seat.ready))
        return;
    }
    final admitted = _onlineTct ? null : await _confirmCampaignSeats(uid);
    if (!mounted || (!_onlineTct && admitted == null)) return;
    _retriedRun = null;
    _runId = '${_sessionId}_${_random.nextInt(0x7fffffff)}';
    _lunarIntroShownFor = _runId;
    final tctRoster = _onlineTct ? LiteTctOnlineRoster(uid, _seats.keys) : null;
    final world = tctRoster != null
        ? _openTct(uid, tctRoster)
        : _openCampaign(uid, mine, admitted!);
    _run = OculumLiteCoop(
      runId: _runId,
      localAccount: uid,
      localSessionId: _sessionId,
      epoch: _epoch,
      authority: world,
      tctRoster: tctRoster,
      send: _send,
    );
    if (!await _saveCheckpoint() || !mounted) {
      _run?.dispose();
      _run = null;
      _runId = '';
      if (mounted) setState(() => _status = 'Avvio online fallito. Riprova.');
      return;
    }
    unawaited(_announce());
    setState(() {});
    _enterRun();
  }

  LiteRun _openTct(String host, LiteTctOnlineRoster roster) {
    final match = LiteTctMatch.start(
      id: _runId,
      hostSlot: roster.slotsByAccount[host]!,
      mode: LiteTctMode.online,
      admitted: [
        for (final entry in roster.slotsByAccount.entries)
          LiteTctAdmission(
            entry.value,
            _seats[entry.key]!.tctOffers,
            profileAccount: entry.key,
          ),
      ],
      now: DateTime.now().toUtc(),
    );
    return LiteTctCombat.open(match, {
      for (final entry in roster.slotsByAccount.entries)
        entry.value: (
          name: _seats[entry.key]!.name,
          hero: _seats[entry.key]!.hero,
          weapon: _seats[entry.key]!.weapon,
        ),
    }, seed: _seed);
  }

  LiteRun _openCampaign(String uid, _Seat mine, Map<String, _Seat> admitted) {
    final world = LiteRun(
      seed: _seed,
      explorationRoutes: true,
      suspendedRoutes: true,
      compassChambers: true,
      canonicalEncounters: true,
      cyclicFloorEncounters: true,
      bossShieldRules: true,
      rareRevivalSites: true,
      coopOpeningLifeBalance: _difficulty == LiteDifficulty.medio,
      coopOpeningQuantityBalance: _difficulty == LiteDifficulty.medio,
      coopOpeningDamageBalance: _difficulty == LiteDifficulty.medio,
      progressId: _runId,
      difficulty: _difficulty,
      biome: _biome,
      hero: mine.hero,
      weapon: mine.weapon,
      upgrades: mine.upgrades,
      customAttributes: mine.customAttributes,
      assassinTactical: _usesTacticalLook(mine.hero, mine.appearance),
      allowGlue: mine.allowGlue,
      allowMechanicalChicken: mine.allowMechanicalChicken,
      playerCount: admitted.length,
    );
    world.restoreProfileGrimoire(mine.grimoireArts, mine.grimoireSlots);
    world.restoreProfileGhostVictories(mine.ghostVictories);
    world.carryRaysertchVictory(mine.raysertchScientistVictory);
    if (mine.pet case final pet?) world.bringStarterPet(pet);
    if (mine.memory case final memory?) world.carryRestMemory(memory);
    for (final entry in admitted.entries) {
      if (entry.key == uid) continue;
      final seat = entry.value;
      world.addCoopFighter(
        entry.key,
        seat.name,
        seat.hero,
        seat.weapon,
        upgrades: seat.upgrades,
        customAttributes: seat.customAttributes,
        assassinTactical: _usesTacticalLook(seat.hero, seat.appearance),
        allowGlue: seat.allowGlue,
        allowMechanicalChicken: seat.allowMechanicalChicken,
      );
      if (world.coopFighter(entry.key) case final fighter?) {
        world.carryRaysertchVictory(seat.raysertchScientistVictory, fighter);
        world.restoreProfileGhostVictories(seat.ghostVictories, fighter);
        world.restoreProfileGrimoire(
          seat.grimoireArts,
          seat.grimoireSlots,
          fighter,
        );
        if (seat.pet case final pet?) world.bringStarterPet(pet, fighter);
        if (seat.memory case final memory?)
          world.carryRestMemory(memory, fighter: fighter);
      }
    }
    return world;
  }

  Future<void> _enterRun() async {
    final uid = _account;
    final id = _runId;
    if (uid == null || id.isEmpty || _showingLunarIntro) return;
    final hostAccount = _master ? uid : _hostAccount;
    if (_onlineTct &&
        (hostAccount == null || _seats[uid]?.ready != true || !_connected)) {
      return;
    }
    if (!_onlineTct &&
        _seats[uid]?.hero == LiteHero.cavaliereLunare &&
        _lunarIntroShownFor != id) {
      setState(() => _showingLunarIntro = true);
      await showOculumLunarPrologue(context);
      if (!mounted) return;
      setState(() => _showingLunarIntro = false);
      if (id != _runId || uid != _account) return;
      _lunarIntroShownFor = id;
    }
    final play = _run ??= OculumLiteCoop(
      runId: _runId,
      localAccount: uid,
      localSessionId: _sessionId,
      epoch: _epoch,
      tctRoster: _onlineTct
          ? LiteTctOnlineRoster(hostAccount!, _seats.keys)
          : null,
      send: _send,
    );
    play
      ..removeListener(_recordRunUnlocks)
      ..addListener(_recordRunUnlocks);
    _failedUnlocks.clear();
    _failedClearedFloor = -1;
    _failedMilestoneFloors = 0;
    final roster = play.tctRoster;
    final appearances = {
      for (final entry in _seats.entries) entry.key: ?entry.value.appearance,
    };
    final guestAppearances = roster == null
        ? appearances
        : {
            for (final entry in roster.slotsByAccount.entries)
              entry.value: ?appearances[entry.key],
          };
    unawaited(
      Navigator.of(context)
          .push<bool>(
            MaterialPageRoute(
              builder: (_) => OculumLiteCoopPage(
                session: play,
                hostAppearance: appearances[hostAccount],
                hostName: _seats[hostAccount]?.name,
                guestAppearances: guestAppearances,
              ),
            ),
          )
          .then((retry) {
            if (!mounted || !_master) return;
            if (!_onlineTct && retry == true) {
              unawaited(_returnForRetry(play));
            } else {
              unawaited(_saveCheckpoint());
            }
          }),
    );
  }

  Future<void> _returnForRetry(OculumLiteCoop play) async {
    final world = play.authority;
    final newRun = play.newRunDecision == true;
    if (_run != play ||
        world == null ||
        (newRun ? !play.retryLobbyReady : play.retryDecision != true)) {
      return;
    }
    if (!newRun) await _saveCheckpoint();
    if (!mounted || _run != play) return;
    setState(() {
      _retriedRun = _runId;
      _runId = '';
      _run = null;
      _setRematchSeats(world);
      _status = newRun
          ? play.newRunVoteTied
                ? 'Lo spareggio ha approvato la nuova run. Scegli il personaggio e premi Pronto.'
                : 'Nuova run approvata. Scegli il personaggio e premi Pronto.'
          : play.retryTied
          ? 'Lo spareggio ha scelto di ritentare. Scegli il personaggio e premi Pronto.'
          : 'Nuovo tentativo approvato. Scegli il personaggio e premi Pronto.';
    });
    play.dispose();
    await _announce();
  }

  void _setRematchSeats(LiteRun world) {
    _campaignReadySessions.clear();
    _retryRoster.addAll([
      world.hero,
      ...world.coopFighters.map((member) => member.hero),
    ]);
    final host = _hostAccount ?? (_master ? _account : null);
    _seats.updateAll((account, seat) {
      final guest = world.coopFighter(account);
      final earned = account == host
          ? world.hasRaysertchDiscount()
          : guest != null && world.hasRaysertchDiscount(guest);
      return _parseSeat({
        ..._seatData(seat),
        if (earned) 'raysertchScientistVictory': true,
        'ready': false,
      })!;
    });
  }

  void _ensureNewRunCheckpoint(OculumLiteCoop play) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_checkpointBusy || now < _nextNewRunCheckpointMs) return;
    _nextNewRunCheckpointMs = now + 1250;
    unawaited(
      _saveCheckpoint().then((saved) {
        if (saved && mounted && _run == play) play.confirmNewRunCheckpoint();
      }),
    );
  }

  static String _grimoireId(LiteHero hero, bool custom) =>
      custom ? 'coop-custom' : 'hero:' + hero.name;

  void _recordRunUnlocks() {
    final play = _run;
    final run = play?.run;
    if (!mounted || play == null || run == null) return;
    if (_onlineTct) {
      if (run.tctMatch case final match? when play.host) {
        final milestone = (
          match.id,
          match.phase,
          match.results.length,
          match.slots.fold<int>(
            0,
            (total, slot) => total + match.purchasesOf(slot).length,
          ),
          match.slots.fold<int>(
            0,
            (total, slot) => total + run.tctPotionCount(slot),
          ),
        );
        if (_tctCheckpointMilestone != milestone &&
            !_checkpointBusy &&
            DateTime.now().millisecondsSinceEpoch >= _nextRegularCheckpointMs) {
          unawaited(
            _saveCheckpoint().then((saved) {
              if (!mounted || _run != play) return;
              if (saved) {
                _tctCheckpointMilestone = milestone;
                _nextRegularCheckpointMs = 0;
              } else {
                _nextRegularCheckpointMs =
                    DateTime.now().millisecondsSinceEpoch + 1250;
              }
            }),
          );
        }
      }
      return;
    }
    if (play.awaitingNewRunCheckpoint) {
      _ensureNewRunCheckpoint(play);
    } else if (play.host) {
      final milestone = (
        run.inputArena,
        run.stageClear,
        run.finished,
        run.ghostVictories.length,
        run.revivalEyeCharges,
        run.allyTradeRevision,
        run.rarePetSold,
        run.inventoryExpansionRevision,
        run.soulEyeRevision,
        run.coopFighters.fold<int>(
          run.supply.fusionRevision,
          (revision, fighter) => revision + fighter.supply.fusionRevision,
        ),
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      if (_checkpointMilestone != milestone &&
          !_checkpointBusy &&
          now >= _nextRegularCheckpointMs) {
        unawaited(
          _saveCheckpoint().then((saved) {
            if (!mounted || _run != play) return;
            if (saved) {
              _checkpointMilestone = milestone;
              _nextRegularCheckpointMs = 0;
            } else {
              _nextRegularCheckpointMs =
                  DateTime.now().millisecondsSinceEpoch + 1250;
            }
          }),
        );
      }
    }
    if (_savingUnlocks) return;
    final played = play.host ? run.hero : play.localFighter?.hero;
    if (played == null) return;
    final fighter = play.host ? null : play.localFighter;
    final participantRunId = '${play.runId}:${play.localAccount}';
    if (_unlockStream != participantRunId) {
      _unlockStream = participantRunId;
      _failedClearedFloor = -1;
      _failedMilestoneFloors = 0;
      _failedUnlocks.clear();
      _failedPets.clear();
      _failedSlimeCredit = 0;
      _failedMegaPolloUnlock = false;
      _failedRaysertchVictoryCredit = false;
      _nextGhostVictoryWrite = 0;
    }
    final slot = _coopSlotBindings.putIfAbsent(
      participantRunId,
      () => _bindProgressSlot(participantRunId, _progressSlot),
    );
    final kit = fighter?.supply ?? run.supply;
    final custom = fighter?.customAttributes ?? run.customAttributes;
    final characterId = _grimoireId(played, custom);
    final arts = kit.knownArts;
    final slots = run.grimoireConfigured(fighter)
        ? run.grimoireSlots(fighter)
        : null;
    final grimoire = _progress
        .recordGrimoire(
          arts,
          hero: played,
          characterId: characterId,
          slots: slots,
        )
        .grimoire;
    final memory = kit.promised;
    final spent = kit.carriedId;
    if (spent != null && _handledMemoryIds.add('spent-$spent')) {
      unawaited(_recordRestMemory(slot, participantRunId, spent, null));
    }
    if (memory != null && _handledMemoryIds.add(memory.id)) {
      unawaited(_recordRestMemory(slot, participantRunId, memory.id, memory));
    }
    final heroes = run.unlockedHeroesFor(
      played,
      guestAccount: play.host ? null : play.localAccount,
    );
    final pets = run.discoveredPetsFor(
      guestAccount: play.host ? null : play.localAccount,
    );
    final pendingSlime =
        _progress.slimeKills < 10 &&
        run.slimeKills > (_progress.slimeCounters[run.slimeCreditId] ?? 0) &&
        run.slimeKills > _failedSlimeCredit;
    final cleared = run.stageClear || run.victorious
        ? run.stage
        : run.stage - 1;
    final earnedMilestone =
        run.milestoneFloors > _progress.clearedFor(run.difficulty) &&
        run.milestoneFloors > _failedMilestoneFloors;
    final earnedMegaPollo =
        !_progress.megaPolloDefeated &&
        !_failedMegaPolloUnlock &&
        run.achievements.contains(LiteMegaPolloCombat.defeatKey);
    final earnedRaysertchVictory =
        !_progress.raysertchScientistVictory &&
        !_failedRaysertchVictoryCredit &&
        (play.host || fighter != null) &&
        run.hasRaysertchDiscount(fighter);
    final ghostVictories = run.ghostVictories;
    final pendingGhostVictories =
        DateTime.now().millisecondsSinceEpoch >= _nextGhostVictoryWrite &&
        !_progress.ghostVictories.containsAll(ghostVictories);
    if (identical(grimoire, _progress.grimoire) &&
        !pendingGhostVictories &&
        !earnedMilestone &&
        !earnedMegaPollo &&
        !earnedRaysertchVictory &&
        cleared <= max(_progress.bestClearedFloor, _failedClearedFloor) &&
        heroes.every(
          (hero) => _progress.canPlay(hero) || _failedUnlocks.contains(hero),
        ) &&
        !pendingSlime &&
        pets.every(
          (pet) =>
              _progress.discoveredPets.contains(pet) ||
              _failedPets.contains(pet),
        ))
      return;
    _savingUnlocks = true;
    unawaited(
      _saveRunUnlocks(
        slot,
        participantRunId,
        cleared,
        heroes,
        pets,
        run.slimeCreditId,
        run.slimeKills,
        run.difficulty,
        run.milestoneFloors,
        earnedMegaPollo,
        earnedRaysertchVictory,
        Set<String>.of(ghostVictories),
        arts,
        played,
        characterId,
        slots,
      ),
    );
  }

  Future<void> _recordRestMemory(
    Future<int?> slot,
    String participantRunId,
    String id,
    LiteRestMemory? memory,
  ) async {
    try {
      final index = await slot;
      if (index == null) return;
      final store = await OculumLiteSaveStore.open();
      if (memory == null) {
        await store.spendRestMemory(
          id,
          slot: index,
          participantRunId: participantRunId,
        );
      } else {
        await store.saveRestMemory(
          memory,
          slot: index,
          participantRunId: participantRunId,
        );
      }
    } on Object {
      if (mounted)
        setState(() => _status = 'Salvataggio del ricordo non riuscito.');
    }
  }

  Future<void> _saveRunUnlocks(
    Future<int?> slot,
    String participantRunId,
    int cleared,
    Set<LiteHero> heroes,
    Set<LiteCompanion> pets,
    String slimeId,
    int slimeKills,
    LiteDifficulty difficulty,
    int milestoneFloors,
    bool earnedMegaPollo,
    bool earnedRaysertchVictory,
    Set<String> ghostVictories,
    Set<LiteLearnedArt> arts,
    LiteHero hero,
    String characterId,
    List<LiteGrimoireAction?>? slots,
  ) async {
    try {
      final index = await slot;
      if (index == null) return;
      final store = await OculumLiteSaveStore.open();
      final current = await store.readSlotProgress(index);
      final progress = current
          .record(
            cleared,
            heroes,
            pets: pets,
            slimeCounters: {slimeId: slimeKills},
            milestones: {difficulty: milestoneFloors},
            megaPolloDefeated: earnedMegaPollo,
            raysertchScientistVictory: earnedRaysertchVictory,
            ghostVictories: ghostVictories,
          )
          .recordGrimoire(
            arts,
            characterId: characterId,
            hero: hero,
            slots: slots,
          );
      await store.recordSlotRunReceipt(
        index,
        participantRunId,
        const OculumLiteProgress().record(
          cleared,
          heroes,
          pets: pets,
          slimeCounters: {slimeId: slimeKills},
          milestones: {difficulty: milestoneFloors},
          megaPolloDefeated: earnedMegaPollo,
          raysertchScientistVictory: earnedRaysertchVictory,
          ghostVictories: ghostVictories,
        ),
        participantRunId: participantRunId,
      );
      await store.writeSlotProgress(
        index,
        progress,
        participantRunId: participantRunId,
      );
      if (mounted && _progressSlot == index) {
        final rewards = liteNewUnlocks(
          current,
          progress,
          (hero) => liteHeroLabels[hero]!,
        );
        setState(() => _progress = progress);
        showLiteUnlocks(context, rewards);
      }
    } on Object {
      _failedClearedFloor = max(_failedClearedFloor, cleared);
      _failedMilestoneFloors = max(_failedMilestoneFloors, milestoneFloors);
      _failedUnlocks.addAll(heroes);
      _failedPets.addAll(pets);
      _failedSlimeCredit = slimeKills;
      _failedMegaPolloUnlock |= earnedMegaPollo;
      _failedRaysertchVictoryCredit |= earnedRaysertchVictory;
      if (ghostVictories.isNotEmpty) {
        _nextGhostVictoryWrite = DateTime.now().millisecondsSinceEpoch + 1250;
      }
      if (mounted) {
        setState(() => _status = 'Impossibile salvare gli eroi sbloccati.');
      }
      return;
    } finally {
      _savingUnlocks = false;
    }
  }

  @override
  void dispose() {
    if (!_master && _masterSharesHeroes && _runId.isEmpty) {
      unawaited(_send({'kind': 'lobbyHello', 'roomHeroes': null}));
    }
    _admission?.cancel();
    _heartbeat?.cancel();
    _reconnect?.cancel();
    _run?.dispose();
    final channel = _channel;
    if (channel != null) unawaited(_client?.removeChannel(channel));
    for (final controller in [
      _code,
      _name,
      _password,
      _email,
      _loginPassword,
      _seedInput,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        _onlineTct
            ? 'Tutti contro tutti · Online'
            : 'Oculum RL · Stanza online',
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!_connected) ...[
                DropdownButtonFormField<int>(
                  initialValue: _progressSlot,
                  decoration: const InputDecoration(
                    labelText: 'Salvataggio per gli sblocchi',
                  ),
                  items: [
                    for (
                      var index = 0;
                      index < oculumLiteSaveSlotCount;
                      index++
                    )
                      DropdownMenuItem(
                        value: index,
                        child: Text('Salvataggio ${index + 1}'),
                      ),
                  ],
                  onChanged: _busy || _room != null
                      ? null
                      : (index) {
                          if (index == null || index == _progressSlot) return;
                          setState(() {
                            _progressSlot = index;
                            _loadingProgress = true;
                          });
                          unawaited(_loadProgress(index));
                        },
                ),
                TextField(
                  controller: _code,
                  decoration: const InputDecoration(labelText: 'Codice stanza'),
                ),
                TextField(
                  controller: _name,
                  maxLength: 32,
                  decoration: const InputDecoration(
                    labelText: 'Nome in partita',
                  ),
                ),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password stanza (facoltativa)',
                  ),
                ),
                ExpansionTile(
                  title: const Text('Usa un account Oculum esistente'),
                  children: [
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    TextField(
                      controller: _loginPassword,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password account',
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    FilledButton(
                      onPressed: _busy || _loadingProgress
                          ? null
                          : () => _open(host: true),
                      child: const Text('Ospita'),
                    ),
                    OutlinedButton(
                      onPressed: _busy || _loadingProgress
                          ? null
                          : () => _open(host: false),
                      child: const Text('Entra'),
                    ),
                  ],
                ),
              ] else ...[
                Text(
                  'Salvataggio ${_progressSlot + 1} · ${_seats.length}/${LiteRun.maxCoopPlayers} combattenti',
                ),
                for (final row in _pending)
                  ListTile(
                    title: Text('${row['display_name']} chiede di entrare'),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: 'Approva',
                          icon: const Icon(Icons.check),
                          onPressed: () => _decide('${row['user_id']}', true),
                        ),
                        IconButton(
                          tooltip: 'Rifiuta',
                          icon: const Icon(Icons.close),
                          onPressed: () => _decide('${row['user_id']}', false),
                        ),
                      ],
                    ),
                  ),
                for (final seat in _seats.values)
                  ListTile(
                    title: Text(seat.name),
                    subtitle: Text(seat.weapon.label),
                    trailing: Text(seat.ready ? 'Pronto' : 'In attesa'),
                  ),
                if (_runId.isEmpty) ...[
                  if (_master) ...[
                    TextField(
                      controller: _seedInput,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Seed'),
                      onChanged: (text) {
                        final seed = int.tryParse(text);
                        if (seed == null) return;
                        setState(() {
                          _seed = seed;
                          _biome = LiteBiome.startingZone(seed);
                        });
                        unawaited(_announce());
                      },
                    ),
                    if (!_onlineTct)
                      DropdownButtonFormField<LiteDifficulty>(
                        initialValue: _difficulty,
                        decoration: const InputDecoration(
                          labelText: 'Difficoltà',
                        ),
                        items: [
                          for (final item in LiteDifficulty.values)
                            DropdownMenuItem(
                              value: item,
                              child: Text(item.label),
                            ),
                        ],
                        onChanged: (item) {
                          if (item != null) setState(() => _difficulty = item);
                          unawaited(_announce());
                        },
                      ),
                    if (!_onlineTct) Text('Zona iniziale · ${_biome.label}'),
                  ],
                  if (!_master && !_onlineTct)
                    SwitchListTile(
                      title: const Text('Osserva senza combattere'),
                      value: _observer,
                      onChanged: (value) {
                        setState(() {
                          _observer = value;
                          if (value) _campaignReadyIntent = false;
                        });
                        if (_masterSharesHeroes) unawaited(_publishMyHeroes());
                      },
                    ),
                  OculumLiteRoomCharacterSetup(
                    hero: _hero,
                    weapon: _startingWeapon,
                    appearance: _selectedLook,
                    showPreview: !_observer,
                    selection: DropdownButtonFormField<LiteHero>(
                      isExpanded: true,
                      key: ValueKey(('hero', _progressSlot, _hero)),
                      initialValue: _hero,
                      decoration: const InputDecoration(
                        labelText: 'Personaggio',
                      ),
                      items: [
                        for (final hero in _availableRoomHeroes)
                          DropdownMenuItem(
                            value: hero,
                            child: Text(
                              liteHeroLabels[hero]!,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (item) {
                        if (item != null) setState(() => _hero = item);
                      },
                    ),
                    options: [
                      if (_hero.fixedWeapon != null)
                        ListTile(
                          title: Text(_startingWeapon.label),
                          subtitle: const Text('Arma iniziale'),
                        )
                      else
                        DropdownButtonFormField<LiteWeapon>(
                          isExpanded: true,
                          key: ValueKey(('weapon', _progressSlot, _weapon)),
                          initialValue: _weapon,
                          decoration: const InputDecoration(
                            labelText: 'Arma iniziale',
                          ),
                          items: [
                            for (final item in _progress.startingWeapons)
                              DropdownMenuItem(
                                value: item,
                                child: Text(
                                  item.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (item) {
                            if (item != null) setState(() => _weapon = item);
                          },
                        ),
                      if (_hero == LiteHero.duplicatore)
                        OutlinedButton.icon(
                          onPressed: _seats[_account]?.ready == true
                              ? null
                              : _editAppearance,
                          icon: const Icon(Icons.brush_outlined),
                          label: const Text('Personalizza in 2D'),
                        ),
                      if (!_observer) ...[
                        if (!_onlineTct)
                          OculumLiteStarterPetPicker(
                            offers: _starterPets,
                            selected: _starterPet,
                            onChanged: _seats[_account]?.ready == true
                                ? null
                                : (pet) => setState(() => _starterPet = pet),
                          ),
                        OculumLiteInkFinishPicker(
                          selected: _setupFinish,
                          assassinTacticalAvailable:
                              _hero == LiteHero.assassino,
                          onChanged: _seats[_account]?.ready == true
                              ? null
                              : (finish) => setState(() => _inkFinish = finish),
                        ),
                      ],
                    ],
                  ),
                  OutlinedButton(
                    onPressed: _master || _roomModeConfirmed
                        ? _ready
                        : null,
                    child: Text(
                      _observer
                          ? 'Conferma osservatore'
                          : _seats[_account]?.ready == true
                          ? 'Annulla Pronto'
                          : 'Pronto',
                    ),
                  ),
                  if (_master)
                    FilledButton(
                      onPressed:
                          _connected &&
                              _campaignReadyCheck == null &&
                              _seats[_account]?.ready == true &&
                              _seats.length >= 2 &&
                              _seats.values.every((seat) => seat.ready)
                          ? _start
                          : null,
                      child: Text(
                        _onlineTct
                            ? 'Avvia i tre scontri'
                            : _campaignReadyCheck != null
                            ? 'Verifica giocatori…'
                            : 'Avvia partita insieme',
                      ),
                    ),
                ] else
                  FilledButton(
                    onPressed: !_onlineTct || _seats[_account]?.ready == true
                        ? _enterRun
                        : null,
                    child: const Text('Entra nella partita'),
                  ),
              ],
              if (_status.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_status),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
