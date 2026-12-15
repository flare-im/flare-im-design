import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'IME replacement keeps the last local query and cancels remote search',
    () {
      final search = FlareSearchController()..text = '北京';
      addTearDown(search.dispose);
      search.value = const TextEditingValue(
        text: '北海',
        composing: TextRange(start: 1, end: 2),
      );
      expect(search.committedText, '北京');
      expect(search.remoteQuery, isEmpty);

      search.clearComposing();
      expect(search.committedText, '北海');
      expect(search.remoteQuery, '北海');
      search.clear();
      expect(search.committedText, isEmpty);
      expect(search.remoteQuery, isEmpty);
    },
  );
}
