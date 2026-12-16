import 'package:flutter/widgets.dart';

import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_strings_english.dart';

/// The copy for a send that cannot wait for the network follows the app language, including when a resource overlay
/// replaces the kit preset. Standalone composers can use the kit preset alone.
class FlareComposerStrings {
  const FlareComposerStrings._(
    this.offline,
    this.voiceOffline, {
    required this.touchTip,
    required this.mouseTip,
    required this.releaseSend,
    required this.releaseKeep,
    required this.releaseCancel,
    required this.slideCancel,
    required this.moveCancel,
    required this.slideBack,
    required this.moveBack,
    required this.finishEdit,
    required this.tooShort,
    required this.cancelled,
    required this.paused,
    required this.pausedShort,
    required this.countdown,
  });

  final String offline;
  final String voiceOffline;
  final String touchTip, mouseTip;
  final String releaseSend, releaseKeep, releaseCancel;
  final String slideCancel, moveCancel, slideBack, moveBack;
  final String finishEdit, tooShort, cancelled, paused, pausedShort, countdown;

  String tip(bool mouse) => mouse ? mouseTip : touchTip;
  String remaining(int seconds) =>
      countdown.replaceAll('{seconds}', '$seconds');

  static const _zh = FlareComposerStrings._(
    '联网后可用',
    '录音已保留，联网后可用',
    touchTip: '按住说话，松开发送',
    mouseTip: '按住鼠标左键说话',
    releaseSend: '松开发送',
    releaseKeep: '松开保留',
    releaseCancel: '松开取消',
    slideCancel: '上滑取消',
    moveCancel: '上移取消',
    slideBack: '滑回继续录音',
    moveBack: '移回继续录音',
    finishEdit: '请先完成当前编辑或回复',
    tooShort: '说话时间太短，未发送',
    cancelled: '已取消录音',
    paused: '录音已暂停',
    pausedShort: '录音太短，请继续',
    countdown: '{seconds} 秒后自动发送',
  );
  static const _en = FlareComposerStrings._(
    'Available once you\'re online.',
    'Your recording stays here. Available once you\'re online.',
    touchTip: 'Hold to talk, release to send',
    mouseTip: 'Hold the left mouse button to talk',
    releaseSend: 'Release to send',
    releaseKeep: 'Release to keep',
    releaseCancel: 'Release to cancel',
    slideCancel: 'Slide up to cancel',
    moveCancel: 'Move up to cancel',
    slideBack: 'Slide back to keep recording',
    moveBack: 'Move back to keep recording',
    finishEdit: 'Finish your edit or reply first',
    tooShort: 'Recording too short. Nothing sent.',
    cancelled: 'Recording cancelled',
    paused: 'Recording paused',
    pausedShort: 'Keep recording to make this clip long enough',
    countdown: 'Sending in {seconds}s',
  );

  static FlareComposerStrings of(BuildContext context) {
    final language = FlareAppStrings.of(context).localeTag;
    return language == FlareAppStrings.enUS.localeTag ||
            FlareStrings.of(context) == flareStringsEnglish
        ? _en
        : _zh;
  }
}
