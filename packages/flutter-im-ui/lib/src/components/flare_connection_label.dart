import 'package:flutter/material.dart';

import '../models/connection_notice.dart';
import '../tokens/flare_strings.dart';
import 'connection_follower.dart';
import 'flare_screen_header.dart' show FlareSyncIndicator;

/// The connection label (L1) for a title slot: the conversation list header
/// beside its title ([FlareScreenHeader.connection]), the chat header in place
/// of its note ([FlareConversationHeader.connection]). Spec:
/// IM/ConnectionLabel (`FlareConnectionLabel`).
///
/// The host hands in the core SDK's connection status as it arrives; once an
/// outage or a catch-up has lasted two seconds it says 连接中… / 等待网络… /
/// 收取中… with the [FlareSyncIndicator] ring, and keeps it at least a second
/// ([FlareConnectionNoticeTracker], `spec/connection-notice-vectors.json`).
/// While quiet it draws [child], the slot's own content, so the swap never
/// changes the slot's height and never moves the page.
class FlareConnectionLabel extends StatefulWidget {
  const FlareConnectionLabel({super.key, required this.status, this.child});

  /// The latest `connection://status`; null before the SDK has reported one.
  final FlareConnectionStatus? status;

  /// What the slot shows while the connection is quiet (presence, typing, a
  /// member count); nothing when null.
  final Widget? child;

  @override
  State<FlareConnectionLabel> createState() => _FlareConnectionLabelState();
}

class _FlareConnectionLabelState extends State<FlareConnectionLabel>
    with FlareConnectionFollower<FlareConnectionLabel> {
  @override
  FlareConnectionStatus? get connectionStatus => widget.status;

  @override
  Widget build(BuildContext context) {
    final words = connectionModel.labelText(FlareStrings.of(context));
    if (words == null) return widget.child ?? const SizedBox.shrink();
    return FlareSyncIndicator(
      key: const ValueKey('flare-connection-label'),
      label: words,
    );
  }
}
