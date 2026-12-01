import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../widgets/user_avatar.dart';
import '../settings/call_settings.dart';
import 'call_controller.dart';

/// 参加者ごとの音量 (Web版の参加者一覧の音量スライダーに相当)。
Future<void> showParticipantVolume(
  BuildContext context,
  CallParticipant participant,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (_) => _ParticipantVolumeSheet(participant: participant),
);

bool canSpeak(
  WidgetRef ref,
  QallCallController call,
  CallParticipant participant,
) => canSpeakIn(
  call.channelId == null
      ? null
      : ref.watch(qallRoomsProvider).value?[call.channelId],
  participant,
);

bool canSpeakIn(QallRoom? room, CallParticipant participant) =>
    room?.participants
        .where((p) => p.identity == participant.identity)
        .firstOrNull
        ?.canPublish ??
    participant.canPublish;

class _SpeakingPermissionTile extends StatefulWidget {
  const _SpeakingPermissionTile({
    required this.call,
    required this.participant,
    required this.canPublish,
  });

  final QallCallController call;
  final CallParticipant participant;
  final bool canPublish;

  @override
  State<_SpeakingPermissionTile> createState() =>
      _SpeakingPermissionTileState();
}

class _SpeakingPermissionTileState extends State<_SpeakingPermissionTile> {
  bool _busy = false;

  Future<void> _change(bool canPublish) async {
    setState(() => _busy = true);
    try {
      await widget.call.setSpeakingPermission(
        widget.participant.userId,
        canPublish,
      );
    } on CallException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('発言権限'),
    subtitle: const Text('発言権限を持つ人は、ほかの人の発言権限も変更できます'),
    value: widget.canPublish,
    onChanged: _busy ? null : _change,
  );
}

class _ParticipantVolumeSheet extends ConsumerWidget {
  const _ParticipantVolumeSheet({required this.participant});

  final CallParticipant participant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.watch(qallCallProvider);
    final room = call.channelId == null
        ? null
        : ref.watch(qallRoomsProvider).value?[call.channelId];
    ref.watch(
      callSettingsProvider.select((s) => s.userVolume(participant.userId)),
    );
    final notifier = ref.read(callSettingsProvider.notifier);

    CallParticipant current() =>
        call.participants
            .where((p) => p.identity == participant.identity)
            .firstOrNull ??
        participant;

    void setVolume(double v) {
      if (current().deviceLabel != null) {
        call.setParticipantVolume(participant.identity, v);
      } else {
        call.clearParticipantVolume(participant.identity);
        notifier.setUserVolume(participant.userId, v);
      }
    }

    return ListenableBuilder(
      listenable: call,
      builder: (context, _) {
        final participant = current();
        final volume = call.participantVolume(participant);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    UserAvatar(userId: participant.userId, radius: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        [
                          userDisplayName(ref, participant.userId),
                          ?participant.deviceLabel,
                        ].join('  '),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      volume == 0 ? 'ミュート' : '${(volume * 100).round()}%',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                if (participant.deviceLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '複数の端末で参加しているため、この端末の音量を通話中だけ変更します',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      tooltip: volume == 0 ? 'ミュート解除' : 'この人をミュート',
                      icon: Icon(
                        volume == 0 ? Icons.volume_off : Icons.volume_up,
                      ),
                      onPressed: () => setVolume(volume == 0 ? 1 : 0),
                    ),
                    Expanded(
                      child: Slider(
                        value: volume.clamp(0, 2),
                        max: 2,
                        divisions: 40,
                        onChanged: setVolume,
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setVolume(1),
                    child: const Text('100% に戻す'),
                  ),
                ),
                if (call.isWebinar && call.canPublish)
                  _SpeakingPermissionTile(
                    call: call,
                    participant: participant,
                    canPublish: canSpeakIn(room, participant),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
