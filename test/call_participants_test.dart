import 'package:flutter_test/flutter_test.dart';
import 'package:qall/features/qall/call_controller.dart';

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
}
