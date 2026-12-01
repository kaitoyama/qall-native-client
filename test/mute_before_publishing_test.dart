// ignore_for_file: invalid_use_of_internal_member
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart';
import 'package:qall/features/qall/call_controller.dart';

class _FakeMediaStreamTrack extends Fake implements rtc.MediaStreamTrack {
  @override
  bool enabled = true;

  @override
  String? get id => 'microphone';

  @override
  String? get kind => 'audio';

  @override
  Function()? onEnded;

  @override
  Function()? onMute;

  @override
  Function()? onUnMute;

  @override
  Future<void> stop() async {}
}

class _FakeMediaStream extends Fake implements rtc.MediaStream {
  @override
  String get id => 'stream';
}

void main() {
  test('muteBeforePublishing actually disables the microphone', () async {
    final mediaTrack = _FakeMediaStreamTrack();
    final track = LocalAudioTrack(
      TrackSource.microphone,
      _FakeMediaStream(),
      mediaTrack,
      const AudioCaptureOptions(),
    );

    await muteBeforePublishing(track);

    expect(track.muted, isTrue);
    expect(mediaTrack.enabled, isFalse);
    track.stopMonitor();
  });
}
