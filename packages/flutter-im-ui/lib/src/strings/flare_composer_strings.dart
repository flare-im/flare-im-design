import 'package:flutter/widgets.dart';

import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_strings_english.dart';

/// Offline copy follows the app language, including when a resource overlay
/// replaces the kit preset. Standalone composers can use the kit preset alone.
class FlareComposerStrings {
  const FlareComposerStrings._(this.offline, this.voiceOffline);

  final String offline;
  final String voiceOffline;

  static const _zh = FlareComposerStrings._(
    '网络已断开，恢复连接后可发送',
    '离线时录音会保留，恢复连接后可发送',
  );
  static const _en = FlareComposerStrings._(
    'Offline. Reconnect to send.',
    'Your recording stays here. Reconnect to send.',
  );

  static FlareComposerStrings of(BuildContext context) {
    final language = FlareAppStrings.of(context).localeTag;
    return language == FlareAppStrings.enUS.localeTag ||
            FlareStrings.of(context) == flareStringsEnglish
        ? _en
        : _zh;
  }
}
