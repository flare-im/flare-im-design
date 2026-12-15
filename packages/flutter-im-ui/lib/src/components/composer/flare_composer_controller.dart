part of '../flare_composer.dart';

/// Tracks explicit Everyone picks separately from typed text and same-name
/// members. The host must still check the current permissions at send time.
class FlareComposerController extends TextEditingController {
  FlareComposerController([TextEditingValue? value]) : super.fromValue(value);

  final _picks = <TextRange>[];

  bool get mentionsEveryone => _picks.isNotEmpty;

  void _pickedEveryone(String mention) {
    final end = selection.extentOffset;
    if (end < mention.length ||
        !text.startsWith(mention, end - mention.length)) {
      return;
    }
    // The picker inserts a trailing space. Deleting that space alone is fine.
    _picks.add(TextRange(start: end - mention.length, end: end - 1));
  }

  @override
  set value(TextEditingValue next) {
    if (_picks.isNotEmpty && text != next.text) {
      // Preserve only picks wholly outside the changed interval.
      final old = text, after = next.text;
      var left = 0;
      while (left < old.length &&
          left < after.length &&
          old[left] == after[left]) {
        left++;
      }
      var right = old.length;
      final shift = after.length - old.length;
      while (right > left &&
          right + shift > left &&
          old[right - 1] == after[right + shift - 1]) {
        right--;
      }
      for (var i = _picks.length - 1; i >= 0; i--) {
        final pick = _picks[i];
        if (pick.start >= right) {
          _picks[i] = TextRange(
            start: pick.start + shift,
            end: pick.end + shift,
          );
        } else if (pick.end > left) {
          _picks.removeAt(i);
          continue;
        }
        final end = _picks[i].end;
        if (end < after.length && after[end].trim().isNotEmpty)
          _picks.removeAt(i);
      }
    }
    super.value = next;
  }
}
