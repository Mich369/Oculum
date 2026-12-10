import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _guest = 'ospite';
const _body = 18001;
const _idle = Point<double>(0, 0);

LiteRun _setup() =>
    Iterable<int>.generate(192, (index) => index + 1)
        .map(
          (seed) => LiteRun(
            seed: seed,
            hero: LiteHero.duplicatore,
            weapon: LiteWeapon.spadaScudo,
            explorationRoutes: true,
            suspendedRoutes: true,
            playerCount: 2,
          ),
        )
        .firstWhere(
          (run) => run.fieldEvent?.kind == LiteFieldEventKind.runawayEcho,
        )
      ..enemies.clear()
      ..fauna.clear()
      ..stageClear = true;

void main() {
  for (final guestPossesses in [false, true]) {
    test(
      'possessed body can finish a field chase (guest: $guestPossesses)',
      () {
        final fresh = _setup();
        expect(
          fresh.addCoopFighter(
            _guest,
            'Ospite',
            LiteHero.evasore,
            LiteWeapon.arco,
          ),
          isTrue,
        );
        final event = fresh.fieldEvent!;
        final actor = fresh.coopFighter(_guest)!;
        final id = guestPossesses ? actor.id : 0;
        if (guestPossesses) {
          actor
            ..position = event.position
            ..hp = 0;
        } else {
          fresh
            ..position = event.position
            ..hp = 0;
        }

        var run = LiteRun.fromJson(
          fresh.toJson(includeEffects: true)
            ..['ghostVictories'] = <String>['slime:normal']
            ..['ghosts'] = [
              [id, 12, 0, 0, 0, 0, 0, false, 9],
            ],
        );
        LiteCoopFighter? controller() =>
            guestPossesses ? run.coopFighter(_guest)! : null;
        if (guestPossesses) {
          run.setCoopControls(_guest, _idle, event.position, attack: false);
        }
        expect(run.canUseFieldEvent(controller()), isFalse);
        run.enemies.add(
          LiteEnemy(_body, LiteEnemyKind.slime, event.position, 85),
        );
        for (var tap = 0; tap < 6; tap++) {
          expect(run.tapGhostPossession(controller()), isTrue);
        }
        expect(run.hasControlledGhostBody(controller()), isTrue);

        void interact(Point<double> target) {
          if (guestPossesses) {
            expect(
              run.setCoopControls(
                _guest,
                _idle,
                target,
                attack: false,
                rest: true,
              ),
              isTrue,
            );
          } else {
            final session = OculumLiteCoop(
              authority: run,
              runId: 'field-possession',
              localAccount: 'host',
              send: (_) async => true,
            );
            try {
              session.rest();
            } finally {
              session.dispose();
            }
          }
        }

        expect(run.canUseFieldEvent(controller()), isTrue);
        interact(event.position);
        expect(run.fieldEvent!.phase, LiteFieldEventPhase.active);
        for (var frame = 0; frame < 60; frame++) {
          run.setCoopControls(_guest, _idle, event.position, attack: false);
          run.step(1 / 60);
        }
        run = LiteRun.fromJson(run.toJson(includeEffects: true));
        expect(run.hasControlledGhostBody(controller()), isTrue);
        expect(run.fieldEvent!.phase, LiteFieldEventPhase.active);
        final echo = run.fieldEvent!.echoes.singleWhere((echo) => echo.real);
        run.visibleFightBodies
                .singleWhere((body) => body.id == _body)
                .position =
            echo.position;
        if (controller() case final guest?) {
          guest.position = echo.position;
          run.setCoopControls(_guest, _idle, echo.position, attack: false);
        } else {
          run.position = echo.position;
        }
        final money = controller()?.obser ?? run.obser;
        final other = guestPossesses
            ? run.obser
            : run.coopFighter(_guest)!.obser;
        interact(echo.position);
        expect(run.fieldEvent!.phase, LiteFieldEventPhase.won);
        expect((controller()?.obser ?? run.obser) - money, 45);
        expect(
          (controller()?.supply ?? run.supply).scrolls[LiteScroll.velo],
          1,
        );
        expect(
          guestPossesses ? run.obser : run.coopFighter(_guest)!.obser,
          other,
        );

        run = LiteRun.fromJson(run.toJson());
        expect(run.useFieldEvent(controller()), isFalse);
        expect((controller()?.obser ?? run.obser) - money, 45);
      },
    );
  }
}
