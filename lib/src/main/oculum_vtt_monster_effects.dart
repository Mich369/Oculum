part of '../../main.dart';

const _monsterFxArt = <String, String>{
  'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261202_c_render_f_a8598980.webp':
      'orea_gambio-C',
  'assets/oculum/home_art_authored/theme_golem_carne_canon_20261129_g_e0a77fed.webp':
      'golem_carne-G',
  'assets/oculum/home_art_authored/theme_golem_carne_canon_20261129_i1_96bec9b8.webp':
      'golem_carne-I1',
  'assets/oculum/home_art_authored/theme_golem_carne_canon_20261129_j1_5994475a.webp':
      'golem_carne-J1',
  'assets/oculum/home_art_authored/theme_eiva_rondine_guglie_canon_20261129_f_86255a0f.webp':
      'eiva_rondine_guglie-F',
  'assets/oculum/home_art_authored/theme_eiva_rondine_guglie_canon_20261129_i_61e2536d.webp':
      'eiva_rondine_guglie-I',
  'assets/oculum/home_art_authored/theme_eiva_rondine_guglie_canon_20261129_j_0fca3cdf.webp':
      'eiva_rondine_guglie-J',
  'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_c_83871ed0.webp':
      'orea_gambio-C',
  'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_h_12051427.webp':
      'orea_gambio-H',
  'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_i_86fc6b7e.webp':
      'orea_gambio-I',
  'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261129_j_3f4deb9d.webp':
      'orea_gambio-J',
};

extension _OculumMonsterBoardEffects on _OculumHomePageState {
  String get _fxRoom => '${realtimeService?.roomId ?? ''}|$activeCampaignId';
  MonsterEffectGate get _fxGate {
    if (monsterEffectGate?.room != _fxRoom) {
      monsterEffectGate = MonsterEffectGate(_fxRoom);
    }
    return monsterEffectGate!;
  }

  bool _fxVisible(Map token) =>
      vttHasPermission('view') && oculumMapTokenPublic(token);

  bool _canIdentifyEffect(Map token) =>
      _fxVisible(token) &&
      !_oculumVttBool(token['forgottenByBalena']) &&
      token['name'] != '???';

  String? _effectArt(Map<String, dynamic> token) {
    final tag = '${token['sheetTag'] ?? token['ownerTag'] ?? ''}';
    if (tag.isEmpty || !_canIdentifyEffect(token)) return null;
    if (!vttUsesLocalMasterRoomState) {
      final rows = realtimeVisibleInitiativeSnapshot['tokens'];
      if (rows is! List) return null;
      final visible = rows
          .whereType<Map>()
          .where((row) => oculumSameSheetIdentity(row['id'], tag))
          .singleOrNull;
      if (visible == null || !_canIdentifyEffect(visible)) return null;
      return _monsterFxArt[visible['spriteAssetPath']];
    }
    final idx = localSheetIndexForOculumTag(tag);
    if (idx >= 0) {
      final sheet = schedePersonaggio[idx];
      final appearance = sheet['monsterAppearance'];
      final theme = appearance is Map
          ? oculumMonsterThemeById(
              '${appearance['themeId'] ?? ''}',
              grade: localMapTokenGrade(token),
            )
          : null;
      if (theme != null && theme.monster.id == sheet['monsterBookSourceId']) {
        final asset = theme.illustration;
        if (_monsterFxArt.containsKey(asset)) return _monsterFxArt[asset];
      }
    }
    final actor = masterInitiativeTokens
        .where((row) => combatTokenMatchesSheet(row, tag))
        .firstOrNull;
    if (actor == null) return null;
    return _monsterFxArt[masterInitiativeTokenSpriteAsset(actor)];
  }

  void _appliedMonsterMove(
    Map<String, dynamic> packet,
    Map<String, dynamic> token,
    (double, double) before,
  ) {
    if (_fxGate.movement(
      appliedRoom: _fxRoom,
      verifiedSequence: readIntValue(packet['serverSequence']),
      historical:
          packet['historicalFx'] == true || packet['suppressFx'] == true,
      visible: _fxVisible(token),
      applied: true,
      before: before,
      after: (localMapTokenAxis(token, 'x'), localMapTokenAxis(token, 'y')),
    )) {
      _showMonsterEffect(token, token, false);
    }
  }

  void _appliedMonsterImpact(
    Map<String, dynamic> request,
    Map<String, dynamic> payload,
    OculumAttackOutcome outcome,
  ) {
    final encounter = '${request['encounterId'] ?? ''}';
    final targetTag = '${request['targetTag'] ?? ''}';
    final receipt = payload['damageReceipt'];
    final landed =
        outcome != OculumAttackOutcome.avoided &&
        !(receipt is Map &&
            receipt.containsKey('landedStrikes') &&
            readIntValue(receipt['landedStrikes']) <= 0);
    if (!_fxGate.impact(
      appliedRoom: _fxRoom,
      encounter: encounter,
      request: '${request['id'] ?? ''}',
      target: targetTag,
      pendingToResolved: true,
      landed: landed,
      historical:
          payload['historicalFx'] == true ||
          payload['suppressFx'] == true ||
          request['historicalFx'] == true ||
          request['suppressFx'] == true,
      visible: true,
    )) {
      return;
    }
    final tokens = vttUsesLocalMasterRoomState
        ? localMapTokens
        : realtimeVisibleVttScene?.tokens;
    if (tokens == null || encounter != onlineCombatEncounterId) return;
    Map<String, dynamic>? find(String tag) => tokens
        .where(
          (t) => oculumSameSheetIdentity(t['sheetTag'] ?? t['ownerTag'], tag),
        )
        .singleOrNull;
    final actor = find('${request['sourceTag'] ?? ''}'),
        target = find(targetTag);
    if (actor != null && target != null) {
      _showMonsterEffect(actor, target, true);
    }
  }

  void _showMonsterEffect(
    Map<String, dynamic> actor,
    Map<String, dynamic> target,
    bool impact,
  ) {
    final art = _effectArt(actor);
    if (art == null || !_canIdentifyEffect(target) || !mounted) return;
    final scene = vttUsesLocalMasterRoomState
        ? activeVttScene
        : realtimeVisibleVttScene;
    if (scene == null) return;
    final entry = (
      room: _fxRoom,
      scene: scene.id,
      source: '${actor['id']}',
      token: '${target['id']}',
      asset:
          'assets/oculum/monster_fx/$art-${impact ? 'colpo' : 'movimento'}-fx.webp',
      serial: ++monsterFxSerial,
    );
    monsterFx.add(entry);
    vttCanvasRevision.value++;
    final ms = art.startsWith('golem_')
        ? 990
        : art.startsWith('eiva_')
        ? 810
        : 720;
    Future<void>.delayed(Duration(milliseconds: ms), () {
      if (mounted && monsterFx.remove(entry)) vttCanvasRevision.value++;
    });
  }

  Iterable<Widget> _monsterFxLayers(
    OculumVttScene scene,
    List<Map<String, dynamic>> tokens,
    double width,
    double height,
  ) sync* {
    if (monsterFx.isEmpty) return;
    final minimal =
        modalitaLeggera ||
        modalitaVeloce ||
        vttState.graphicsQuality == 'low' ||
        MediaQuery.disableAnimationsOf(context);
    for (final fx in monsterFx) {
      if (fx.room != _fxRoom || fx.scene != scene.id) continue;
      final target = tokens.where((t) => t['id'] == fx.token).singleOrNull;
      final actor = tokens.where((t) => t['id'] == fx.source).singleOrNull;
      if (target == null || actor == null || !_canIdentifyEffect(target)) continue;
      final art = _effectArt(actor);
      if (art == null || !fx.asset.contains('/$art-')) continue;
      final size = max(22.0, scene.tokenDiameterForViewport(target, width) * 1.8);
      final impact = fx.asset.endsWith('-colpo-fx.webp');
      Widget indicator() {
        final color = impact ? const Color(0xFFFFCF80) : const Color(0xFF82EBE1);
        final diameter = (size * .4).clamp(22.0, 34.0);
        return Center(
          child: Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF071923),
              border: Border.all(color: color, width: 1.5),
            ),
            child: Icon(
              impact ? Icons.adjust : Icons.open_with,
              semanticLabel: impact
                  ? t('Colpo', 'Hit')
                  : t('Movimento', 'Movement'),
              size: diameter * .7,
              color: color,
            ),
          ),
        );
      }
      yield Positioned(
        key: ValueKey(fx.serial),
        left: localMapTokenAxis(target, 'x') * width - size / 2,
        top: localMapTokenAxis(target, 'y') * height - size / 2,
        width: size,
        height: size,
        child: IgnorePointer(
          child: minimal
              ? indicator()
              : Image.asset(
                  fx.asset,
                  fit: BoxFit.contain,
                  cacheWidth: size <= 64 ? 192 : 384,
                  errorBuilder: (_, _, _) => indicator(),
                ),
        ),
      );
    }
  }
}
