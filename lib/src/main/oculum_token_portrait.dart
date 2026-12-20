part of '../../main.dart';

/// Clipboard colors belong to the image. An assigned side or team owns the rim.
Color oculumTokenTeamColor(Map token, {Color fallback = Colors.greenAccent}) {
  final side = '${token['side'] ?? ''}'.trim().toLowerCase();
  final standard = const {'enemy', 'neutral', 'ally', 'party'}.contains(side);
  final useSide =
      standard &&
      '${token['fightTeamId'] ?? ''}'.trim().isEmpty &&
      readIntValue(token['fightTeamColorArgb']) == 0;
  return combatParticipantSideColor(
    useSide ? {'side': side} : token,
    neutral: Colors.blueGrey.shade200,
    fallback: fallback,
  );
}

/// The public map carries only the authorized artwork key. Recover its existing
/// focal point without transmitting a private sheet, variant or source ID.
final Map<String, Offset> _tokenFocusByAsset = () {
  final result = <String, Offset>{
    'assets/oculum/home_art_webp/character_haniel_v4.webp': const Offset(
      .5,
      .28,
    ),
  };
  for (final id in const [
    'base_nuvole_02',
    'base_nuvole_05',
    'cavaliere_non_ritorno',
    'deadly_sins',
    'pupazzo_artigliato',
    'guardia_solare',
    'guardia_solare_elite',
    'guardiano_solare',
    'baby_forest_demon_variante_rituale',
    'forest_demon',
    'forest_demon_errato',
    'baby_forest_demon',
    'goblin_king',
  ]) {
    final entry = monsterBookEntryById(id);
    if (entry == null) continue;
    for (final color in oculumMonsterColors(entry)) {
      final theme = OculumMonsterTheme(entry, color);
      final asset = theme.illustration;
      if (asset == null) continue;
      result[asset] =
          theme.desktopSubjectFocus ??
          oculumNarrativeSubjectFocus(id, dedicatedMobile: false);
    }
  }
  final gradeTwo = OculumMonsterTheme.desktopIllustrationForId(
    'orea_gambio',
    grade: 2,
  );
  if (gradeTwo != null) result[gradeTwo] = const Offset(.60, .5);
  return result;
}();

/// One six-sided frame for the map, the editor and every initiative view.
class OculumTokenFrame extends StatelessWidget {
  const OculumTokenFrame({
    super.key,
    required this.size,
    required this.color,
    required this.child,
  });
  final double size;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rim = size * (size < 28 ? .095 : .062);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _TeamRimPainter(color, rim),
        child: Padding(
          padding: EdgeInsets.all(rim),
          child: ClipPath(
            clipper: const HexagonClipper(),
            child: ColoredBox(color: const Color(0xff10121a), child: child),
          ),
        ),
      ),
    );
  }
}

class _TeamRimPainter extends CustomPainter {
  const _TeamRimPainter(this.color, this.rim);
  final Color color;
  final double rim;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = const HexagonClipper().getClip(size);
    final dark = Color.lerp(color, Colors.black, .58)!;
    final light = Color.lerp(color, Colors.white, .42)!;
    final sheen = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [light, color, Color.lerp(color, dark, .6)!, color, dark],
      stops: const [0, .28, .56, .76, 1],
    );
    canvas.drawPath(
      path,
      Paint()..shader = sheen.createShader(Offset.zero & size),
    );
    if (size.shortestSide < 28) return;
    // Narrow outer glint and inset bevel. Nothing is painted over the portrait.
    void edge(double inset, double width, Color tint) {
      final inner = Size.square(size.shortestSide - inset * 2);
      final line = const HexagonClipper()
          .getClip(inner)
          .shift(Offset(inset, inset));
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = tint,
      );
    }

    edge(rim * .16, rim * .22, light);
    edge(rim * .84, rim * .29, dark);
  }

  @override
  bool shouldRepaint(_TeamRimPainter oldDelegate) =>
      color != oldDelegate.color || rim != oldDelegate.rim;
}

extension _OculumTokenPortrait on _OculumHomePageState {
  // Read only the appearance of the linked creature. Never use a player's
  // decorative backdrop as another creature's identity or change a save.
  String _tokenArtwork(Map<String, dynamic> token, {required bool map}) {
    if (token['forgottenByBalena'] == true) return '';
    final published = '${token['spriteAssetPath'] ?? ''}'.trim();
    if (map && vttShowingRemoteScene) {
      return oculumMapArtAllowed(published) ? published : '';
    }
    if (!map && token['_hideEncounterArt'] == true) return '';
    if (!map && !modalitaMaster) {
      if (token['name'] == '???') return '';
      if (oculumMapArtAllowed(published)) return published;
    }
    final index = map
        ? indexForLocalMapToken(token)
        : localSheetIndexForOculumTag(onlineCombatTokenTag(token));
    final sheet = index < 0 ? null : schedePersonaggio[index];
    final source =
        [
              token['monsterBookId'],
              token['monsterBookSourceId'],
              sheet?['monsterBookSourceId'],
            ]
            .map((id) => '${id ?? ''}'.trim())
            .where((id) => id.isNotEmpty)
            .firstOrNull;
    final supplied = [
      published,
      sheet?['spriteAssetPath'],
    ].whereType<String>().where(oculumMapArtAllowed).firstOrNull;
    if (source == null &&
        (map || (modalitaMaster && oculumMapTokenPublic(token)))) {
      final summon = OculumMonsterTheme.summonIllustration(
        kind: token['summonKind'] ?? sheet?['summonKind'],
      );
      if (summon != null) return supplied ?? summon;
    }
    if (source == null && !masterInitiativeTokenUsesHex(token)) {
      return supplied ?? '';
    }
    final resolved = <String, dynamic>{
      ...token,
      if (source != null) ...{'monsterBookId': source, 'type': 'Mostro'},
      'spriteAssetPath': supplied ?? '',
    };
    final appearance = sheet?['monsterAppearance'];
    if (source != null &&
        appearance is Map &&
        (supplied == null ||
            supplied == OculumMonsterTheme.desktopIllustrationForId(source) ||
            (source == 'orea_gambio' &&
                _isStockGambioTokenArtwork(supplied)))) {
      final theme = oculumMonsterThemeById(
        '${appearance['themeId'] ?? ''}',
        grade: readIntValue(sheet?['grado'] ?? token['grade']),
      );
      if (theme != null && theme.monster.id == source) {
        final selected = theme.illustration ?? theme.illustrationMobile;
        if (oculumMapArtAllowed(selected)) return selected!;
      }
    }
    final asset = masterInitiativeTokenSpriteAsset(resolved);
    return oculumMapArtAllowed(asset) ? asset : '';
  }

  String _mapPortrait(Map<String, dynamic> token) {
    final raw = '${token['imageBase64'] ?? ''}'.trim();
    if (raw.isNotEmpty || vttShowingRemoteScene) return raw;
    final index = indexForLocalMapToken(token);
    if (index < 0) return '';
    return '${schedePersonaggio[index]['immaginePersonaggioBase64'] ?? ''}'
        .trim();
  }

  Widget _tokenPicture(
    Map<String, dynamic> token, {
    required double size,
    required Color color,
    required bool map,
    bool full = false,
  }) {
    final forgotten = token['forgottenByBalena'] == true;
    final placeholder = Center(
      child: Icon(
        full
            ? Icons.image_not_supported_outlined
            : forgotten
            ? Icons.question_mark
            : switch (token['side']) {
                'enemy' => Icons.bolt,
                'neutral' => Icons.remove_red_eye,
                _ => Icons.shield,
              },
        color: color,
        size: min(size * .46, 64.0),
      ),
    );
    if (forgotten) return placeholder;
    final side = map
        ? (size * 4).round().clamp(256, 1536)
        : oculumImageCacheDimension(
            context,
            full ? size : size * 2,
            max: full ? 1024 : 512,
          );
    final raw = map
        ? _mapPortrait(token)
        : realtimeEncounterPortrait(token).trim();
    final fit = full ? BoxFit.contain : BoxFit.cover;
    final fallback = Builder(
      builder: (_) {
        final asset = _tokenArtwork(token, map: map);
        if (!oculumMapArtAllowed(asset)) return placeholder;
        final path = oculumMonsterArtworkAsset(asset)!;
        final key = ValueKey(
          '${map ? "vtt" : "turn"}_art_${localMapTokenStableId(token)}',
        );
        final provider = ResizeImage(AssetImage(path), width: side);
        final focus = _tokenFocusByAsset[path];
        if (!full && focus != null) {
          return OculumFocalBackground(
            image: provider,
            imageKey: key,
            focus: focus,
            fallback: placeholder,
          );
        }
        return Image(
          key: key,
          image: provider,
          fit: fit,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => placeholder,
        );
      },
    );
    if (raw.isEmpty) return fallback;
    return OculumAsyncPortrait(
      raw: raw,
      cache: decodedImageBase64Cache,
      fallback: fallback,
      loading: placeholder,
      cacheSide: side,
      fit: fit,
    );
  }
}
