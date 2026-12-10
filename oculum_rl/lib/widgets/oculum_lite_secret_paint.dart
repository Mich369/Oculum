part of 'oculum_lite_arena.dart';

_GroundFinish _secretPlaneFinish(String plane) => switch (plane) {
  'foresta_elementale' => (grain: _GroundGrain.bark,
    shade: const Color(0xff102320), pigment: const Color(0xffa4af75)),
  'sotterraneo_maggiore' => (grain: _GroundGrain.slate,
    shade: const Color(0xff241c28), pigment: const Color(0xffaa83a0)),
  'affogato' => (grain: _GroundGrain.silt,
    shade: const Color(0xff0e3135), pigment: const Color(0xff75c6b6)),
  'isole' => (grain: _GroundGrain.dust,
    shade: const Color(0xff25233b), pigment: const Color(0xffc8bddb)),
  'postea' => (grain: _GroundGrain.brass,
    shade: const Color(0xff14212c), pigment: const Color(0xffdca473)),
  'ghiaccio' => (grain: _GroundGrain.crystal,
    shade: const Color(0xff162b4c), pigment: const Color(0xffb7e7ef)),
  'morti' => (grain: _GroundGrain.dust,
    shade: const Color(0xff241c22), pigment: const Color(0xffd6c0a3)),
  'oblio' => (grain: _GroundGrain.slate,
    shade: const Color(0xff201a33), pigment: const Color(0xff9187b7)),
  'sacro' => (grain: _GroundGrain.brass,
    shade: const Color(0xff4a2d20), pigment: const Color(0xffe6c578)),
  'shadow_hell' => (grain: _GroundGrain.crystal,
    shade: const Color(0xff1a1428), pigment: const Color(0xffd587bd)),
  _ => (grain: _GroundGrain.slate,
    shade: const Color(0xff411a20), pigment: const Color(0xffe28357)),
};

void _paintSecretPlaneWash(Canvas canvas, LiteRun run) {
  final floor = run.secretFloor!;
  final finish = _secretPlaneFinish(floor.plane);
  final world = Rect.fromLTWH(0, 0, run.width, run.height);
  final arrival = floor.arrival;
  final entrance = Offset(arrival.x, arrival.y);
  canvas.drawRect(world, Paint()
    ..shader = ui.Gradient.linear(
      entrance, world.topRight,
      [
        finish.shade.withValues(alpha: .44),
        finish.pigment.withValues(alpha: .13),
        finish.shade.withValues(alpha: .39),
      ],
      [0.0, .48, 1.0],
    ));

  // Local pools of pigment are clipped to the actual land by the caller.
  final light = finish.pigment.withValues(alpha: .17);
  final clear = finish.pigment.withValues(alpha: 0);
  for (final slab in run.visibleSuspendedPlatforms) {
    if (slab.bridge) continue;
    final bounds = _platformRect(slab);
    if (bounds.width < 5 || bounds.height < 4) continue;
    final lightAt = bounds.center + Offset(bounds.width * .14, -bounds.height * .18);
    final radius = math.max(bounds.width, bounds.height) * .62;
    canvas.drawCircle(lightAt, radius, Paint()
      ..shader = ui.Gradient.radial(lightAt, radius, [light, clear], [0.0, 1.0]));
  }
}

class _SecretBossAtlas {
  const _SecretBossAtlas(
    this.asset,
    this.width,
    this.restWidth,
    this.restHeight, {
    this.mobileWindup = false,
  });

  final AssetImage asset;
  final double width;
  final int restWidth, restHeight;
  final bool mobileWindup;
  double get height => width * restHeight / restWidth;
}

const _irideficeEffects = AssetImage(
  'assets/oculum/lite/secret/iridefice-effetti-ink.webp',
);
final _secretFxSampling = Paint()..filterQuality = FilterQuality.low;

void _secretAtlasCell(
  Canvas canvas,
  ui.Image atlas,
  int frame,
  Rect destination,
  Paint sampling,
) {
  const cell = 256.0;
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH((frame % 4) * cell, (frame ~/ 4) * cell, cell, cell),
    destination,
    sampling,
  );
}

void _paintSecretBoss(
  Canvas canvas,
  _SecretBossAtlas spec,
  ui.Image? atlas,
  LiteEnemy enemy,
  double actorScale,
  double lead,
) {
  if (atlas == null) {
    if (enemy.hp > 0) {
      final width = spec.width / actorScale;
      _oval(
        canvas,
        Offset.zero,
        width * .4,
        width * .17,
        const Color(0x664e2827),
        stroke: const Color(0xffd8a36f),
        strokeWidth: .065,
      );
    }
    return;
  }
  final stride = enemy.stride;
  final step = ((stride.distance + stride.speed * lead) * 2.65).floor().isEven;
  final frame = enemy.hp <= 0
      ? 7
      : enemy.strikePose > 0
      ? 6
      : enemy.attacking &&
            spec.mobileWindup &&
            stride.speed > 3.8 &&
            enemy.windup < .25
      ? (step ? 3 : 4)
      : enemy.attacking
      ? 5
      : stride.speed > 3.8
      ? (step ? 3 : 4)
      : stride.speed > .1
      ? (step ? 1 : 2)
      : 0;
  final unit = spec.width / spec.restWidth / actorScale;
  _secretAtlasCell(
    canvas,
    atlas,
    frame,
    Rect.fromLTWH(-128 * unit, -240 * unit, 256 * unit, 256 * unit),
    _monsterSampler,
  );
}

void _paintSecretAnchors(
  Canvas canvas,
  Offset origin,
  List<({math.Point<double> at, bool active, bool intact})> anchors,
  ui.Image? atlas,
) {
  final line = Paint()
    ..color = const Color(0xffd59766)
    ..strokeWidth = .09
    ..style = PaintingStyle.stroke;
  for (final anchor in anchors) {
    final at = _offset(anchor.at);
    if (anchor.active && anchor.intact) {
      final span = at - origin;
      if (atlas == null) {
        canvas.drawLine(origin, at, line);
      } else {
        canvas.save();
        canvas.translate(origin.dx, origin.dy);
        canvas.rotate(span.direction);
        _secretFxSampling.color = const Color(0xddffffff);
        _secretAtlasCell(
          canvas,
          atlas,
          4,
          Rect.fromLTWH(0, -.8, span.distance, 1.6),
          _secretFxSampling,
        );
        canvas.restore();
      }
      canvas.drawCircle(at, .61, line);
    }
    if (atlas != null) {
      _secretFxSampling.color = anchor.active && anchor.intact
          ? const Color(0xffffffff)
          : const Color(0x99ffffff);
      _secretAtlasCell(
        canvas,
        atlas,
        anchor.intact ? 2 : 3,
        Rect.fromCenter(
          center: at - const Offset(0, .65),
          width: 1.9,
          height: 2.2,
        ),
        _secretFxSampling,
      );
    }
  }
}

void _paintSecretCue(
  Canvas canvas,
  LiteSecretCue cue, {
  required bool terrain,
  ui.Image? irideficeEffects,
}) {
  final origin = _offset(cue.origin);
  final target = _offset(cue.target);
  final heading = target - origin;
  final length = heading.distance;
  final forward = length > .001 ? heading / length : const Offset(1, 0);
  final side = Offset(-forward.dy, forward.dx);
  final angle = math.atan2(forward.dy, forward.dx);
  final tint = switch (cue.id) {
    'aureola-raggio' || 'aureola-caccia' => const Color(0xffe8cc93),
    'ferro-spina' || 'ferro-presa' => const Color(0xffb3a3e9),
    'malleus-wash' || 'concha-slide' => const Color(0xff6bb7dc),
    'cielo-spina' || 'cielo-presa' => const Color(0xffa8dfeb),
    'tempesta-soffio' => const Color(0xffbee0df),
    'tempesta-fulmine' => const Color(0xfff3a1fa),
    'pistoni-urto' => const Color(0xffff9e5d),
    'pistoni-piastre' => const Color(0xffcfc4a1),
    'aurore-falciata' || 'aurore-scarto' => const Color(0xffb4e3fc),
    'traghetto-raggio' || 'traghetto-riparo' => const Color(0xffc3c393),
    'nomi-linfa' || 'ceri-linfa' => const Color(0xffbad196),
    'nomi-puntura' ||
    'riflesso-affondo' ||
    'riflesso-caccia' => const Color(0xffd194d4),
    'ceri-raggio' => const Color(0xfff8d789),
    'giudizio-falciata' || 'giudizio-passo' => const Color(0xffff906a),
    _ =>
      terrain
          ? const Color(0xff86c9c7)
          : cue.support
          ? const Color(0xffaabea1)
          : switch (cue.element) {
              'solare' || 'luce' || 'angelico' => const Color(0xffedd692),
              'buio' || 'oblio' || 'necrotico' => const Color(0xffb18bd0),
              'fulmine' => const Color(0xffe6acf0),
              'terra' || 'roccia' || 'natura' => const Color(0xffb9a376),
              'acqua' || 'ghiaccio' || 'nuvola' => const Color(0xff94cfeb),
              'diabolico' || 'lava' => const Color(0xffef9876),
              _ => const Color(0xfff7aa66),
            },
  };
  final progress = (1 - cue.remaining / cue.duration).clamp(0.0, 1.0);
  final area = Path()..fillType = PathFillType.evenOdd;
  final field = Rect.fromCircle(center: origin, radius: cue.radius);

  switch (cue.shape) {
    case 'ring':
      area
        ..addOval(Rect.fromCircle(center: target, radius: cue.radius))
        ..addOval(Rect.fromCircle(center: target, radius: cue.width));
    case 'circle':
      area.addOval(Rect.fromCircle(center: target, radius: cue.radius));
    case 'cone':
      final half = math.acos(cue.span.clamp(-1, 1));
      area
        ..moveTo(origin.dx, origin.dy)
        ..arcTo(field, angle - half, half * 2, false)
        ..close();
    case 'sectors':
      final half = math.acos(cue.span.clamp(-1, 1)) / 2;
      final middle = Rect.fromCircle(center: origin, radius: cue.width);
      for (final facing in [angle, angle + math.pi]) {
        area
          ..arcTo(field, facing - half, half * 2, true)
          ..arcTo(middle, facing + half, -half * 2, false)
          ..close();
      }
    default:
      final end = origin + forward * cue.radius;
      area.addPolygon([
        origin + side * cue.width,
        end + side * cue.width,
        end - side * cue.width,
        origin - side * cue.width,
      ], true);
  }

  canvas.drawPath(
    area,
    Paint()..color = tint.withValues(alpha: .10 + progress * .13),
  );
  if (irideficeEffects != null) {
    final frame = switch (cue.id) {
      'orlo' => progress < .55 ? 1 : 0,
      'esterno' => 0,
      'frattura' => 7,
      'chiusura' => progress < .55 ? 5 : 6,
      _ => null,
    };
    if (frame != null) {
      final center = cue.shape == 'sectors' ? origin : target;
      final diameter = cue.radius * 2.42;
      canvas.save();
      canvas.clipPath(area);
      canvas.translate(center.dx, center.dy);
      if (cue.shape == 'sectors') canvas.rotate(angle);
      _secretFxSampling.color = Color.fromRGBO(
        255,
        255,
        255,
        .21 + progress * .41,
      );
      _secretAtlasCell(
        canvas,
        irideficeEffects,
        frame,
        Rect.fromCenter(center: Offset.zero, width: diameter, height: diameter),
        _secretFxSampling,
      );
      canvas.restore();
    }
  }
  canvas.drawPath(
    area,
    Paint()
      ..color = tint.withValues(alpha: .65 + progress * .35)
      ..strokeWidth = .045 + progress * .035
      ..style = PaintingStyle.stroke,
  );
}

void _paintSecretArtPending(Canvas canvas, double width) {
  _oval(
    canvas,
    Offset.zero,
    width * .42,
    width * .18,
    const Color(0x69392b33),
    stroke: const Color(0xffcfa27a),
    strokeWidth: .048,
  );
}

void _paintSecretWovenCover(Canvas canvas, Rect ground) {
  final left = ground.left, top = ground.top, right = ground.right;
  final y = ground.bottom;
  final hatch = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .04
    ..color = const Color(0xff9d8b62);
  final fibres = Path()
    ..moveTo(left - .08, y)
    ..quadraticBezierTo(left + .02, top - .39, left + .15, top - .64)
    ..lineTo(right - .14, top - .55)
    ..quadraticBezierTo(right + .02, top - .33, right + .025, y - .04)
    ..close();
  canvas.drawPath(fibres, Paint()..color = const Color(0xff302a24));
  canvas.save();
  canvas.clipPath(fibres);
  final width = ground.width;
  for (var index = 0; index < 8; index++) {
    final x = left + (index - 2) * width / 5;
    final twine = Path()
      ..moveTo(x - .22, y)
      ..quadraticBezierTo(x + .48, top + .36, x + .52, top - .63);
    canvas.drawPath(twine, hatch);
  }
  hatch
    ..color = const Color(0xff685a41)
    ..strokeWidth = .05;
  for (var index = 0; index < 5; index++) {
    final row = top - .51 + .29 * index;
    final twine = Path()
      ..moveTo(left, row)
      ..quadraticBezierTo(ground.center.dx, row - .17, right, row + .11);
    canvas.drawPath(twine, hatch);
  }
  canvas.restore();
  hatch
    ..color = const Color(0xffc1aa76)
    ..strokeWidth = .062;
  canvas.drawPath(fibres, hatch);
}

const _secretBossAtlases = {
  'base_sotterraneo_02': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/pipistrello-risonante.webp'),
    1.58,
    194,
    148,
    mobileWindup: true,
  ),
  'base_sotterraneo_10': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/lucertola-scavatrice.webp'),
    1.75,
    213,
    141,
    mobileWindup: true,
  ),
  'habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale':
      _SecretBossAtlas(
        AssetImage('assets/oculum/lite/secret/pipistrello-buio-minerale.webp'),
        2.42,
        209,
        187,
        mobileWindup: true,
      ),
  'affogato_razziatore_delle_fronde': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/razziatore-fronde.webp'),
    2.10,
    197,
    214,
    mobileWindup: true,
  ),
  'habitat_affogato_granchio_delle_anfore': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/granchio-anfore.webp'),
    2.47,
    214,
    156,
    mobileWindup: true,
  ),
  'eiva_razza_cisterne_variante_natura': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/razza-cisterne-natura.webp'),
    3.05,
    228,
    177,
    mobileWindup: true,
  ),
  'base_affogato_04': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/carpa-lanterna.webp'),
    1.48,
    208,
    176,
    mobileWindup: true,
  ),
  'affogato_tessitore_della_corrente_variante_spirituale': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/undathread-spirituale.webp'),
    1.89,
    215,
    208,
    mobileWindup: true,
  ),
  'habitat_affogato_medusa_del_porto_nero': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/medusa-porto-nero.webp'),
    2.28,
    174,
    188,
    mobileWindup: true,
  ),
  'habitat_isole_falena_dei_cristalli_di_pioggia': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/falena-cristalli-pioggia.webp'),
    2.43,
    198,
    153,
    mobileWindup: true,
  ),
  'habitat_postea_ratto_portabatterie': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/ratto-portabatterie.webp'),
    1.71,
    223,
    156,
    mobileWindup: true,
  ),
  'habitat_postea_anguilla_del_trasformatore': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/anguilla-trasformatore.webp'),
    2.89,
    222,
    135,
    mobileWindup: true,
  ),
  'habitat_postea_granchio_delle_rotaie': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/granchio-rotaie.webp'),
    3.05,
    218,
    134,
    mobileWindup: true,
  ),
  'habitat_postea_falena_al_neon_runico': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/falena-neon-runico.webp'),
    2.43,
    220,
    150,
    mobileWindup: true,
  ),
  'habitat_postea_regina_delle_officine': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/regina-officine.webp'),
    4.62,
    208,
    165,
    mobileWindup: true,
  ),
  'habitat_ghiaccio_granchio_del_lago_cieco': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/granchio-lago-cieco.webp'),
    2.69,
    210,
    150,
    mobileWindup: true,
  ),
  'habitat_ghiaccio_lumaca_della_brina_cava': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/lumaca-brina-cava.webp'),
    2.33,
    189,
    153,
    mobileWindup: true,
  ),
  'habitat_ghiaccio_ragno_del_cristallo_gelato': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/ragno-cristallo-gelato.webp'),
    2.49,
    218,
    196,
    mobileWindup: true,
  ),
  'habitat_ghiaccio_riccio_delle_schegge_pallide': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/riccio-schegge-pallide.webp'),
    1.81,
    183,
    154,
    mobileWindup: true,
  ),
  'habitat_ghiaccio_regina_del_disgelo_nero': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/regina-disgelo-nero.webp'),
    4.80,
    191,
    141,
    mobileWindup: true,
  ),
  'habitat_morti_topo_delle_urne': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/topo-urne.webp'),
    1.37,
    195,
    94,
    mobileWindup: true,
  ),
  'habitat_morti_falena_del_sudario': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/falena-sudario.webp'),
    2.66,
    218,
    153,
    mobileWindup: true,
  ),
  'blade_skull': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/teschio-lama.webp'),
    2.17,
    179,
    136,
    mobileWindup: true,
  ),
  'habitat_morti_ragno_di_falangi': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/ragno-falangi.webp'),
    2.54,
    192,
    156,
    mobileWindup: true,
  ),
  'habitat_morti_serpente_delle_vertebre': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/serpente-vertebre.webp'),
    3.69,
    171,
    173,
    mobileWindup: true,
  ),
  'habitat_oblio_falena_delle_pagine_vuote': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/falena-pagine-vuote.webp'),
    2.67,
    214,
    155,
    mobileWindup: true,
  ),
  'habitat_oblio_segugio_senza_ricordo': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/segugio-senza-ricordo-ink.webp'),
    2.78,
    174,
    168,
    mobileWindup: true,
  ),
  'habitat_sacro_segugio_delle_reliquie': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/segugio-reliquie-ink.webp'),
    2.76,
    220,
    164,
    mobileWindup: true,
  ),
  'habitat_sacro_scarabeo_dell_altare_solare': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/scarabeo-altare-solare-ink.webp'),
    2.70,
    214,
    170,
    mobileWindup: true,
  ),
  'habitat_sacro_aberrazione_del_coro_diviso': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/aberrazione-coro-diviso-ink.webp'),
    3.80,
    212,
    169,
    mobileWindup: true,
  ),
  'habitat_sacro_serpente_del_sigillo_santo': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/serpente-sigillo-santo-ink.webp'),
    3.35,
    190,
    155,
    mobileWindup: true,
  ),
  'habitat_shadow_hell_falena_dell_aureola_infetta': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/falena-aureola-infetta-ink.webp'),
    2.99,
    199,
    152,
    mobileWindup: true,
  ),
  'habitat_shadow_hell_ragno_dei_sigilli_corrotti': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/ragno-sigilli-corrotti-ink.webp'),
    2.84,
    213,
    173,
    mobileWindup: true,
  ),
  'habitat_shadow_hell_serpente_dell_ombra_diabolica': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/serpente-ombra-diabolica-ink.webp'),
    3.40,
    220,
    184,
    mobileWindup: true,
  ),
  'base_foresta_02': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/riccio-ambra-viva.webp'),
    1.35,
    203,
    177,
    mobileWindup: true,
  ),
  'habitat_foresta_elementale_pantera_del_sottobosco_oscuro': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/pantera-sottobosco-oscuro.webp'),
    2.95,
    223,
    145,
    mobileWindup: true,
  ),
  'base_foresta_03': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/volpe-radici.webp'),
    1.82,
    210,
    189,
    mobileWindup: true,
  ),
  'habitat_foresta_elementale_scarabeo_del_prisma': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/scarabeo-prisma.webp'),
    2.06,
    205,
    169,
    mobileWindup: true,
  ),
  'habitat_foresta_elementale_tartaruga_delle_radici': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/tartaruga-radici.webp'),
    2.58,
    219,
    179,
    mobileWindup: true,
  ),
  'habitat_foresta_elementale_gufo_della_nebbia_viva': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/gufo-nebbia-viva.webp'),
    2.54,
    194,
    149,
    mobileWindup: true,
  ),
  'base_sotterraneo_01': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/granchio-basalto.webp'),
    1.74,
    227,
    155,
    mobileWindup: true,
  ),
  'base_sotterraneo_03': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/scarabeo-ferrigno.webp'),
    1.72,
    220,
    138,
    mobileWindup: true,
  ),
  'habitat_oblio_serpente_dei_nomi_rubati': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/serpente-nomi-rubati.webp'),
    3.65,
    213,
    138,
    mobileWindup: true,
  ),
  'habitat_sacro_falena_dei_ceri_eterni': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/falena-ceri-eterni.webp'),
    2.80,
    206,
    150,
    mobileWindup: true,
  ),
  'habitat_shadow_hell_segugio_dal_riflesso_obliterato': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/segugio-riflesso-obliterato.webp'),
    2.65,
    220,
    98,
    mobileWindup: true,
  ),
  'habitat_vero_inferno_falena_dell_ultimo_giudizio': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/falena-ultimo-giudizio.webp'),
    2.80,
    203,
    148,
    mobileWindup: true,
  ),
  'smiling_storm': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/tempesta-sorridente.webp'),
    3.80,
    223,
    190,
    mobileWindup: true,
  ),
  'habitat_postea_mantide_a_pistoni': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/mantide-pistoni.webp'),
    2.55,
    178,
    149,
    mobileWindup: true,
  ),
  'habitat_ghiaccio_tessitrice_delle_aurore': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/tessitrice-aurore.webp'),
    2.70,
    193,
    219,
    mobileWindup: true,
  ),
  'habitat_morti_scheletro_del_traghettatore': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/scheletro-traghettatore.webp'),
    1.95,
    201,
    170,
    mobileWindup: true,
  ),
  'habitat_foresta_elementale_mantide_dell_aureola': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/mantide-aureola.webp'),
    2.50,
    207,
    184,
    mobileWindup: true,
  ),
  'habitat_sotterraneo_maggiore_rospo_del_ferro_lunare': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/rospo-ferro-lunare.webp'),
    2.40,
    205,
    149,
    mobileWindup: true,
  ),
  'eiva_serracapo_mosaici_variante_acqua': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/malleysaw-marea-chiara.webp'),
    2.70,
    216,
    182,
    mobileWindup: true,
  ),
  'habitat_isole_razza_del_cielo_basso': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/razza-cielo-basso.webp'),
    3.40,
    194,
    132,
    mobileWindup: true,
  ),
  'secret_iridefice': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/iridefice-ink.webp'),
    8.60,
    190,
    187,
  ),
  'secret_innesto': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/dendral-ink.webp'),
    5.80,
    162,
    176,
  ),
  'secret_vaelis': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/vaelis-ink.webp'),
    5.50,
    106,
    202,
  ),
  'secret_argine09': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/argine09-ink.webp'),
    5.40,
    208,
    163,
  ),
  'secret_cartografo': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/cartografo-ink.webp'),
    4.20,
    147,
    230,
  ),
  'habitat_sotterraneo_maggiore_regina_delle_montagne_rovesciate':
      _SecretBossAtlas(
        AssetImage('assets/oculum/lite/secret/regina-montagne-rovesciate.webp'),
        7.25,
        198,
        151,
      ),
  'habitat_affogato_regina_degli_abissi_respirabili': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/regina-abissi-respirabili.webp'),
    6.90,
    200,
    166,
  ),
  'habitat_isole_regina_dei_nidi_tempestosi': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/regina-nidi-tempestosi.webp'),
    7.60,
    161,
    170,
  ),
  'habitat_ghiaccio_drago_della_notte_polare': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/drago-notte-polare.webp'),
    8.10,
    199,
    113,
  ),
  'habitat_morti_re_del_corteo_senza_fine': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/re-corteo-senza-fine.webp'),
    5.25,
    182,
    172,
  ),
  'habitat_oblio_divoratore_degli_ultimi_nomi': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/divoratore-ultimi-nomi.webp'),
    7.80,
    215,
    113,
  ),
  'habitat_vero_inferno_sovrano_della_fiamma_originaria': _SecretBossAtlas(
    AssetImage('assets/oculum/lite/secret/sovrano-fiamma-originaria.webp'),
    8.10,
    219,
    203,
  ),
};
