import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/oculum_lite_audio.dart';
import '../game/oculum_lite_gamepad.dart';
import '../game/oculum_lite_run.dart';
import '../game/oculum_lite_tct_catalog.dart';
import '../game/oculum_lite_tct_match.dart';
import '../services/oculum_lite_progress.dart';
import '../services/oculum_lite_platform_gamepad.dart';
import '../widgets/oculum_lite_arena.dart';

class OculumLiteTctLocalPage extends StatefulWidget {
  const OculumLiteTctLocalPage({
    super.key,
    required this.profiles,
    required this.initialProfile,
    required this.heroNames,
    this.gamepads = const LitePlatformGamepadBackend(),
  });

  final List<OculumLiteProgress> profiles;
  final int initialProfile;
  final Map<LiteHero, String> heroNames;
  final LiteGamepadBackend gamepads;

  @override
  State<OculumLiteTctLocalPage> createState() => _OculumLiteTctLocalPageState();
}

class _LocalSeat {
  _LocalSeat(this.device, this.profile);
  final int device;
  int profile;
  LiteHero hero = LiteHero.evasore;
  LiteWeapon weapon = LiteWeapon.spadaScudo;
  String get slot => device < 0 ? 'keyboard' : 'controller-${device + 1}';
  String get label =>
      device < 0 ? 'Tastiera e mouse' : 'Controller ${device + 1}';
}

typedef _MarketCursor = ({int shop, int offer});

class _OculumLiteTctLocalPageState extends State<OculumLiteTctLocalPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _zero = Point<double>(0, 0);
  final _focus = FocusNode();
  final _audio = OculumLiteAudio(cooperative: true);
  final _devices = <int>{};
  final _seats = <int, _LocalSeat>{};
  final _market = <String, _MarketCursor>{};
  final _held = <LogicalKeyboardKey>{};
  late final LiteGamepadDriver _driver;
  late final Ticker _ticker;
  Duration? _lastFrame;
  LiteRun? _run;
  var _aim = const Point<double>(17, 11);
  int _order = 0;
  bool _polling = false;
  bool _paused = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _driver = LiteGamepadDriver(widget.gamepads);
    _seats[-1] = _LocalSeat(-1, widget.initialProfile);
    _ticker = createTicker(_frame)..start();
    unawaited(_restoreAudio());
  }

  Future<void> _restoreAudio() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (mounted) _audio.restorePreferences(preferences);
    } on PlatformException {
      // The default mix stays available if preferences cannot be loaded.
    } on MissingPluginException {
      // Test and embedded builds can lack the persistence plugin.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _focus.dispose();
    _audio.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _release();
      _audio.update(_run, playing: false);
    }
  }

  void _release() {
    _held.clear();
    _lastHostMove = _zero;
    _driver.releaseAll();
    _run
      ?..setBlocking(false)
      ..setAttackHeld(false)
      ..suspendCoopControls();
  }

  void _frame(Duration at) {
    final before = _lastFrame ?? at;
    _lastFrame = at;
    if (!_foreground) return;
    if (!_polling) unawaited(_pollControllers());
    final run = _run;
    if (run == null ||
        _paused ||
        run.tctMatch!.phase == LiteTctPhase.completed) {
      return;
    }
    final dt = (at - before).inMicroseconds / Duration.microsecondsPerSecond;
    final keyboard = run.tctMatch!.hostSlot == 'keyboard';
    final move = keyboard
        ? Point<double>(
            _axis(LogicalKeyboardKey.keyD, LogicalKeyboardKey.keyA),
            _axis(LogicalKeyboardKey.keyS, LogicalKeyboardKey.keyW),
          )
        : _lastHostMove;
    run.advanceTct(DateTime.now(), seconds: min(dt, .05), move: move);
    _audio.update(run, playing: run.tctMatch!.phase != LiteTctPhase.completed);
    _audio.combatSounds(run);
    var latest = 0;
    var latestAt = run.burstTraceFor(0)?.startedAt ?? -1.0;
    for (final fighter in run.coopFighters) {
      final at = run.burstTraceFor(fighter.id)?.startedAt ?? -1.0;
      if (at > latestAt) {
        latest = fighter.id;
        latestAt = at;
      }
    }
    _audio.burstSound(run, latest);
    setState(() {});
  }

  double _axis(LogicalKeyboardKey positive, LogicalKeyboardKey negative) =>
      (_held.contains(positive) ? 1.0 : 0.0) -
      (_held.contains(negative) ? 1.0 : 0.0);

  var _lastHostMove = _zero;

  Future<void> _pollControllers() async {
    _polling = true;
    try {
      final frames = await _driver.poll();
      if (!mounted || !_foreground) return;
      var changed = false;
      for (final frame in frames) {
        final device = frame.playerIndex;
        if (frame.connected) {
          if (_devices.add(device)) changed = true;
        } else {
          if (_devices.remove(device)) changed = true;
        }
        final seat = _seats[device];
        if (_run != null && seat != null) _controllerInput(seat, frame);
      }
      if (changed) setState(() {});
    } finally {
      _polling = false;
    }
  }

  void _controllerInput(_LocalSeat seat, LiteGamepadFrame frame) {
    final run = _run!;
    final match = run.tctMatch!;
    final host = seat.slot == match.hostSlot;
    if (!frame.connected) {
      if (host) {
        _lastHostMove = _zero;
        run.setAttackHeld(false);
        run.setBlocking(false);
      } else {
        final fighter = run.coopFighter(seat.slot);
        if (fighter != null) {
          run.setCoopControls(
            seat.slot,
            _zero,
            fighter.position,
            attack: false,
          );
        }
      }
      return;
    }
    final pressed = frame.pressed.contains;
    if (pressed(LiteGamepadAction.pauseMenu) &&
        match.phase == LiteTctPhase.fighting) {
      _togglePause();
      return;
    }
    if (_paused) return;
    if (match.phase == LiteTctPhase.shopping) {
      _navigateShop(seat.slot, frame);
      return;
    }
    if (match.currentFight case final fight?
        when match.canFight(fight, seat.slot)) {
      final actor = host ? null : run.coopFighter(seat.slot);
      final direction = frame.aim == _zero ? actor?.aim ?? run.aim : frame.aim;
      final target = (actor?.position ?? run.position) + direction * 7.0;
      final technique = pressed(LiteGamepadAction.weaponTechnique);
      final interact = pressed(LiteGamepadAction.interact);
      if (pressed(LiteGamepadAction.potion) || frame.blockHeld && interact) {
        run.useTctPotion(seat.slot);
      }
      if (host) {
        _lastHostMove = frame.move;
        _aim = target;
        run.lookAt(target);
        run.setAttackHeld(frame.attackHeld);
        run.setBlocking(frame.blockHeld);
        if (pressed(LiteGamepadAction.attack)) run.attack(target);
        if (pressed(LiteGamepadAction.dash)) {
          run.dash(frame.move == _zero ? target : run.position + frame.move);
        }
        if (pressed(LiteGamepadAction.talent)) run.special(target);
        if (pressed(LiteGamepadAction.open)) run.useOpen(target);
        if (pressed(LiteGamepadAction.art)) run.useLearnedArt(target);
        if (technique) {
          if (frame.blockHeld) {
            run.switchWeapon();
          } else {
            run.useWeaponArt(target);
          }
        }
        if (interact && !frame.blockHeld) run.beginReload();
      } else {
        run.setCoopControls(
          seat.slot,
          frame.move,
          target,
          attack: pressed(LiteGamepadAction.attack),
          holdAttack: frame.attackHeld,
          block: frame.blockHeld,
          dash: pressed(LiteGamepadAction.dash),
          dodge: pressed(LiteGamepadAction.talent),
          open: pressed(LiteGamepadAction.open),
          reload: interact && !frame.blockHeld,
          weaponArt: technique && !frame.blockHeld,
        );
        if (technique && frame.blockHeld && actor != null) {
          run.switchTctWeapon(seat.slot);
        }
        if (pressed(LiteGamepadAction.art)) run.useLearnedArt(target, actor);
      }
      if (pressed(LiteGamepadAction.characterAbility)) {
        run.useTctCharacterAbility(seat.slot, target);
      }
      final scroll = _direction(frame);
      if (scroll >= 0) {
        if (actor == null) {
          run.castScroll(scroll, target);
        } else {
          final items = actor.supply.scrolls.keys.toList(growable: false);
          if (scroll < items.length)
            run.castRestScroll(items[scroll], target, actor);
        }
      }
    }
  }

  static int _direction(LiteGamepadFrame frame) => const [
    LiteGamepadAction.scrollOne,
    LiteGamepadAction.scrollTwo,
    LiteGamepadAction.scrollThree,
    LiteGamepadAction.scrollFour,
  ].indexWhere(frame.pressed.contains);

  void _togglePause() {
    if (_run?.tctMatch?.phase != LiteTctPhase.fighting) return;
    _release();
    _audio.update(_run, playing: _paused);
    setState(() => _paused = !_paused);
    _focus.requestFocus();
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    final run = _run;
    if (run == null || run.tctMatch!.hostSlot != 'keyboard')
      return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      _togglePause();
      return KeyEventResult.handled;
    }
    if (_paused || run.tctMatch!.currentFight == null)
      return KeyEventResult.ignored;
    if (event is KeyUpEvent) {
      _held.remove(key);
    } else {
      _held.add(key);
    }
    if (key == LogicalKeyboardKey.keyF) run.setBlocking(_held.contains(key));
    if (event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.shiftLeft) run.dash(_aim);
      if (key == LogicalKeyboardKey.space) run.useOpen(_aim);
      if (key == LogicalKeyboardKey.keyV) run.special(_aim);
      if (key == LogicalKeyboardKey.keyE) run.useLearnedArt(_aim);
      if (key == LogicalKeyboardKey.keyG) run.useWeaponArt(_aim);
      if (key == LogicalKeyboardKey.keyH) run.useTctPotion('keyboard');
      if (key == LogicalKeyboardKey.keyB ||
          key == LogicalKeyboardKey.keyQ &&
              (run.hero == LiteHero.slimeBlu ||
                  run.hero == LiteHero.reGoblin)) {
        run.useTctCharacterAbility('keyboard', _aim);
      }
      if (key == LogicalKeyboardKey.keyR) run.beginReload();
      if (key == LogicalKeyboardKey.digit4) run.switchWeapon();
      final scroll = const [
        LogicalKeyboardKey.keyQ,
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
      ].indexOf(key);
      if (scroll >= 0) run.castScroll(scroll, _aim);
    }
    return KeyEventResult.handled;
  }

  void _start() {
    final seats =
        _seats.values
            .where((seat) => seat.device < 0 || _devices.contains(seat.device))
            .toList()
          ..sort((a, b) => a.device.compareTo(b.device));
    if (seats.length < 2) return;
    final now = DateTime.now();
    final match = LiteTctMatch.start(
      id: 'local-${now.microsecondsSinceEpoch}',
      hostSlot: seats.first.slot,
      mode: LiteTctMode.local,
      now: now,
      admitted: [
        for (final seat in seats)
          LiteTctCatalog.admission(seat.slot, widget.profiles[seat.profile]),
      ],
    );
    setState(() {
      _seats
        ..clear()
        ..addEntries(seats.map((seat) => MapEntry(seat.device, seat)));
      _run = LiteTctCombat.open(match, {
        for (final seat in seats)
          seat.slot: (name: seat.label, hero: seat.hero, weapon: seat.weapon),
      }, seed: now.millisecondsSinceEpoch);
    });
    _focus.requestFocus();
  }

  void _leaveMatch() {
    _release();
    _audio.update(null, playing: false);
    setState(() {
      _lastHostMove = _zero;
      _market.clear();
      _order = 0;
      _paused = false;
      _run = null;
    });
  }

  void _buy(String slot, LiteTctOffer offer) => setState(() {
    _run!.buyTctOffer(
      slot,
      offer.shop.name,
      offer.id,
      'local-${_order++}',
      DateTime.now(),
    );
  });

  void _navigateShop(String slot, LiteGamepadFrame frame) {
    final shops = LiteTctCatalog.shopsOf(_run!.tctMatch!);
    if (shops.isEmpty) return;
    final cursor = _market[slot] ?? (shop: 0, offer: 0);
    var shop = cursor.shop;
    var item = cursor.offer;
    final direction = _direction(frame);
    if (direction == 1 || direction == 3) {
      shop = (shop + (direction == 1 ? 1 : -1)) % shops.length;
      item = 0;
    }
    final offers = LiteTctCatalog.offersOf(_run!.tctMatch!, shops[shop]);
    if (offers.isNotEmpty && (direction == 0 || direction == 2)) {
      item = (item + (direction == 2 ? 1 : -1)) % offers.length;
    }
    _market[slot] = (shop: shop, offer: item);
    if (offers.isNotEmpty &&
        frame.pressed.contains(LiteGamepadAction.interact)) {
      _buy(slot, offers[item]);
    }
  }

  Widget _setup() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text(
        'Tre combattimenti · Due pause acquisti da 10 minuti',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const Text(
        'Dopo ciascun incontro · 200 Obser per chi vince · 300 per gli altri',
      ),
      const SizedBox(height: 18),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final device in [-1, ...(_devices.toList()..sort())])
            FilterChip(
              label: Text(_LocalSeat(device, 0).label),
              selected: _seats.containsKey(device),
              onSelected: (use) => setState(() {
                if (use) {
                  _seats[device] = _LocalSeat(device, widget.initialProfile);
                } else {
                  _seats.remove(device);
                }
              }),
            ),
        ],
      ),
      if (_devices.isEmpty)
        const Text('Collega un controller per aggiungere un giocatore.'),
      for (final seat in _seats.values.where(
        (seat) => seat.device < 0 || _devices.contains(seat.device),
      ))
        _seatPicker(seat),
      const SizedBox(height: 16),
      FilledButton(
        onPressed:
            _seats.keys.where((id) => id < 0 || _devices.contains(id)).length <
                2
            ? null
            : _start,
        child: const Text('Inizia il primo fight'),
      ),
    ],
  );

  Widget _seatPicker(_LocalSeat seat) {
    final profile = widget.profiles[seat.profile];
    final heroes = LiteHero.values.where(profile.canPlay).toList();
    final weapons = profile.startingWeapons.toSet().toList();
    final fixed = seat.hero.fixedWeapon;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(seat.label),
            DropdownButton<int>(
              value: seat.profile,
              items: [
                for (var i = 0; i < widget.profiles.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text('Salvataggio ${i + 1}'),
                  ),
              ],
              onChanged: (i) => setState(() {
                if (i == null) return;
                seat.profile = i;
                final next = widget.profiles[i];
                if (!next.canPlay(seat.hero)) seat.hero = LiteHero.evasore;
                if (!next.startingWeapons.contains(seat.weapon))
                  seat.weapon = LiteWeapon.spadaScudo;
              }),
            ),
            DropdownButton<LiteHero>(
              value: seat.hero,
              items: [
                for (final hero in heroes)
                  DropdownMenuItem(
                    value: hero,
                    child: Text(widget.heroNames[hero] ?? hero.name),
                  ),
              ],
              onChanged: (hero) => setState(() {
                if (hero != null) seat.hero = hero;
              }),
            ),
            if (fixed != null)
              Text(fixed.label)
            else
              DropdownButton<LiteWeapon>(
                value: seat.weapon,
                items: [
                  for (final weapon in weapons)
                    DropdownMenuItem(value: weapon, child: Text(weapon.label)),
                ],
                onChanged: (weapon) => setState(() {
                  if (weapon != null) seat.weapon = weapon;
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _shop(LiteRun run) {
    final match = run.tctMatch!;
    final remaining = match.shoppingRemaining!;
    final seconds = (remaining.inMilliseconds / 1000).ceil();
    final clock =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final shops = LiteTctCatalog.shopsOf(match);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Acquisti · $clock',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(
          'Vince ${_seats.values.firstWhere((seat) => seat.slot == match.results.last.winner).label}',
        ),
        const Text(
          'Controller: croce per cambiare banco o articolo · A acquista',
        ),
        for (final seat in _seats.values) _shopSeat(run, seat, shops),
      ],
    );
  }

  Widget _shopSeat(LiteRun run, _LocalSeat seat, List<LiteTctShop> shops) {
    final match = run.tctMatch!;
    final cursor = _market[seat.slot] ?? (shop: 0, offer: 0);
    final offers = shops.isEmpty
        ? const <LiteTctOffer>[]
        : LiteTctCatalog.offersOf(match, shops[cursor.shop]);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${seat.label} · ${match.balanceOf(seat.slot)} Obser'),
            Wrap(
              runSpacing: 4,
              spacing: 6,
              children: [
                for (final (index, shop) in shops.indexed)
                  ChoiceChip(
                    label: Text(shop.label),
                    selected: cursor.shop == index,
                    onSelected: (_) => setState(
                      () => _market[seat.slot] = (shop: index, offer: 0),
                    ),
                  ),
              ],
            ),
            if (offers.isEmpty)
              const Text('Nessuna offerta in questa partita.'),
            for (final (index, offer) in offers.indexed)
              ListTile(
                dense: true,
                selected: index == cursor.offer,
                leading: switch (OculumLiteArena.tctOfferArt(offer)) {
                        final icon? => Image(image: icon, width: 34, height: 34,
                            excludeFromSemantics: true),
                        null => null,
                      },
                title: Text(offer.label),
                subtitle: offer.description == null
                    ? null
                    : Text(offer.description!),
                trailing: _purchaseButton(run, seat.slot, offer),
              ),
          ],
        ),
      ),
    );
  }

  Widget _purchaseButton(LiteRun run, String slot, LiteTctOffer offer) {
    final price = run.tctOfferPrice(slot, offer.shop.name, offer.id);
    return TextButton(
      onPressed: price == null ? null : () => _buy(slot, offer),
      child: Text(price == null ? 'Indisponibile' : '$price Obser'),
    );
  }

  Widget _arena(LiteRun run) {
    final match = run.tctMatch!;
    final hostsKeyboard = match.hostSlot == 'keyboard';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              Text('Fight ${match.currentFight?.round ?? 0}/3'),
              for (final (index, seat) in _seats.values.indexed)
                SizedBox(
                  width: 135,
                  child: Column(
                    children: [
                      Text(seat.label, overflow: TextOverflow.ellipsis),
                      OculumLitePlayerLifeBar(
                        seat: index,
                        value: seat.slot == match.hostSlot
                            ? run.hp / run.maxHp
                            : run.coopFighter(seat.slot)!.hp /
                                  run.coopFighter(seat.slot)!.maxHp,
                      ),
                      if (run.irideHealingVisible(run.coopFighter(seat.slot)))
                        Text(
                          'Iride · ${run.irideHealsRemaining(run.coopFighter(seat.slot))}/3 cure',
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              OculumLiteArena(
                run: run,
                wholeArena: true,
                onAim: !hostsKeyboard || _paused
                    ? null
                    : (target) {
                        _aim = target;
                        run.lookAt(target);
                      },
                onAttackHeld: !hostsKeyboard || _paused
                    ? null
                    : run.setAttackHeld,
                onAttack: !hostsKeyboard || _paused ? null : run.attack,
                onTalent: !hostsKeyboard || _paused ? null : run.special,
              ),
              if (_paused)
                ColoredBox(
                  color: const Color(0xcc130e16),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FilledButton(
                          onPressed: _togglePause,
                          child: const Text('Riprendi'),
                        ),
                        TextButton(
                          onPressed: _leaveMatch,
                          child: const Text('Torna alla scelta locale'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            'Controller: LS movimento · RS mira · RT attacco · LT blocco · LB scatto · RB talento · A ricarica · Y Open · X tecnica · B Art · Croce pergamene · L3 cura · R3 abilità speciale · LT+X cambia arma · Start pausa',
          ),
        ),
        if (hostsKeyboard)
          const Text(
            'WASD · Mouse · F blocco · Shift scatto · V talento · Spazio Open · E Art · G tecnica · H cura · R ricarica · Q/1/2/3 pergamene',
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final run = _run;
    return Scaffold(
      appBar: AppBar(title: const Text('Tutti contro tutti · Locale')),
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _key,
        child: switch (run?.tctMatch?.phase) {
          null => _setup(),
          LiteTctPhase.fighting => _arena(run!),
          LiteTctPhase.shopping => _shop(run!),
          LiteTctPhase.completed => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              for (final result in run!.tctMatch!.results)
                ListTile(
                  title: Text(
                    'Fight ${result.fight.round} · ${_seats.values.firstWhere((seat) => seat.slot == result.winner).label}',
                  ),
                ),
              FilledButton(
                onPressed: _leaveMatch,
                child: const Text('Nuova partita locale'),
              ),
            ],
          ),
        },
      ),
    );
  }
}
