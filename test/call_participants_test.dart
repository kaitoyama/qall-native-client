import 'package:flutter_test/flutter_test.dart';
import 'package:qall/features/qall/call_controller.dart';
import 'package:qall/features/settings/call_settings.dart';

void main() {
  CallParticipant participant(String userId, String identity) =>
      CallParticipant(userId: userId, isLocal: false, identity: identity);

  test(
    'labelDevices numbers the devices of users who joined more than once',
    () {
      final labeled = labelDevices([
        participant('alice', 'alice_1'),
        participant('bob', 'bob_1'),
        participant('alice', 'alice_2'),
      ]);

      expect(labeled.map((p) => p.deviceLabel), ['端末1', null, '端末2']);
      expect(labeled.map((p) => p.identity), ['alice_1', 'bob_1', 'alice_2']);
    },
  );

  test('labelDevices leaves single-device users unlabeled', () {
    final labeled = labelDevices([
      participant('alice', 'alice_1'),
      participant('bob', 'bob_1'),
    ]);

    expect(labeled.every((p) => p.deviceLabel == null), isTrue);
  });

  group('participantVolumeOf', () {
    const settings = CallSettings(userVolumes: {'alice': 0.5});

    test('uses the device volume while the user has several devices', () {
      expect(
        participantVolumeOf(
          settings: settings,
          deviceVolumes: {'alice_2': 0},
          userId: 'alice',
          identity: 'alice_2',
          deviceCount: 2,
        ),
        0,
      );
    });

    test('falls back to the user volume once only one device is left', () {
      expect(
        participantVolumeOf(
          settings: settings,
          deviceVolumes: {'alice_2': 0},
          userId: 'alice',
          identity: 'alice_2',
          deviceCount: 1,
        ),
        0.5,
      );
    });
  });
}
