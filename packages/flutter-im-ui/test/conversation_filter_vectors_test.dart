import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the conversation filter follows the shared vectors', () {
    final fixture =
        jsonDecode(
              File(
                '../../spec/conversation-filter-vectors.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final rows = [
      for (final row in (fixture['rows'] as List).cast<Map<String, dynamic>>())
        ConversationRowData(
          id: row['id'] as String,
          title: row['id'] as String,
          unreadCount: row['unreadCount'] as int,
          mentioned: row['mentioned'] as bool,
          muted: row['muted'] as bool,
        ),
    ];
    final cases = fixture['cases'] as List;
    expect(cases, isNotEmpty);
    for (final v in cases.cast<Map<String, dynamic>>()) {
      final shown = filterConversations(
        rows,
        FlareConversationFilter.values.byName(v['filter'] as String),
        v['retainedId'] as String?,
      );
      expect(
        [for (final row in shown) row.id],
        (v['expected'] as List).cast<String>(),
        reason: v['id'] as String,
      );
    }
  });

  test('the scope keeps direct chats, groups or muted ones', () {
    const direct = ConversationRowData(id: 'd', title: 'd');
    const single = ConversationRowData(
      id: 's',
      title: 's',
      kind: FlareConversationKind.single,
    );
    const group = ConversationRowData(
      id: 'g',
      title: 'g',
      kind: FlareConversationKind.group,
      muted: true,
    );
    List<String> kept(FlareConversationScope scope) => [
      for (final row in [direct, single, group])
        if (scope.matches(row)) row.id,
    ];
    expect(kept(FlareConversationScope.all), ['d', 's', 'g']);
    expect(kept(FlareConversationScope.direct), ['d', 's']);
    expect(kept(FlareConversationScope.groups), ['g']);
    expect(kept(FlareConversationScope.muted), ['g']);
  });
}
