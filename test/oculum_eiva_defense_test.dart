import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/resolution.dart';

void main() {
  const request = <String, dynamic>{
    'id': 'first',
    'scope': 'demo',
    'encounterId': 'arena',
    'sourceTag': 'a',
    'targetTag': 'b',
    'attack': 18,
    'status': 'resolved',
  };
  const avoided = {
    ...request,
    'outcome': 'avoided',
    'defense': 21,
    'defenseNatural': 15,
    'defenseChoice': 'riflessi',
  };

  test('Planner metadata wins over the equipped firearm and aiming stat', () {
    Strike kind(Map<String, Object> metadata) =>
        FightBeat.read({...avoided, 'choice': 'vc', ...metadata})!.kind;
    expect(kind({'scostuPunch': true, 'sourceFirearm': true}), Strike.force);
    expect(kind({'stat20WillSlam': true}), Strike.force);
    expect(kind({'senkaMoonCut': true, 'choice': 'precisione'}), Strike.blade);
    expect(kind({'referenceMadnessWave': true}), Strike.area);
    expect(kind({'lunarGuardianStone': true}), Strike.bolt);
    expect(kind({'aculotideSpine': true, 'ranged': true}), Strike.bolt);
    expect(kind({'frutibushLeaf': true, 'ranged': true}), Strike.bolt);
    expect(kind({'areaRadius': 0, 'damageTargetCount': 3}), Strike.blade);
    expect(kind({'areaRadius': 5, 'areaAttack': false}), Strike.blade);
    expect(kind({'statOpenGroupHits': 0}), Strike.blade);
    expect(kind({'statOpenGroupHits': 3, 'isOpen': false}), Strike.blade);
    expect(kind({'statOpenGroupHits': 3}), Strike.open);
    for (final (mode, strike) in [
      ('rays', Strike.beam),
      ('claw', Strike.blade),
      ('missile', Strike.open),
      ('automatic', Strike.open),
      ('sphere', Strike.magic),
      ('lightning', Strike.magic),
    ]) {
      expect(
        kind({
          'meccanioAttack': {'kind': mode},
          'choice': 'precisione',
        }),
        strike,
      );
    }
    final gun = FightBeat.read({
      ...avoided,
      'choice': 'fauna_burst',
      'gunFollowup': true,
      'gunFollowupKind': 'gunblade',
      'gunFollowupOrigin': 'previous',
      'attack': 1,
      'natural': 10,
    })!;
    expect(gun.kind, Strike.bolt);
    expect(gun.natural, isNull);
  });

  test('Intangibility and invalid targets do not award a rolled defense', () {
    for (final choice in ['riflessi', 'cm']) {
      for (final cause in [
        'senkaShadowAvoided',
        'maskedShadowAvoided',
        'referenceAnatomicalTargetUnavailable',
        'lunarGuardianCoreUnavailable',
        'senkaImpaleUnavailable',
        'cynervailBodyPhased',
      ]) {
        final beat = FightBeat.read({
          ...avoided,
          'defenseChoice': choice,
          cause: true,
        });
        expect(beat!.contact, Contact.miss, reason: '$choice / $cause');
      }
    }
    expect(
      FightBeat.read({
        ...avoided,
        'opposedRollDefenseReply': {'comparison': 'avoid'},
      })!.contact,
      Contact.miss,
    );
    expect(
      FightBeat.read({...avoided, 'defenseNatural': 15.7})!.contact,
      Contact.miss,
    );
    expect(FightBeat.read(avoided)!.contact, Contact.dodge);
  });

  const counter = {
    'id': 'counter:first',
    'sourceTag': 'b',
    'targetTag': 'a',
    'scope': 'demo',
    'encounterId': 'arena',
    'attack': 21,
    'damage': 10,
  };

  test('Only a confirmed opposing response cancels a blow by countering', () {
    final packet = {
      ...avoided,
      'defenseChoice': 'controattacco',
      'counterAttackResponse': counter,
    };
    expect(FightBeat.read(packet)!.contact, Contact.counter);
    expect(FightBeat.read(packet)!.kind, Strike.blade);
    // The engine also records a skipped optional reflection on the
    // original request. That cannot undo the initial counter.
    expect(
      FightBeat.read({
        ...packet,
        'counterReflectionSkipped': 'already_downed',
      })!.contact,
      Contact.counter,
    );
    for (final reply in [
      null,
      {...counter, 'sourceTag': 'unrelated'},
      {...counter, 'encounterId': 'other'},
      {...counter, 'id': 'counter:other'},
      {...counter, 'attack': 14},
    ]) {
      expect(
        FightBeat.read({...packet, 'counterAttackResponse': reply})!.contact,
        Contact.miss,
      );
    }
    expect(
      FightBeat.read({...packet, 'status': 'pending'})!.contact,
      Contact.pending,
    );
    expect(
      FightBeat.read({
        ...packet,
        'damageReceipt': {'shieldLost': 5},
      })!.contact,
      Contact.absorbed,
    );
  });

  test('Return strike and reflection retain their own confirmed damage', () {
    const returned = {
      ...counter,
      'counterAttackDamageOf': 'first',
      'defenseChoice': 'controattacco_ricevuto',
      'status': 'resolved',
      'outcome': 'full',
      'damageReceipt': {'hpLost': 7},
    };
    final beat = FightBeat.read(returned)!;
    expect(beat.kind, Strike.counter);
    expect(beat.contact, Contact.hit);
    expect(beat.hp, 7);
    expect(
      FightBeat.read({...returned, 'counterAttackDamageOf': 'other'})!.kind,
      isNot(Strike.counter),
    );
    final reflection = {
      ...returned,
      'id': 'counter-reflect:first',
      'counterReflectionOf': 'first',
      'choice': 'counter_reflection',
      'defenseChoice': 'rimando_controattacco',
    };
    expect(FightBeat.read(reflection)!.kind, Strike.counter);
    expect(
      FightBeat.read({
        ...reflection,
        'counterReflectionSkipped': 'already_downed',
        'damageReceipt': {'hpLost': 0},
      }),
      isNull,
    );
  });

  const secondary = {
    ...request,
    'kind': 'guardian_secondary',
    'guardianSecondaryReceipt': {'avoided': true, 'hpLost': 0},
  };
  test('Secondary guardian Reflexes use their recorded total and natural', () {
    const success = {
      ...secondary,
      'secondaryDefenseTotal': 18,
      'secondaryDefenseNatural': 13,
      'outcome': 'avoided',
      'natural': 10,
    };
    final beat = FightBeat.read(success)!;
    expect(beat.contact, Contact.dodge);
    expect(beat.defense, 18);
    expect(beat.defenseRoll, 13);
    expect(beat.natural, isNull);
    expect(
      FightBeat.read({...success, 'secondaryDefenseTotal': 17})!.contact,
      isNot(Contact.dodge),
    );
    expect(
      FightBeat.read({...success, 'secondaryDefenseNatural': 21})!.contact,
      isNot(Contact.dodge),
    );
    expect(
      FightBeat.read({
        ...success,
        'guardianSecondaryReceipt': {'hpLost': 1},
      })!.contact,
      Contact.hit,
    );
    expect(
      FightBeat.read({...success, 'guardianSecondaryReceipt': null}),
      isNull,
    );
  });

  test(
    'Guardian receipt without roll cannot fabricate a roll or animation',
    () {
      final remote = FightBeat.read(secondary)!;
      expect(remote.contact, Contact.miss);
      expect(remote.defense, isNull);
      expect(remote.defenseRoll, isNull);
      final accepted = FightBeat.read({
        ...secondary,
        'defense': -1000000,
        'defenseChoice': 'guardian_secondary',
        'guardianSecondaryReceipt': {'hpLost': 8},
      })!;
      expect(accepted.contact, Contact.hit);
      expect(accepted.defense, isNull);
      expect(accepted.defenseRoll, isNull);
      final pending = FightBeat.read({...secondary, 'status': 'pending'})!;
      expect(pending.contact, Contact.pending);
    },
  );
}
