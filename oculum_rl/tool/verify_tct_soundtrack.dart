import '../lib/game/oculum_lite_run.dart';
import '../lib/game/oculum_lite_soundtrack.dart';
import '../lib/game/oculum_lite_tct_match.dart';

void check(bool value, String message) {
  if (!value) throw StateError(message);
}

void main() {
  final animator = LiteAdaptiveSoundtrack();
  var now = DateTime.utc(2026, 12, 1, 7);
  final match = LiteTctMatch.start(
    id: 'mixer-duel',
    hostSlot: 'host',
    mode: LiteTctMode.local,
    admitted: [LiteTctAdmission('host', {}), LiteTctAdmission('guest', {})],
    now: now,
  );
  const hero = (
    name: 'Evasore',
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
  );
  final scene = LiteTctCombat.open(match, {
    'host': hero,
    'guest': hero,
  }, seed: 33);
  check(
    animator.cue(scene).track == 'scontro-dungeon',
    'PvP starts combat music',
  );
  check(animator.phase == LiteMusicPhase.arena, 'The fight has an arena cue');
  for (var fight = 1; fight <= 3; fight++) {
    final guest = scene.coopFighter('guest')!;
    guest.hp = 0;
    scene.advanceTct(now, seconds: 1 / 60);
    check(
      animator.cue(scene).track == 'quiete-dungeon',
      'Combat score ends with a result',
    );
    check(
      animator.phase ==
          (fight == 3 ? LiteMusicPhase.conclusione : LiteMusicPhase.bottega),
      'The market uses the calm cue',
    );
    if (fight == 3) break;
    now = now.add(match.shoppingRemaining!);
    scene.advanceTct(now, seconds: 1 / 60);
    check(
      animator.cue(scene).track == 'scontro-dungeon',
      'Combat music returns after shopping',
    );
  }
  check(match.phase == LiteTctPhase.completed, 'No third shopping timer');
  print('Three combat cues, two calm intermissions and a calm final screen.');
}
