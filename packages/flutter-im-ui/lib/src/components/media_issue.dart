import 'package:flutter/material.dart';

import '../models/image_gallery.dart' show flareAlbumPictureKey;
import '../models/message_content.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_hit_slop.dart';
import 'flare_media_controller.dart' show FlareMediaScope;

/// What a media item whose save went wrong says where it is drawn: moved since
/// it was saved (`mediaFileMoved`, then `mediaResave`) or the download failed
/// (`mediaDownloadFailed`, then `retry`); null for every other state.
///
/// Internal: not exported from the package.
({String problem, String action})? flareMediaIssue(
  FlareMediaDownloadState? state,
  FlareStrings strings,
) => switch (state?.status) {
  FlareMediaDownloadStatus.moved => (
    problem: strings.mediaFileMoved,
    action: strings.mediaResave,
  ),
  FlareMediaDownloadStatus.failed => (
    problem: strings.mediaDownloadFailed,
    action: strings.retry,
  ),
  _ => null,
};

/// What a viewer's download key is named while [state] says the last save
/// went wrong — the problem, then the action; null for every other state.
///
/// Internal: not exported from the package.
String? flareMediaIssueLabel(
  FlareMediaDownloadState? state,
  FlareStrings strings,
) => switch (flareMediaIssue(state, strings)) {
  (:final problem, :final action) => '$problem · $action',
  null => null,
};

/// The line under a picture, a video or an album whose save went wrong — the
/// problem in the error colour, then the action, which saves it again
/// ([onRetry]); an album's line starts with the picture's [position]. Nothing
/// for any other state.
///
/// Internal: not exported from the package.
class FlareMediaIssueLine extends StatelessWidget {
  const FlareMediaIssueLine({
    super.key,
    required this.state,
    this.onRetry,
    this.position,
  });

  final FlareMediaDownloadState? state;
  final VoidCallback? onRetry;
  final String? position;

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final issue = flareMediaIssue(state, strings);
    if (issue == null) return const SizedBox.shrink();
    final colors = FlareColors.of(context);
    final style = TextStyle(
      fontSize: FlareSizes.fontSizeXs,
      color: colors.errorText,
    );
    return Semantics(
      container: true,
      button: onRetry != null,
      label: [?position, issue.problem].join(' '),
      hint: onRetry == null ? null : issue.action,
      onTap: onRetry,
      excludeSemantics: true,
      child: FlareHitSlop(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onRetry,
          child: Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${[?position, issue.problem].join(' · ')} · ',
                  ),
                  TextSpan(
                    text: issue.action,
                    style: TextStyle(color: colors.primaryText),
                  ),
                ],
              ),
              style: style,
            ),
          ),
        ),
      ),
    );
  }
}

/// The lines under album [messageId] of [count] pictures, one for each picture
/// whose save went wrong, from the timeline's download states
/// ([FlareMediaScope.downloadStates]); [onRetry] saves that picture again.
///
/// Internal: not exported from the package.
class FlareAlbumIssueLines extends StatelessWidget {
  const FlareAlbumIssueLines({
    super.key,
    required this.messageId,
    required this.count,
    this.onRetry,
  });

  final String messageId;
  final int count;
  final ValueChanged<int>? onRetry;

  @override
  Widget build(BuildContext context) {
    final states = context
        .getInheritedWidgetOfExactType<FlareMediaScope>()
        ?.downloadStates;
    if (states == null) return const SizedBox.shrink();
    final strings = FlareStrings.of(context);
    return ValueListenableBuilder(
      valueListenable: states,
      builder: (context, map, _) {
        final lines = [
          for (var i = 0; i < count; i++)
            if (flareMediaIssue(
                  map[flareAlbumPictureKey(messageId, i)],
                  strings,
                )
                case _?)
              FlareMediaIssueLine(
                state: map[flareAlbumPictureKey(messageId, i)],
                position: strings.imagePreviewPosition(i + 1, count),
                onRetry: onRetry == null ? null : () => onRetry!(i),
              ),
        ];
        if (lines.isEmpty) return const SizedBox.shrink();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: lines,
        );
      },
    );
  }
}
