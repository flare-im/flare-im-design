part of 'plugin_view_test.dart';

void _pluginInteractionTests() {
  group('optimistic choices', () {
    for (final scenario in vectors['optimistic'] as List) {
      final s = scenario as Map<String, dynamic>;
      testWidgets(s['name'] as String, (tester) async {
        final calls = <(String, FlarePluginActionPayload)>[];
        var view = viewOf(s['view'] as String);
        String? busy;
        String? error;
        var settle = 0;
        late StateSetter rebuild;
        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return FlarePluginView(
                  view: view,
                  busyActionId: busy,
                  error: error,
                  settleToken: settle,
                  onAction: (id, payload) => calls.add((id, payload)),
                );
              },
            ),
          ),
        );
        final choices = view.blocks.whereType<FlarePluginChoicesBlock>().first;
        List<int> shown() => shownOptions(tester, choices);

        for (final st in s['steps'] as List) {
          final before = calls.length;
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
          if (step['cancel'] == true) {
            await tester.tap(
              find.byKey(const ValueKey('flare-plugin-choices-cancel')),
            );
            await tester.pump();
            expect(
              find.byKey(const ValueKey('flare-plugin-choices-submit')),
              findsNothing,
            );
          }
          final hostStep = step['host'] as Map<String, dynamic>?;
          if (hostStep != null) {
            rebuild(() {
              if (hostStep.containsKey('busyActionId'))
                busy = hostStep['busyActionId'] as String?;
              if (hostStep['error'] != null)
                error = hostStep['error'] as String;
              if (hostStep['settleToken'] != null)
                settle = hostStep['settleToken'] as int;
              if (hostStep['view'] != null)
                view = viewOf(hostStep['view'] as String);
            });
            await tester.pump();
          }
          final emit = step['emit'] as Map<String, dynamic>?;
          expect(
            calls.length,
            before + (emit == null ? 0 : 1),
            reason: jsonEncode(step),
          );
          if (emit != null) {
            expect(calls.last.$1, emit['actionId']);
            expect(
              jsonEncode(calls.last.$2.toJson()),
              jsonEncode(emit['payload']),
            );
          }
          if (step['selected'] != null)
            expect(shown(), step['selected'], reason: jsonEncode(step));
          if (step['interactive'] != null) {
            expect(
              find
                  .descendant(
                    of: find.byKey(
                      ValueKey(
                        'flare-plugin-option-${choices.options.first.index}',
                      ),
                    ),
                    matching: find.byType(InkWell),
                  )
                  .evaluate()
                  .isNotEmpty,
              step['interactive'],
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
            );
          }
        }
      });
    }
  });

  testWidgets('confirms first, then hands the action over', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      host(
        FlarePluginView(
          view: viewOf('poll-open-single'),
          onAction: (id, _) => calls.add(id),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('flare-plugin-action-close')));
    await tester.pumpAndSettle();
    expect(find.text('结束后不能再投票，确定结束吗？'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('flare-plugin-action-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FlareButton, '结束投票').last);
    await tester.pumpAndSettle();
    expect(calls, ['close']);
  });

  testWidgets(
    'collects a form on the sheet, keeps it on errors and closes when the host is done',
    (tester) async {
      final calls = <FlarePluginActionPayload>[];
      String? busy;
      var errors = <FlarePluginFormError>[];
      late StateSetter rebuild;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return FlarePluginView(
                view: viewOf('solitaire-more'),
                busyActionId: busy,
                formErrors: errors,
                onAction: (_, payload) => calls.add(payload),
              );
            },
          ),
        ),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('flare-plugin-action-join')),
      );
      await tester.tap(find.byKey(const ValueKey('flare-plugin-action-join')));
      await tester.pumpAndSettle();
      expect(find.byType(FlarePluginForm), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('flare-plugin-form-submit')));
      await tester.pump();
      expect(find.text('必填'), findsOneWidget);
      expect(calls, isEmpty);
      await tester.enterText(
        find.descendant(
          of: find.byType(FlarePluginForm),
          matching: find.byType(EditableText),
        ),
        '《小王子》',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('flare-plugin-form-submit')));
      await tester.pump();
      expect(calls.single.formValues, {'line': '《小王子》'});
      rebuild(() => busy = 'join');
      await tester.pump();
      rebuild(() {
        busy = null;
        errors = [
          const FlarePluginFormError(
            input: 'line',
            issue: FlarePluginFormIssue.duplicateItem,
          ),
        ];
      });
      await tester.pumpAndSettle();
      expect(find.byType(FlarePluginForm), findsOneWidget);
      expect(find.text('不能重复'), findsOneWidget);
      rebuild(() => errors = []);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('flare-plugin-form-submit')));
      rebuild(() => busy = 'join');
      await tester.pump();
      rebuild(() => busy = null);
      await tester.pumpAndSettle();
      expect(find.byType(FlarePluginForm), findsNothing);
    },
  );

  group('settleToken', () {
    // Opens [action]'s form on [view], fills its first field and submits.
    Future<_SettleHostState> submitted(
      WidgetTester tester, {
      FlarePluginViewModel? view,
      String action = 'join',
      String text = '《小王子》',
      Future<void> Function()? before,
    }) async {
      await tester.pumpWidget(
        host(_SettleHost(view: view ?? viewOf('solitaire-more'))),
      );
      final state = tester.state<_SettleHostState>(find.byType(_SettleHost));
      if (before != null) {
        await before();
      } else {
        await tester.ensureVisible(
          find.byKey(ValueKey('flare-plugin-action-$action')),
        );
        await tester.tap(find.byKey(ValueKey('flare-plugin-action-$action')));
      }
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(FlarePluginForm),
              matching: find.byType(EditableText),
            )
            .first,
        text,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('flare-plugin-form-submit')));
      await tester.pump();
      expect(state.calls, hasLength(1));
      return state;
    }

    testWidgets(
      'closes a submitted form on a settle without errors, though busy never showed',
      (tester) async {
        final host = await submitted(tester);
        // Busy set and cleared within one frame: the fallback sees nothing.
        host.update(() => host.busy = 'join');
        host.update(() => host.busy = null);
        await tester.pumpAndSettle();
        expect(find.byType(FlarePluginForm), findsOneWidget);
        host.update(() => host.settle += 1);
        await tester.pumpAndSettle();
        expect(find.byType(FlarePluginForm), findsNothing);
      },
    );

    testWidgets('keeps the form open with the host\'s form errors', (
      tester,
    ) async {
      final host = await submitted(tester);
      host.update(() {
        host.errors = const [
          FlarePluginFormError(
            input: 'line',
            issue: FlarePluginFormIssue.duplicateItem,
          ),
        ];
        host.settle += 1;
      });
      await tester.pumpAndSettle();
      expect(find.byType(FlarePluginForm), findsOneWidget);
      expect(find.text('不能重复'), findsOneWidget);
    });

    testWidgets(
      'settling a form preserves the next page already pushed by the host',
      (tester) async {
        final host = await submitted(tester);
        final navigator = Navigator.of(host.context);
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Wallet authorization')),
          ),
        );
        host.update(() => host.settle += 1);
        await tester.pumpAndSettle();
        expect(find.text('Wallet authorization'), findsOneWidget);
        expect(find.byType(FlarePluginForm, skipOffstage: false), findsNothing);
        navigator.pop();
        await tester.pumpAndSettle();
        expect(find.byType(FlarePluginView), findsOneWidget);
        expect(find.byType(FlarePluginForm), findsNothing);
      },
    );

    testWidgets(
      'keeps the form open with the host\'s error and shows it there',
      (tester) async {
        final host = await submitted(tester);
        host.update(() {
          host.error = '网络异常，请重试';
          host.settle += 1;
        });
        await tester.pumpAndSettle();
        expect(find.byType(FlarePluginForm), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(FlarePluginForm),
            matching: find.text('网络异常，请重试'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'sends the carried selection with the form and reverts it on form errors',
      (tester) async {
        final base = viewOf('poll-open-single');
        final choices = base.blocks.whereType<FlarePluginChoicesBlock>().first;
        final json =
            jsonDecode(jsonEncode(viewJson('poll-open-single')))
                as Map<String, dynamic>;
        json['inputs'] = [
          {'id': 'note', 'kind': 'text', 'label': '备注', 'required': true},
        ];
        for (final block in json['blocks'] as List) {
          final b = block as Map<String, dynamic>;
          if (b['kind'] == 'choices') {
            (b['action'] as Map<String, dynamic>)['form'] = ['note'];
          }
        }
        final view = FlarePluginViewModel.fromJson(json);
        bool checked(int index) => find
            .descendant(
              of: find.byKey(ValueKey('flare-plugin-option-$index')),
              matching: find.byKey(const ValueKey('flare-plugin-option-check')),
            )
            .evaluate()
            .isNotEmpty;
        final host = await submitted(
          tester,
          view: view,
          text: '去年也是这里',
          before: () async {
            await tester.tap(
              find.byKey(
                ValueKey('flare-plugin-option-${choices.options[1].index}'),
              ),
            );
            await tester.pump();
            await tester.tap(
              find.byKey(const ValueKey('flare-plugin-choices-submit')),
            );
          },
        );
        expect(host.calls.single.selection, [1]);
        expect(host.calls.single.formValues, {'note': '去年也是这里'});
        expect(checked(1), isTrue);
        host.update(() {
          host.errors = const [
            FlarePluginFormError(
              input: 'note',
              issue: FlarePluginFormIssue.tooLong,
            ),
          ];
          host.settle += 1;
        });
        await tester.pumpAndSettle();
        expect(checked(1), isFalse);
        expect(find.byType(FlarePluginForm), findsOneWidget);
      },
    );
  });

  group('FlarePluginForm', () {
    final form = vectors['form'] as Map<String, dynamic>;
    Widget formHost({
      Map<String, Object?>? values,
      List<FlarePluginFormError> errors = const [],
      ValueChanged<Map<String, Object?>>? onSubmit,
    }) => MaterialApp(
      home: Scaffold(
        body: FlarePluginForm(
          inputs: formInputs(),
          values: values,
          errors: errors,
          members: const [
            FlarePluginMember(userId: 'u_alice01', name: 'Alice'),
            FlarePluginMember(userId: 'u_carol003', name: 'Carol'),
          ],
          onSubmit: onSubmit,
        ),
      ),
    );
    Finder field(String id) => find.byKey(ValueKey('flare-plugin-input-$id'));
    String? errorOf(WidgetTester tester, String id) {
      final f = tester.widget<FlareFormField>(
        find.descendant(of: field(id), matching: find.byType(FlareFormField)),
      );
      return f.error;
    }

    testWidgets('quiet until a submit attempt, then the client check', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final submitted = <Map<String, Object?>>[];
      await tester.pumpWidget(formHost(onSubmit: submitted.add));
      for (final input in formInputs()) {
        expect(errorOf(tester, input.id), isNull);
      }
      // formCounter: an empty value draws no counter (counters is null).
      final counters =
          ((form['initial'] as Map)['counters'] as Map?) ?? const {};
      for (final input in formInputs().where(
        (i) =>
            i.kind == FlarePluginInputKind.text ||
            i.kind == FlarePluginInputKind.textarea,
      )) {
        expect(
          tester
              .widget<FlareFormField>(
                find.descendant(
                  of: field(input.id),
                  matching: find.byType(FlareFormField),
                ),
              )
              .counter,
          counters[input.id],
        );
      }
      for (final entry in counters.entries) {
        expect(
          tester
              .widget<FlareFormField>(
                find.descendant(
                  of: field(entry.key as String),
                  matching: find.byType(FlareFormField),
                ),
              )
              .counter,
          entry.value,
        );
      }
      await tester.tap(find.byKey(const ValueKey('flare-plugin-form-submit')));
      await tester.pump();
      expect(submitted, isEmpty);
      final empty =
          (form['cases'] as List).firstWhere((c) => c['name'] == 'empty')
              as Map;
      for (final input in formInputs()) {
        final has = (empty['clientErrors'] as List).any(
          (e) => e['input'] == input.id,
        );
        expect(errorOf(tester, input.id), has ? '必填' : null, reason: input.id);
      }
    });

    testWidgets('submits the cleaned values', (tester) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final c in (form['cases'] as List).where(
        (c) => c['submitted'] != null,
      )) {
        final submitted = <Map<String, Object?>>[];
        await tester.pumpWidget(
          formHost(
            values: (c['values'] as Map).cast<String, Object?>(),
            onSubmit: submitted.add,
          ),
        );
        await tester.tap(
          find.byKey(const ValueKey('flare-plugin-form-submit')),
        );
        await tester.pump();
        expect(
          jsonEncode(submitted.single),
          jsonEncode(c['submitted']),
          reason: c['name'] as String,
        );
      }
    });

    testWidgets('resets a selection when dynamic choices change', (
      tester,
    ) async {
      final submitted = <Map<String, Object?>>[];
      Widget selectionForm(List<({String value, String label})> choices) =>
          MaterialApp(
            home: Scaffold(
              body: FlarePluginForm(
                inputs: [
                  FlarePluginInput(
                    id: 'method',
                    kind: FlarePluginInputKind.select,
                    label: 'Method',
                    required: true,
                    choices: choices,
                  ),
                ],
                onSubmit: submitted.add,
              ),
            ),
          );
      List<({String value, String label})> allChoices() => [
        (value: 'bankCard', label: 'Bank card'),
        (value: 'alipay', label: 'Alipay'),
        (value: 'wechat', label: 'WeChat'),
        (value: 'address', label: 'Address'),
      ];

      await tester.pumpWidget(selectionForm(allChoices()));
      await tester.tap(find.text('Bank card'));
      await tester.pump();
      expect(
        tester.widget<FlareRadioGroup>(find.byType(FlareRadioGroup)).value,
        'bankCard',
      );

      // A host rebuild with identical choices preserves the current draft.
      await tester.pumpWidget(selectionForm(allChoices()));
      expect(
        tester.widget<FlareRadioGroup>(find.byType(FlareRadioGroup)).value,
        'bankCard',
      );

      await tester.pumpWidget(
        selectionForm([(value: 'alipay', label: 'Alipay')]),
      );
      expect(
        tester.widget<FlareRadioGroup>(find.byType(FlareRadioGroup)).value,
        isEmpty,
      );
      await tester.tap(find.byKey(const ValueKey('flare-plugin-form-submit')));
      await tester.pump();
      expect(submitted, isEmpty);

      await tester.tap(find.text('Alipay'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('flare-plugin-form-submit')));
      await tester.pump();
      expect(submitted, [
        {'method': 'alipay'},
      ]);
    });

    testWidgets('shows the host errors until the input is edited', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final valid =
          (form['cases'] as List).firstWhere((c) => c['name'] == 'valid')
              as Map;
      final errors = [
        for (final e in form['hostErrors'] as List)
          FlarePluginFormError.fromJson(
            ((e as Map)['error'] as Map).cast<String, Object?>(),
          )!,
      ];
      await tester.pumpWidget(
        formHost(
          values: (valid['values'] as Map).cast<String, Object?>(),
          errors: errors,
        ),
      );
      for (final entry in (form['shownPerInput'] as Map).entries) {
        expect(
          errorOf(tester, entry.key as String),
          entry.value,
          reason: entry.key as String,
        );
      }
      await tester.enterText(
        find.descendant(
          of: field('title'),
          matching: find.byType(EditableText),
        ),
        '新的标题',
      );
      await tester.pump();
      expect(errorOf(tester, 'title'), isNull);
      expect(errorOf(tester, 'limit'), '超出范围');
    });

    testWidgets('adds and removes option rows inside their limits', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(formHost());
      final initial = (form['initial'] as Map)['options'] as Map;
      Finder rows() => find.descendant(
        of: field('options'),
        matching: find.byType(FlareInput),
      );
      expect(rows(), findsNWidgets(initial['rows'] as int));
      expect(
        tester
            .widget<FlareIconButton>(
              find.byKey(const ValueKey('flare-plugin-option-remove-0')),
            )
            .disabled,
        !(initial['canRemove'] as bool),
      );
      for (var i = 0; i < 5; i += 1) {
        await tester.tap(find.byKey(const ValueKey('flare-plugin-option-add')));
        await tester.pump();
      }
      expect(rows(), findsNWidgets(5));
      expect(
        tester
            .widget<FlareButton>(
              find.byKey(const ValueKey('flare-plugin-option-add')),
            )
            .disabled,
        isTrue,
      );
      await tester.tap(
        find.byKey(const ValueKey('flare-plugin-option-remove-0')),
      );
      await tester.pump();
      expect(rows(), findsNWidgets(4));
    });

    testWidgets('picks one member through the contact picker when max is 1', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(formHost());
      await tester.tap(
        find.byKey(const ValueKey('flare-plugin-members-choose-owner')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FlareContactPicker), findsOneWidget);
      await tester.tap(find.text('Carol').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('flare-plugin-members-owner')),
            )
            .data,
        'Carol',
      );
    });

    testWidgets('picking members from a typed field leaves the keyboard down', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(formHost());
      await tester.showKeyboard(find.byType(EditableText).first);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.tap(
        find.byKey(const ValueKey('flare-plugin-members-choose-owner')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Carol').last);
      await tester.pumpAndSettle();
      expect(find.byType(FlareContactPicker), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        FocusManager.instance.primaryFocus?.context?.widget,
        isNot(isA<EditableText>()),
      );
    });
  });
}

/// A host that owns the settle inputs of a card, for the settleToken tests.
class _SettleHost extends StatefulWidget {
  const _SettleHost({required this.view});
  final FlarePluginViewModel view;

  @override
  State<_SettleHost> createState() => _SettleHostState();
}

class _SettleHostState extends State<_SettleHost> {
  final calls = <FlarePluginActionPayload>[];
  String? busy;
  String? error;
  List<FlarePluginFormError> errors = const [];
  int settle = 0;

  void update(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) => FlarePluginView(
    view: widget.view,
    busyActionId: busy,
    error: error,
    formErrors: errors,
    settleToken: settle,
    onAction: (_, payload) => calls.add(payload),
  );
}
