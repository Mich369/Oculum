import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_arena.dart';

const _mantis = 'habitat_foresta_elementale_mantide_dell_aureola';
const _toad = 'habitat_sotterraneo_maggiore_rospo_del_ferro_lunare';
const _malleysaw = 'eiva_serracapo_mosaici_variante_acqua';
const _ray = 'habitat_isole_razza_del_cielo_basso';
const _storm = 'smiling_storm';
const _piston = 'habitat_postea_mantide_a_pistoni';
const _aurora = 'habitat_ghiaccio_tessitrice_delle_aurore';
const _ferryman = 'habitat_morti_scheletro_del_traghettatore';
const _namesSnake = 'habitat_oblio_serpente_dei_nomi_rubati';
const _candleMoth = 'habitat_sacro_falena_dei_ceri_eterni';
const _reflectionHound = 'habitat_shadow_hell_segugio_dal_riflesso_obliterato';
const _judgmentMoth = 'habitat_vero_inferno_falena_dell_ultimo_giudizio';

class _RosterRecordingCanvas extends TestRecordingCanvas {
  @override
  Float64List getTransform() => Matrix4.identity().storage;
}

(LiteRun, LiteEnemy) _foreseen(int depth, String species) {
  final initial = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
  );
  final frame = initial.toJson()
    ..['stage'] = LiteRun.finalStage
    ..['thirdRoom'] = LiteThirdAct.rooms.length
    ..['thirdRoute'] = 2
    ..['stageClear'] = true
    ..['victorious'] = true
    ..['achievements'] = ['campagna-completata', 'atto-iii-completato'];
  final run = LiteRun.fromJson(frame);
  expect(run.enterSecretAct(), isTrue);
  void finishWave() {
    for (final enemy in run.enemies) {
      enemy.hp = 0;
    }
    run.step(.065);
  }

  while (run.secretDepth < depth) {
    while (!run.stageClear) {
      finishWave();
    }
    run.position = LiteSecretAct.exit;
    expect(run.advance(), isTrue);
  }
  LiteEnemy? find() => run.enemies
      .where((enemy) => run.secretEnemyId(enemy) == species)
      .firstOrNull;
  for (var wave = 0; find() == null && wave < 3; wave++) {
    finishWave();
  }
  final enemy = find()!;
  run.enemies.removeWhere((other) => other.id != enemy.id);
  run.clones.clear();
  run.obstacles.clear();
  run.projectiles.clear();
  enemy.position = const Point(64, 27);
  return (run, enemy);
}

LiteSecretCue _arm(
  LiteRun run,
  LiteEnemy enemy,
  int attack,
  Point<double> mark,
) {
  run.position = mark;
  enemy
    ..combatCycle = attack
    ..cooldown = 0
    ..windup = 0
    ..attackTarget = null;
  run.step(.04);
  final cue = run.secretRosterCue(enemy);
  expect(
    cue,
    isNotNull,
    reason:
        'Piano ${run.secretDepth}, Vita ${run.hp}, '
        'PG ${run.position}, creatura ${enemy.position}, ${run.message}',
  );
  return cue!;
}

void _release(LiteRun run, LiteEnemy enemy) {
  for (var tick = 0; tick < 100 && enemy.attacking; tick++) {
    run.step(.012);
  }
  expect(enemy.strikePose, greaterThan(0));
}

void main() {
  testWidgets('ordinary actors render their own stance and windup atlases', (
    tester,
  ) async {
    for (final (depth, species, file) in const [
      (1, 'base_foresta_02', 'riccio-ambra-viva.webp'),
      (
        1,
        'habitat_foresta_elementale_mantide_dell_aureola',
        'mantide-aureola.webp',
      ),
      (
        1,
        'habitat_foresta_elementale_pantera_del_sottobosco_oscuro',
        'pantera-sottobosco-oscuro.webp',
      ),
      (2, 'base_foresta_03', 'volpe-radici.webp'),
      (
        2,
        'habitat_foresta_elementale_scarabeo_del_prisma',
        'scarabeo-prisma.webp',
      ),
      (
        2,
        'habitat_foresta_elementale_tartaruga_delle_radici',
        'tartaruga-radici.webp',
      ),
      (
        2,
        'habitat_foresta_elementale_gufo_della_nebbia_viva',
        'gufo-nebbia-viva.webp',
      ),
      (
        4,
        'habitat_sotterraneo_maggiore_rospo_del_ferro_lunare',
        'rospo-ferro-lunare.webp',
      ),
      (4, 'base_sotterraneo_01', 'granchio-basalto.webp'),
      (4, 'base_sotterraneo_03', 'scarabeo-ferrigno.webp'),
      (5, 'base_sotterraneo_02', 'pipistrello-risonante.webp'),
      (5, 'base_sotterraneo_10', 'lucertola-scavatrice.webp'),
      (
        5,
        'habitat_sotterraneo_maggiore_pipistrello_del_buio_minerale',
        'pipistrello-buio-minerale.webp',
      ),
      (
        7,
        'eiva_serracapo_mosaici_variante_acqua',
        'malleysaw-marea-chiara.webp',
      ),
      (7, 'affogato_razziatore_delle_fronde', 'razziatore-fronde.webp'),
      (7, 'habitat_affogato_granchio_delle_anfore', 'granchio-anfore.webp'),
      (8, 'eiva_razza_cisterne_variante_natura', 'razza-cisterne-natura.webp'),
      (8, 'base_affogato_04', 'carpa-lanterna.webp'),
      (
        8,
        'affogato_tessitore_della_corrente_variante_spirituale',
        'undathread-spirituale.webp',
      ),
      (8, 'habitat_affogato_medusa_del_porto_nero', 'medusa-porto-nero.webp'),
      (10, 'habitat_isole_razza_del_cielo_basso', 'razza-cielo-basso.webp'),
      (
        10,
        'habitat_isole_falena_dei_cristalli_di_pioggia',
        'falena-cristalli-pioggia.webp',
      ),
      (11, 'smiling_storm', 'tempesta-sorridente.webp'),
      (13, 'habitat_postea_ratto_portabatterie', 'ratto-portabatterie.webp'),
      (13, 'habitat_postea_mantide_a_pistoni', 'mantide-pistoni.webp'),
      (
        13,
        'habitat_postea_anguilla_del_trasformatore',
        'anguilla-trasformatore.webp',
      ),
      (14, 'habitat_postea_granchio_delle_rotaie', 'granchio-rotaie.webp'),
      (14, 'habitat_postea_falena_al_neon_runico', 'falena-neon-runico.webp'),
      (14, 'habitat_postea_regina_delle_officine', 'regina-officine.webp'),
      (
        16,
        'habitat_ghiaccio_granchio_del_lago_cieco',
        'granchio-lago-cieco.webp',
      ),
      (
        16,
        'habitat_ghiaccio_lumaca_della_brina_cava',
        'lumaca-brina-cava.webp',
      ),
      (
        16,
        'habitat_ghiaccio_ragno_del_cristallo_gelato',
        'ragno-cristallo-gelato.webp',
      ),
      (
        17,
        'habitat_ghiaccio_riccio_delle_schegge_pallide',
        'riccio-schegge-pallide.webp',
      ),
      (
        17,
        'habitat_ghiaccio_tessitrice_delle_aurore',
        'tessitrice-aurore.webp',
      ),
      (
        17,
        'habitat_ghiaccio_regina_del_disgelo_nero',
        'regina-disgelo-nero.webp',
      ),
      (19, 'habitat_morti_topo_delle_urne', 'topo-urne.webp'),
      (19, 'habitat_morti_falena_del_sudario', 'falena-sudario.webp'),
      (19, 'blade_skull', 'teschio-lama.webp'),
      (
        20,
        'habitat_morti_scheletro_del_traghettatore',
        'scheletro-traghettatore.webp',
      ),
      (20, 'habitat_morti_ragno_di_falangi', 'ragno-falangi.webp'),
      (20, 'habitat_morti_serpente_delle_vertebre', 'serpente-vertebre.webp'),
      (
        22,
        'habitat_oblio_falena_delle_pagine_vuote',
        'falena-pagine-vuote.webp',
      ),
      (
        22,
        'habitat_oblio_segugio_senza_ricordo',
        'segugio-senza-ricordo-ink.webp',
      ),
      (
        23,
        'habitat_oblio_serpente_dei_nomi_rubati',
        'serpente-nomi-rubati.webp',
      ),
      (25, 'habitat_sacro_falena_dei_ceri_eterni', 'falena-ceri-eterni.webp'),
      (25, 'habitat_sacro_segugio_delle_reliquie', 'segugio-reliquie-ink.webp'),
      (
        25,
        'habitat_sacro_scarabeo_dell_altare_solare',
        'scarabeo-altare-solare-ink.webp',
      ),
      (
        26,
        'habitat_sacro_aberrazione_del_coro_diviso',
        'aberrazione-coro-diviso-ink.webp',
      ),
      (
        26,
        'habitat_sacro_serpente_del_sigillo_santo',
        'serpente-sigillo-santo-ink.webp',
      ),
      (
        28,
        'habitat_shadow_hell_segugio_dal_riflesso_obliterato',
        'segugio-riflesso-obliterato.webp',
      ),
      (
        28,
        'habitat_shadow_hell_falena_dell_aureola_infetta',
        'falena-aureola-infetta-ink.webp',
      ),
      (
        29,
        'habitat_shadow_hell_ragno_dei_sigilli_corrotti',
        'ragno-sigilli-corrotti-ink.webp',
      ),
      (
        29,
        'habitat_shadow_hell_serpente_dell_ombra_diabolica',
        'serpente-ombra-diabolica-ink.webp',
      ),
      (
        31,
        'habitat_vero_inferno_falena_dell_ultimo_giudizio',
        'falena-ultimo-giudizio.webp',
      ),
    ]) {
      final (run, enemy) = _foreseen(depth, species);
      run.position = enemy.position + const Point(2.1, 0);
      final widget = find.byType(OculumLiteArena);
      final asset = AssetImage('assets/oculum/lite/secret/$file');
      Future<void> mount() =>
          tester.pumpWidget(MaterialApp(home: OculumLiteArena(run: run)));
      await mount();
      final expected = await tester.runAsync(() async {
        final stream = asset.resolve(
          createLocalImageConfiguration(tester.element(widget)),
        );
        final delivered = Completer<ImageInfo>();
        final listener = ImageStreamListener(
          (frame, _) => delivered.complete(frame),
        );
        stream.addListener(listener);
        final frame = await delivered.future;
        stream.removeListener(listener);
        return frame;
      });
      expect(expected, isNotNull);
      await tester.pumpAndSettle();
      List<Rect> cells() {
        final painter = tester
            .widget<CustomPaint>(
              find.descendant(of: widget, matching: find.byType(CustomPaint)),
            )
            .painter!;
        final canvas = _RosterRecordingCanvas();
        painter.paint(canvas, const Size(800, 600));
        return [
          for (final call in canvas.invocations)
            if (call.invocation.memberName == #drawImageRect)
              if ((call.invocation.positionalArguments.first as ui.Image)
                  .isCloneOf(expected!.image))
                call.invocation.positionalArguments[1] as Rect,
        ];
      }

      expect(
        cells(),
        contains(const Rect.fromLTWH(0, 0, 256, 256)),
        reason: '$species idle',
      );
      _arm(run, enemy, 0, run.position);
      await mount();
      await tester.pumpAndSettle();
      expect(
        cells(),
        contains(const Rect.fromLTWH(256, 256, 256, 256)),
        reason: '$species preparation',
      );
      expected!.dispose();
    }
    await tester.pumpWidget(const SizedBox());
  });

  test(
    'Mantide locks its ray and pounces with its close hunting technique',
    () {
      var (run, enemy) = _foreseen(1, _mantis);
      final aim = _arm(run, enemy, 0, const Point(68, 27));
      expect(aim.id, 'aureola-raggio');
      expect(aim.shape, 'line');
      run = LiteRun.fromJson(run.toJson(includeEffects: true));
      enemy = run.enemies.single;
      expect(run.secretRosterCue(enemy)?.target, aim.target);
      final hp = run.hp;
      run.position = const Point(68, 28.7);
      _release(run, enemy);
      expect(run.hp, hp);
      final pounce = _arm(run, enemy, 1, const Point(67, 27));
      expect(pounce.id, 'aureola-caccia');
      expect(pounce.shape, 'cone');
      final before = enemy.position;
      _release(run, enemy);
      expect(run.hp, lessThan(hp));
      expect(enemy.position.x, greaterThan(before.x));
    },
  );

  test('Rospo releases one spike and jumps into its marked capture', () {
    final (run, enemy) = _foreseen(4, _toad);
    expect(_arm(run, enemy, 0, const Point(68, 27)).id, 'ferro-spina');
    _release(run, enemy);
    final spike = run.projectiles.singleWhere(
      (projectile) => projectile.fromEnemy,
    );
    expect(spike.remaining, lessThanOrEqualTo(7));
    run.projectiles.clear();
    final cue = _arm(run, enemy, 1, const Point(67, 27));
    expect(cue.id, 'ferro-presa');
    expect(cue.shape, 'circle');
    final before = enemy.position;
    final hp = run.hp;
    _release(run, enemy);
    expect(run.hp, lessThan(hp));
    expect(enemy.position.x, greaterThan(before.x + 1.7));
  });

  test('Malleysaw gains initiative with a harmless Concha Slide', () {
    final (run, enemy) = _foreseen(7, _malleysaw);
    final before = enemy.position;
    final hp = run.hp;
    final slide = _arm(run, enemy, 1, const Point(67, 27));
    expect(slide.id, 'concha-slide');
    expect(slide.target.x, before.x);
    _release(run, enemy);
    expect(enemy.position.distanceTo(before), greaterThan(2));
    const originalRecovery = .27;
    final recoveryScale = .90 - .14 * (run.secretDepth - 1) / 32;
    expect(enemy.cooldown, closeTo(originalRecovery * recoveryScale, .015));
    expect(run.hp, hp);
    final spray = _arm(run, enemy, 0, enemy.position + const Point(3, 0));
    expect(spray.id, 'malleus-wash');
    expect(spray.shape, 'cone');
    _release(run, enemy);
    expect(run.hp, lessThan(hp));
  });

  test('Razza sends a ranged cloud spike and pulls only exposed fighters', () {
    final (run, enemy) = _foreseen(10, _ray);
    expect(_arm(run, enemy, 0, const Point(69, 27)).id, 'cielo-spina');
    _release(run, enemy);
    final spike = run.projectiles.singleWhere((shot) => shot.fromEnemy);
    expect(spike.kind, LiteProjectileKind.pulse);
    expect(spike.speed, 15);
    run.projectiles.clear();
    final cue = _arm(run, enemy, 1, const Point(66, 27));
    expect(cue.id, 'cielo-presa');
    expect(cue.shape, 'cone');
    final before = run.position;
    _release(run, enemy);
    expect(run.position.x, lessThan(before.x));
    expect(enemy.position, cue.origin);
  });

  test('Tempesta uses its normal gust and pushes after damage', () {
    final (run, enemy) = _foreseen(11, _storm);
    final centre = const Point<double>(67, 27);
    final gust = _arm(run, enemy, 1, centre);
    expect(gust.id, 'tempesta-soffio');
    final life = run.hp;
    _release(run, enemy);
    expect(run.hp, lessThan(life));
    expect(run.position.x, greaterThan(centre.x + 1.4));
  });

  test(
    'the piston attack advances before impact and its plates cap the ward',
    () {
      final (run, enemy) = _foreseen(13, _piston);
      final start = enemy.position;
      expect(_arm(run, enemy, 0, const Point(67, 27)).id, 'pistoni-urto');
      _release(run, enemy);
      expect(enemy.position.x, greaterThan(start.x + 1.5));
      expect(
        _arm(run, enemy, 1, enemy.position + const Point(3, 0)).id,
        'pistoni-piastre',
      );
      _release(run, enemy);
      expect(enemy.erratoWard, closeTo(enemy.maxHp * .18, 1e-8));
      final follow = _arm(run, enemy, 1, enemy.position + const Point(3, 0));
      expect(follow.id, 'pistoni-urto');
    },
  );

  test('Tessitrice sidesteps and guards before its ice sweep', () {
    final (run, enemy) = _foreseen(17, _aurora);
    final initial = enemy.position;
    expect(_arm(run, enemy, 1, const Point(67, 27)).id, 'aurore-scarto');
    _release(run, enemy);
    expect(enemy.position.distanceTo(initial), greaterThan(1.6));
    expect(enemy.erratoWard, closeTo(enemy.maxHp * .08, 1e-8));
    final sweep = _arm(run, enemy, 0, enemy.position + const Point(3, 0));
    expect(sweep.id, 'aurore-falciata');
    expect(sweep.shape, 'cone');
  });

  test('a woven cover is breakable, persists, and does not grant a turn', () {
    var (run, enemy) = _foreseen(20, _ferryman);
    expect(_arm(run, enemy, 0, const Point(67, 27)).id, 'traghetto-raggio');
    final cast = _arm(run, enemy, 1, const Point(67, 27));
    expect(cast.id, 'traghetto-riparo');
    _release(run, enemy);
    final cover = run.obstacles.single;
    expect(cover.center.distanceTo(cast.target), lessThan(1e-8));
    expect(cover.breakable, isTrue);
    expect(cover.hp, greaterThan(0));
    expect(run.enemies, hasLength(1));
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    enemy = run.enemies.single;
    expect(run.obstacles.single.secretRosterCoverOwner, enemy.id);
    expect(run.obstacles.single.hp, cover.hp);
    expect(run.enemies, hasLength(1));
  });

  test('Serpente locks Linfa to one living ally across a checkpoint', () {
    var (run, enemy) = _foreseen(23, _namesSnake);
    final patient =
        LiteEnemy(19001, LiteEnemyKind.gablyn, const Point(65, 27), 100)
          ..hp = 65
          ..cooldown = 500;
    final other =
        LiteEnemy(19002, LiteEnemyKind.gablyn, const Point(64, 28), 100)
          ..hp = 90
          ..cooldown = 500;
    run.enemies.addAll([patient, other]);
    expect(_arm(run, enemy, 1, const Point(67, 27)).id, 'nomi-linfa');
    run = LiteRun.fromJson(run.toJson(includeEffects: true));
    enemy = run.enemies.first;
    final healed = run.enemies.singleWhere((ally) => ally.id == patient.id);
    healed.position = const Point(66, 27);
    expect(run.secretRosterCue(enemy)?.target, healed.position);
    _release(run, enemy);
    expect(healed.hp, closeTo(82, .01));
    expect(run.enemies.singleWhere((ally) => ally.id == other.id).hp, 90);
  });

  test('Falena dei ceri heals a selected ally up to maximum', () {
    final (run, enemy) = _foreseen(25, _candleMoth);
    final patient =
        LiteEnemy(19011, LiteEnemyKind.gablyn, const Point(65.7, 27), 100)
          ..hp = 96
          ..cooldown = 500;
    run.enemies.add(patient);
    final cue = _arm(run, enemy, 1, const Point(67, 27));
    expect(cue.id, 'ceri-linfa');
    _release(run, enemy);
    expect(patient.hp, 100);
    expect(_arm(run, enemy, 1, const Point(68, 27)).id, 'ceri-raggio');
  });

  test('the hound gathers and launches its single close hunt', () {
    final (run, enemy) = _foreseen(28, _reflectionHound);
    final mark = const Point<double>(67, 27);
    final cue = _arm(run, enemy, 1, mark);
    expect(cue.id, 'riflesso-caccia');
    expect(cue.shape, 'cone');
    _release(run, enemy);
    expect(enemy.position.x, closeTo(mark.x - .88, .30));
  });

  test(
    'Falena del giudizio gives priority to its lateral guard and lava sweep',
    () {
      final (run, enemy) = _foreseen(31, _judgmentMoth);
      final before = enemy.position;
      final cue = _arm(run, enemy, 1, const Point(68, 27));
      expect(cue.id, 'giudizio-passo');
      _release(run, enemy);
      expect(enemy.position.distanceTo(before), greaterThan(2));
      expect(enemy.erratoWard, closeTo(enemy.maxHp * .10, .01));
      expect(
        _arm(run, enemy, 0, enemy.position + const Point(3, 0)).id,
        'giudizio-falciata',
      );
    },
  );
}
