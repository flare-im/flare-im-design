part of 'plugin_view_test.dart';

void _pluginRules() {
  group('rules', () {
    test('time blocks', () {
      for (final v in vectors['time'] as List) {
        final c = v as Map<String, dynamic>;
        final offset = c['utcOffsetMinutes'] as int;
        expect(
          flarePluginTimeText(
            c['atMs'] as int,
            c['endMs'] as int?,
            nowMs,
            zh,
            utcOffsetMinutes: offset,
          ),
          c['zh'],
          reason: c['name'] as String,
        );
        expect(
          flarePluginTimeText(
            c['atMs'] as int,
            c['endMs'] as int?,
            nowMs,
            flareStringsEnglish,
            utcOffsetMinutes: offset,
          ),
          c['en'],
          reason: c['name'] as String,
        );
      }
    });

    test('countdown', () {
      for (final v in vectors['countdown'] as List) {
        final c = v as Map<String, dynamic>;
        final got = flarePluginCountdown(
          c['atMs'] as int,
          c['nowMs'] as int,
          zh,
        );
        expect(got.text, c['zh'], reason: c['name'] as String);
        expect(got.refreshMs, c['refreshMs'], reason: c['name'] as String);
        expect(
          flarePluginCountdown(
            c['atMs'] as int,
            c['nowMs'] as int,
            flareStringsEnglish,
          ).text,
          c['en'],
        );
      }
    });

    test('fallback names', () {
      for (final v in vectors['fallbackNames'] as List) {
        expect(
          flarePluginFallbackName((v as Map)['userId'] as String),
          v['name'],
        );
      }
    });

    test('form check, submitted values and issue texts', () {
      final inputs = formInputs();
      final form = vectors['form'] as Map<String, dynamic>;
      for (final v in form['cases'] as List) {
        final c = v as Map<String, dynamic>;
        final draft = flarePluginDraft(
          inputs,
          (c['values'] as Map).cast<String, Object?>(),
        );
        expect(
          [
            for (final e in flarePluginCheckForm(inputs, draft))
              {'input': e.input, 'issue': e.issue.name},
          ],
          c['clientErrors'],
          reason: c['name'] as String,
        );
        if (c['submitted'] != null) {
          expect(
            jsonEncode(flarePluginFormValues(inputs, draft)),
            jsonEncode(c['submitted']),
            reason: c['name'] as String,
          );
        }
      }
      for (final v in form['hostErrors'] as List) {
        final e = FlarePluginFormError.fromJson(
          ((v as Map)['error'] as Map).cast<String, Object?>(),
        )!;
        final input = inputs.firstWhere((i) => i.id == e.input);
        expect(flarePluginIssueText(e.issue, input, zh), v['zh']);
        expect(
          flarePluginIssueText(e.issue, input, flareStringsEnglish),
          v['en'],
        );
      }
    });

    test('views parsed twice from the same JSON are equal', () {
      expect(viewOf('task'), viewOf('task'));
      expect(viewOf('task') == viewOf('schedule'), isFalse);
    });
  });

  group('render facts', () {
    for (final vector in views.where(drawnHere)) {
      testWidgets('renders ${vector['id']}', (tester) async {
        final view = FlarePluginViewModel.fromJson(
          (vector['view'] as Map).cast<String, Object?>(),
        );
        final embedded = vector['embedded'] == true;
        await tester.pumpWidget(
          host(
            FlarePluginView(
              view: view,
              embedded: embedded,
              viewerId: vector['viewerId'] as String?,
              displayName: vector['displayName'] as String?,
              resolveUser: resolveUser,
              onAction: (_, _) {},
            ),
          ),
        );
        final facts = vector['expect'] as Map<String, dynamic>;
        // An embedded view has no title row (only an unavailable one names
        // itself).
        if (!embedded || !view.available) {
          expect(find.text(facts['title'] as String), findsWidgets);
        }
        for (final f in facts['fields'] as List) {
          expect(find.text((f as Map)['value'] as String), findsOneWidget);
        }
        final blocks = facts['blocks'] as List;
        for (var i = 0; i < blocks.length; i += 1) {
          final fact = blocks[i] as Map<String, dynamic>;
          final scope = find.byKey(ValueKey('flare-plugin-block-$i'));
          expect(scope, findsOneWidget, reason: '${vector['id']} block $i');
          final texts = textsIn(tester, scope);
          switch (fact['kind']) {
            case 'text':
              expect(texts.first, fact['text']);
            case 'fields':
              for (final f in fact['fields'] as List) {
                expect(texts, containsAll([(f as Map)['label'], f['value']]));
              }
            case 'choices':
              final options = fact['options'] as List;
              final source =
                  (view.blocks[i] as FlarePluginChoicesBlock).options;
              for (var o = 0; o < options.length; o += 1) {
                final of = options[o] as Map<String, dynamic>;
                final row = find.byKey(
                  ValueKey('flare-plugin-option-${source[o].index}'),
                );
                final rowTexts = textsIn(tester, row);
                expect(rowTexts, contains(of['label']));
                final boxes =
                    fact['interactive'] == true && fact['multiple'] == true;
                if (!boxes) {
                  expect(
                    find
                        .descendant(
                          of: row,
                          matching: find.byKey(
                            const ValueKey('flare-plugin-option-check'),
                          ),
                        )
                        .evaluate()
                        .isNotEmpty,
                    of['selected'],
                    reason: '${of['label']} selected',
                  );
                }
                // An option the cap holds back (rules.maxSelections) stays
                // listed, dimmed and not tappable.
                final enabled = of['enabled'] as bool? ?? true;
                expect(
                  optionTappable(tester, source[o].index),
                  fact['interactive'] == true && enabled,
                  reason: '${of['label']} tappable',
                );
                expect(
                  find.descendant(of: row, matching: find.byType(Opacity)),
                  enabled ? findsNothing : findsOneWidget,
                  reason: '${of['label']} dimmed',
                );
                if (of['percentText'] != null) {
                  expect(
                    rowTexts,
                    containsAll([of['percentText'], of['votesText']]),
                  );
                  final bar = tester.widget<FractionallySizedBox>(
                    find.descendant(
                      of: row,
                      matching: find.byKey(
                        const ValueKey('flare-plugin-option-bar'),
                      ),
                    ),
                  );
                  expect(bar.widthFactor, (of['bar'] as int) / 100);
                } else {
                  expect(
                    find.descendant(
                      of: row,
                      matching: find.byKey(
                        const ValueKey('flare-plugin-option-bar'),
                      ),
                    ),
                    findsNothing,
                  );
                }
              }
              final submit = find.descendant(
                of: scope,
                matching: find.byKey(
                  const ValueKey('flare-plugin-choices-submit'),
                ),
              );
              final submitFact = fact['submit'] as Map<String, dynamic>?;
              expect(submit.evaluate().isNotEmpty, submitFact != null);
              if (submitFact != null) {
                expect(
                  tester.widget<FlareButton>(submit).label,
                  submitFact['label'],
                );
                expect(
                  tester.widget<FlareButton>(submit).disabled,
                  !(submitFact['enabled'] as bool),
                );
              }
              final footer = find.descendant(
                of: scope,
                matching: find.byKey(
                  const ValueKey('flare-plugin-choices-footer'),
                ),
              );
              expect(
                footer.evaluate().isEmpty
                    ? null
                    : tester.widget<Text>(footer).data,
                fact['footer'],
              );
            case 'entries':
              final rows = fact['rows'] as List;
              for (var r = 0; r < rows.length; r += 1) {
                final row = rows[r] as Map<String, dynamic>;
                expect(texts, contains(row['text']));
                if (row['name'] != null) expect(texts, contains(row['name']));
                if (row['number'] != null)
                  expect(texts, contains('${row['number']}.'));
                // Grouped lists: the header before the group's first row,
                // and the viewer's own rows tagged "我".
                if (row['group'] != null) {
                  expect(texts, contains(row['group']));
                }
                if (row.containsKey('me')) {
                  expect(
                    find.byKey(ValueKey('flare-plugin-entry-me-$r')),
                    row['me'] == true ? findsOneWidget : findsNothing,
                    reason: '${vector['id']} row $r me',
                  );
                }
                // The badge: the kit tag in its tone, an unknown tone
                // neutral (rules.badge).
                final badgeKey = find.byKey(
                  ValueKey('flare-plugin-entry-badge-$r'),
                );
                final badge = row['badge'] as Map<String, dynamic>?;
                if (badge == null) {
                  expect(badgeKey, findsNothing);
                } else {
                  expect(tagOf(tester, badgeKey), (
                    badge['text'],
                    toneInk(badge['tone'] as String),
                  ), reason: '${vector['id']} row $r badge');
                }
                // Drawing order: name, me, badge, text.
                final order = row['order'] as List?;
                if (order != null) {
                  final parts = {
                    'name': 'flare-plugin-entry-name-$r',
                    'me': 'flare-plugin-entry-me-$r',
                    'badge': 'flare-plugin-entry-badge-$r',
                    'text': 'flare-plugin-entry-text-$r',
                  };
                  final drawn = [
                    for (final part in parts.entries)
                      if (find
                          .byKey(ValueKey(part.value))
                          .evaluate()
                          .isNotEmpty)
                        (
                          part.key,
                          tester
                              .getTopLeft(find.byKey(ValueKey(part.value)))
                              .dx,
                        ),
                  ]..sort((a, b) => a.$2.compareTo(b.$2));
                  expect(
                    [for (final d in drawn) d.$1],
                    order,
                    reason: '${vector['id']} row $r order',
                  );
                }
              }
              if ((view.blocks[i] as FlarePluginEntriesBlock).numbered ==
                  false) {
                expect(
                  texts.where((t) => RegExp(r'^\d+\.$').hasMatch(t)),
                  isEmpty,
                );
              }
              if (fact['seeAll'] != null)
                expect(texts, contains(fact['seeAll']));
              if (fact['empty'] != null) expect(texts, contains(fact['empty']));
            case 'people':
              for (final g in fact['groups'] as List) {
                final group = g as Map<String, dynamic>;
                expect(
                  texts,
                  containsAll([group['label'], group['countText']]),
                );
                for (final id in group['avatars'] as List) {
                  expect(
                    find.byKey(ValueKey('flare-plugin-person-$id')),
                    findsWidgets,
                  );
                }
              }
            case 'status':
              expect(texts, contains(fact['text']));
              if (fact['label'] != null) expect(texts, contains(fact['label']));
            case 'progress':
              expect(texts, contains(fact['text']));
              final fill = tester.widget<FractionallySizedBox>(
                find.descendant(
                  of: scope,
                  matching: find.byKey(
                    const ValueKey('flare-plugin-progress-fill'),
                  ),
                ),
              );
              expect(fill.widthFactor, (fact['percent'] as int) / 100);
            case 'time':
              final block = view.blocks[i] as FlarePluginTimeBlock;
              final device = flarePluginTimeText(
                block.atMs,
                block.endMs,
                nowMs,
                zh,
              );
              expect(
                tester
                    .widget<Text>(
                      find.descendant(
                        of: scope,
                        matching: find.byKey(
                          const ValueKey('flare-plugin-time'),
                        ),
                      ),
                    )
                    .data,
                device,
              );
              if (DateTime.fromMillisecondsSinceEpoch(
                    block.atMs,
                  ).timeZoneOffset.inMinutes ==
                  480)
                expect(device, fact['text']);
              final countdown = find.descendant(
                of: scope,
                matching: find.byKey(const ValueKey('flare-plugin-countdown')),
              );
              expect(
                countdown.evaluate().isEmpty
                    ? null
                    : tester.widget<Text>(countdown).data,
                fact['countdown'],
              );
            case 'divider':
              expect(
                find.descendant(of: scope, matching: find.byType(Divider)),
                findsOneWidget,
              );
            case 'note':
              expect(texts, [fact['text']]);
          }
        }
        for (final a in facts['actions'] as List) {
          final action = a as Map<String, dynamic>;
          final key = tester.widget<FlareButton>(
            find.byKey(ValueKey('flare-plugin-action-${action['id']}')),
          );
          expect(key.label, action['label']);
          expect(key.variant.name, action['variant']);
        }
        if (facts['bodyHidden'] == true)
          expect(find.byType(FlareButton), findsNothing);
        // The reason line (rules.unavailableReason).
        final reason = facts['reason'] as String?;
        final reasonLine = find.byKey(FlarePluginView.reasonKey);
        if (reason == null) {
          expect(reasonLine, findsNothing);
        } else {
          expect(tester.widget<Text>(reasonLine).data, reason);
        }
        // The card's ⋯ menu (rules.menuActions): a key in the title row, or
        // keys after the actions when embedded.
        final menu = (facts['menu'] as List? ?? const [])
            .cast<Map<String, dynamic>>();
        if (menu.isEmpty || embedded) {
          expect(find.byKey(FlarePluginView.menuKey), findsNothing);
        }
        if (menu.isNotEmpty && embedded) {
          expect(facts['menuPresentation'], 'keys');
          for (final item in menu) {
            final key = tester.widget<FlareButton>(
              find.byKey(ValueKey('flare-plugin-action-${item['id']}')),
            );
            expect(key.label, item['label']);
            expect(key.variant.name, item['variant']);
          }
        } else if (menu.isNotEmpty) {
          await tester.tap(find.byKey(FlarePluginView.menuKey));
          await tester.pumpAndSettle();
          for (final item in menu) {
            expect(find.text(item['label'] as String), findsOneWidget);
          }
        }
      });
    }
  });

  group('protocol v2 rules', () {
    test('unavailable reasons: every copy', () {
      for (final v
          in (vectors['unavailableReasons'] as List)
              .cast<Map<String, dynamic>>()) {
        final reason = FlarePluginUnavailableReason.values.firstWhere(
          (r) => flarePluginUnavailableReasonName(r) == v['reason'],
        );
        expect(flarePluginUnavailableReasonText(reason, zh), v['zh']);
      }
      expect(
        (vectors['unavailableReasons'] as List).length,
        FlarePluginUnavailableReason.values.length,
      );
    });

    test('entry group headers: label · N 票 · P%', () {
      for (final v
          in (vectors['entryGroupHeaders'] as List)
              .cast<Map<String, dynamic>>()) {
        final group = FlarePluginEntryGroup.fromJson(
          (v['group'] as Map).cast<String, Object?>(),
        );
        expect(flarePluginEntryGroupHeader(group, zh), v['zh']);
        expect(
          flarePluginEntryGroupHeader(group, flareStringsEnglish),
          v['en'],
        );
      }
    });

    testWidgets('a menu action runs like a button: confirm, then action', (
      tester,
    ) async {
      final calls = <String>[];
      await tester.pumpWidget(
        host(
          FlarePluginView(
            view: viewOf('poll-v2-menu'),
            onAction: (id, _) => calls.add(id),
          ),
        ),
      );
      await tester.tap(find.byKey(FlarePluginView.menuKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('结束投票'));
      await tester.pumpAndSettle();
      // The danger confirm comes first.
      expect(calls, isEmpty);
      expect(find.text('结束后不能再投票，确定结束吗？'), findsOneWidget);
      await tester.tap(find.widgetWithText(FlareButton, '结束投票').last);
      await tester.pumpAndSettle();
      expect(calls, ['close']);
    });

    testWidgets('busy disables the ⋯ key', (tester) async {
      await tester.pumpWidget(
        host(
          FlarePluginView(
            view: viewOf('poll-v2-menu'),
            busy: true,
            onAction: (_, _) {},
          ),
        ),
      );
      expect(
        tester
            .widget<FlareIconButton>(find.byKey(FlarePluginView.menuKey))
            .disabled,
        isTrue,
      );
    });

    testWidgets('the ⋯ key sits at the trailing edge of the title row, '
        'whatever the title', (tester) async {
      final json = viewJson('poll-v2-menu');
      for (final title in ['', '投', '一个很长很长很长很长很长很长很长很长很长的投票标题']) {
        await tester.pumpWidget(
          host(
            FlarePluginView(
              view: FlarePluginViewModel.fromJson({...json, 'title': title}),
              onAction: (_, _) {},
            ),
          ),
        );
        final card = tester.getRect(
          find.byKey(const ValueKey('flare-plugin-card')),
        );
        final key = tester.getRect(find.byKey(FlarePluginView.menuKey));
        // The card's inner edge: its spacing.md padding (and the hairline).
        expect(
          key.right,
          closeTo(card.right - FlareSizes.spacingMd - 1, 1.01),
          reason: '"$title"',
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a read-only copy draws its content and no controls', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          FlarePluginView(
            view: viewOf('unbound-copy'),
            onAction: (_, _) {},
            onOpenDetail: () {},
          ),
        ),
      );
      expect(find.text('桌游'), findsOneWidget);
      expect(find.byType(FlareButton), findsNothing);
      expect(find.byKey(FlarePluginView.menuKey), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('flare-plugin-option-1')),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
      final line = tester.widget<Text>(find.byKey(FlarePluginView.reasonKey));
      expect(line.data, '副本，仅供查看');
      expect(line.style!.color, FlareColors.light.textTertiary);
    });
  });

  group('badges and the choices cap', () {
    test('a badge tone outside PluginTone draws neutral', () {
      expect(flarePluginBadgeTone('success'), FlarePluginTone.success);
      expect(flarePluginBadgeTone('accent'), FlarePluginTone.neutral);
      expect(flarePluginBadgeTone(null), FlarePluginTone.neutral);
      expect(
        FlarePluginBadge.fromJson({'text': '奖励'})!.tone,
        FlarePluginTone.neutral,
      );
    });

    test('the cap is a positive count on a multiple choice only', () {
      FlarePluginChoicesBlock block(Map<String, Object?> extra) =>
          FlarePluginBlock.fromJson({
                'kind': 'choices',
                'options': const <Object?>[],
                ...extra,
              })
              as FlarePluginChoicesBlock;
      expect(
        flarePluginChoiceCap(block({'multiple': true, 'maxSelections': 2})),
        2,
      );
      expect(flarePluginChoiceCap(block({'maxSelections': 2})), isNull);
      expect(
        flarePluginChoiceCap(block({'multiple': true, 'maxSelections': 0})),
        isNull,
      );
      expect(flarePluginChoiceCap(block({'multiple': true})), isNull);
    });

    test('filter inputs (filterInputs)', () {
      final f = vectors['filterInputs'] as Map<String, dynamic>;
      for (final v in f['cases'] as List) {
        final c = v as Map<String, dynamic>;
        final view = FlarePluginViewModel.fromJson({
          'available': true,
          'title': 'admin',
          'inputs': [
            for (final id in f['inputs'] as List)
              {'id': id, 'kind': 'text', 'label': id},
          ],
          'blocks': [
            {
              'kind': 'rows',
              'source': 'x.list',
              'columns': const <Object?>[],
              'rows': const <Object?>[],
              'actions': const <Object?>[],
              'filters': ?c['filters'],
            },
          ],
        });
        expect(
          [for (final input in flarePluginFilterInputs(view)) input.id],
          c['expect'],
          reason: c['name'] as String,
        );
      }
    });

    for (final scenario in vectors['maxSelections'] as List) {
      final s = scenario as Map<String, dynamic>;
      testWidgets('maxSelections: ${s['name']}', (tester) async {
        final calls = <(String, FlarePluginActionPayload)>[];
        final view = viewOf(s['view'] as String);
        await tester.pumpWidget(
          host(
            FlarePluginView(
              view: view,
              embedded: s['embedded'] == true,
              onAction: (id, payload) => calls.add((id, payload)),
            ),
          ),
        );
        final choices = view.blocks.whereType<FlarePluginChoicesBlock>().first;
        var seen = 0;
        for (final st in s['steps'] as List) {
          final step = st as Map<String, dynamic>;
          final tap = step['tap'] ?? step['toggle'];
          if (tap != null) {
            await tester.tap(find.byKey(ValueKey('flare-plugin-option-$tap')));
            await tester.pump();
          }
          if (step['submit'] == true) {
            await tester.tap(
              find.byKey(const ValueKey('flare-plugin-choices-submit')),
            );
            await tester.pump();
          }
          final reason = jsonEncode(step);
          if (step['selected'] != null) {
            expect(
              shownOptions(tester, choices),
              step['selected'],
              reason: reason,
            );
          }
          if (step['enabled'] != null) {
            expect(
              [
                for (final o in choices.options)
                  optionTappable(tester, o.index),
              ],
              step['enabled'],
              reason: reason,
            );
          }
          if (step['submitEnabled'] != null) {
            expect(
              tester
                  .widget<FlareButton>(
                    find.byKey(const ValueKey('flare-plugin-choices-submit')),
                  )
                  .disabled,
              !(step['submitEnabled'] as bool),
              reason: reason,
            );
          }
          if (step.containsKey('emit')) {
            final emit = step['emit'] as Map<String, dynamic>?;
            if (emit == null) {
              expect(calls.length, seen, reason: reason);
            } else {
              expect(calls.length, seen + 1, reason: reason);
              expect(calls.last.$1, emit['actionId']);
              expect(calls.last.$2.toJson(), emit['payload']);
            }
          } else {
            expect(calls.length, seen, reason: reason);
          }
          seen = calls.length;
        }
      });
    }

    testWidgets('the cap hint leads the footer of an embedded view and of '
        'the detail sheet', (tester) async {
      String? footer() {
        final f = find.byKey(const ValueKey('flare-plugin-choices-footer'));
        return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
      }

      await tester.pumpWidget(
        host(
          FlarePluginView(
            view: viewOf('poll-max-selections'),
            embedded: true,
            onAction: (_, _) {},
          ),
        ),
      );
      expect(footer(), '最多选 2 项');
      await tester.pumpWidget(
        host(
          FlarePluginDetailSheet(
            view: viewOf('poll-max-selections-voted'),
            onAction: (_, _) {},
          ),
        ),
      );
      expect(footer(), '最多选 2 项');
      expect(optionTappable(tester, 1), isFalse);
      await tester.tap(find.byKey(const ValueKey('flare-plugin-option-0')));
      await tester.pump();
      expect(optionTappable(tester, 1), isTrue);
      // A closed poll has no hint: it cannot be chosen.
      final closed = Map<String, Object?>.of(viewJson('poll-max-selections'));
      closed['blocks'] = [
        {
          ...((closed['blocks'] as List).first as Map).cast<String, Object?>(),
          'closed': true,
        },
      ];
      await tester.pumpWidget(
        host(FlarePluginView(view: FlarePluginViewModel.fromJson(closed))),
      );
      expect(footer(), '已结束');
    });
  });
}
