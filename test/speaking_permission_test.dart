import 'package:flutter_test/flutter_test.dart';
import 'package:qall/core/traq_api.dart';

void main() {
  test('reads failures from the response of newer traQ servers', () {
    expect(
      speakingPermissionErrors({
        'results': [
          {'participantId': 'a', 'status': 'success'},
          {'participantId': 'b', 'status': 'error', 'errorMessage': 'boom'},
        ],
      }),
      ['boom'],
    );
  });

  test('reads failures from the response of older traQ servers', () {
    expect(
      speakingPermissionErrors([
        {'participantId': 'a', 'status': 'success'},
        {'participantId': 'b', 'status': 'failed', 'error': 'boom'},
      ]),
      ['boom'],
    );
  });

  test('treats an empty or unknown response as success', () {
    expect(speakingPermissionErrors(null), isEmpty);
    expect(speakingPermissionErrors({'results': []}), isEmpty);
  });
}
