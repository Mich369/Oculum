import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_campaign_admission.dart';

void main() {
  test(
    'a previously Ready seat cannot launch the campaign without an ack',
    () async {
      final check = LiteCampaignReadyCheck(
        token: 'new-attempt',
        epoch: 7,
        sessions: {'guest': 'guest-session', 'stale': 'old-session'},
      );
      expect(
        check.acknowledge(
          account: 'guest',
          session: 'guest-session',
          role: 'player',
          token: 'new-attempt',
          epoch: 7,
        ),
        isTrue,
      );
      expect(await check.missingAfter(Duration.zero), {'stale'});
      expect(
        check.acknowledge(
          account: 'stale',
          session: 'old-session',
          role: 'player',
          token: 'new-attempt',
          epoch: 7,
        ),
        isFalse,
      );
    },
  );

  test(
    'checks epoch, attempt, authentic role and each Ready session',
    () async {
      final check = LiteCampaignReadyCheck(
        token: 'current',
        epoch: 7,
        sessions: {'guest': 'guest-session', 'archived': null},
      );

      bool ack({
        String account = 'guest',
        String session = 'guest-session',
        String role = 'player',
        Object? token = 'current',
        Object? epoch = 7,
      }) => check.acknowledge(
        account: account,
        session: session,
        role: role,
        token: token,
        epoch: epoch,
      );

      expect(ack(account: 'spectator'), isFalse);
      expect(ack(account: 'archived'), isFalse);
      expect(ack(role: 'master'), isFalse);
      expect(ack(session: 'reopened-window'), isFalse);
      expect(ack(token: 'previous'), isFalse);
      expect(ack(epoch: 6), isFalse);
      expect(ack(), isTrue);
      expect(ack(), isFalse);
      expect(await check.missingAfter(Duration.zero), {'archived'});
    },
  );

  test(
    'host and five responding guests can start without the timeout',
    () async {
      final seats = {
        for (var index = 1; index <= 5; index++) 'p$index': 's$index',
      };
      final check = LiteCampaignReadyCheck(
        token: 'current',
        epoch: 7,
        sessions: seats,
      );
      final admitted = check.missingAfter(const Duration(seconds: 10));
      for (final seat in seats.entries) {
        expect(
          check.acknowledge(
            account: seat.key,
            session: seat.value,
            role: 'player',
            token: 'current',
            epoch: 7,
          ),
          isTrue,
        );
      }
      expect(await admitted.timeout(const Duration(seconds: 1)), isEmpty);
    },
  );
}
