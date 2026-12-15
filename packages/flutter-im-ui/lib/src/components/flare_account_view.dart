import 'package:flutter/material.dart';

import '../models/directory_data.dart'
    show
        FlareButtonVariant,
        FlareControlSize,
        FlareSettingKind,
        FlareSettingsItem;
import '../models/plugin_layout.dart';
import '../models/plugin_view.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
import 'flare_empty_state.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'flare_plugin_view.dart';
import 'flare_result_view.dart' show FlareDescriptionRows;
import 'flare_settings_list.dart' show FlareSettingsRow;
import 'flare_status_banner.dart';
import 'flare_tag.dart';

part 'flare_account_view_wallet.dart';
part 'flare_account_view_ledger.dart';

/// Explicit presentation of resolved account fields/rows; no money calculations.
enum FlarePluginPageAppearance { document, account }

@immutable
class FlareAccountEntry {
  const FlareAccountEntry(
    this.id,
    this.block,
    this.row, {
    this.separateBadge = false,
  });
  final String id;
  final FlarePluginRowsBlock block;
  final FlarePluginRow row;
  final bool separateBadge;
  String get amount => row.cells.isEmpty ? '' : row.cells.first.text;

  /// The first cell as drawn: money with its currency (R10), as Vue
  /// `flarePluginMoneyFormatted`; any other value as sent.
  String amountText(FlareStrings strings) => row.cells.isEmpty
      ? ''
      : flarePluginFormatText(
          row.cells.first.text,
          row.cells.first.format,
          strings,
        );
  String get title =>
      (separateBadge ? null : row.badge?.text) ??
      (row.cells.length > 1
          ? row.cells[1].text
          : block.columns.firstOrNull?.label ?? '');
  String get subtitle => [
    for (
      var i = separateBadge || row.badge == null ? 2 : 1;
      i < row.cells.length && i < 3;
      i++
    )
      if (block.columns.elementAtOrNull(i)?.format !=
          FlarePluginColumnFormat.time)
        row.cells[i].text,
  ].where((s) => s.isNotEmpty).join(' · ');
  int? get timeMs {
    for (var i = 0; i < row.cells.length; i++) {
      if (block.columns.elementAtOrNull(i)?.format ==
          FlarePluginColumnFormat.time) {
        return row.cells[i].timeMs;
      }
    }
    return null;
  }
}

List<FlareAccountEntry> flareAccountEntries(FlarePluginViewModel view) => [
  for (final (i, block) in view.blocks.indexed)
    if (block is FlarePluginRowsBlock)
      for (final row in flarePluginRowsOnce(block.rows))
        FlareAccountEntry(
          '$i/${row.key}',
          block,
          row,
          separateBadge:
              view.presentation?['props'] is Map &&
              (view.presentation!['props'] as Map)['rowBadgePlacement'] ==
                  'separate',
        ),
];

/// §5.2: with no account the page's key is the action that opens one — the
/// first primary action that collects a form; its progress key is the page
/// destination declared next to it (before it, else after), never a row's
/// own action (the SwiftUI kit reads the same rule).
({FlarePluginAction? create, FlarePluginAction? progress})
flareAccountSetupActions(FlarePluginViewModel view) {
  final rowActions = {
    for (final block in view.blocks.whereType<FlarePluginRowsBlock>())
      for (final action in block.actions) action.id,
  };
  final actions = [
    for (final action in flarePluginTopLevelActions(view, embedded: true))
      if (!rowActions.contains(action.id)) action,
  ];
  final create = actions
      .where(
        (a) => a.style == FlarePluginActionStyle.primary && a.form.isNotEmpty,
      )
      .firstOrNull;
  if (create == null) return (create: null, progress: null);
  final at = actions.indexOf(create);
  return (
    create: create,
    progress: [at - 1, at + 1]
        .where((i) => i >= 0 && i < actions.length)
        .map((i) => actions[i])
        .where(
          (a) => flarePluginActionRole(a) == FlarePluginActionRole.destination,
        )
        .firstOrNull,
  );
}

/// R12, §12.23: a structure-derived account (no presentation; a section
/// holding a maskable amount hero without actions, and exactly one rows block
/// of ≥ 2 columns) as the account renderer reads it — the twin of Vue
/// `flareAccountDocument`, iOS `flareAccountDocument` and Compose
/// `pluginAccountDocument`: the hero and the stats lead the fields, the
/// section's other blocks come first, and a `wallet` presentation names up
/// to two primary page actions and the rows' single page action. Any other
/// view comes back as it is.
@visibleForTesting
FlarePluginViewModel flareAccountDocument(FlarePluginViewModel view) {
  if (view.presentation != null) return view;
  bool maskable(FlarePluginBlock b) =>
      b is FlarePluginHeroBlock && b.amount && b.maskable;
  final head = view.blocks
      .whereType<FlarePluginSectionBlock>()
      .where((section) => section.blocks.any(maskable))
      .firstOrNull;
  final hero = head?.blocks.firstWhere(maskable) as FlarePluginHeroBlock?;
  final rows = view.blocks.whereType<FlarePluginRowsBlock>().toList();
  if (head == null ||
      hero == null ||
      hero.actions.isNotEmpty ||
      rows.length != 1 ||
      rows.single.columns.length < 2) {
    return view;
  }
  bool page(FlarePluginAction a) =>
      a.target?.kind == 'page' &&
      (a.confirm?.isEmpty ?? true) &&
      a.form.isEmpty;
  final entry = rows.single.actions.length == 1
      ? rows.single.actions.single
      : null;
  final slots = view.actions
      .where((a) => a.style == FlarePluginActionStyle.primary && page(a))
      .take(2)
      .toList();
  return FlarePluginViewModel(
    available: view.available,
    title: view.title,
    fields: [
      FlarePluginField(
        label: hero.label ?? '',
        value: hero.value,
        format: hero.format,
      ),
      for (final block in head.blocks)
        if (block is FlarePluginStatsBlock)
          for (final item in block.items)
            FlarePluginField(
              label: item.label,
              value: item.value,
              format: item.format,
            ),
      ...view.fields,
    ],
    actions: view.actions,
    blocks: [
      for (final block in head.blocks)
        if (!identical(block, hero) && block is! FlarePluginStatsBlock) block,
      for (final block in view.blocks)
        if (!identical(block, head)) block,
    ],
    inputs: view.inputs,
    detail: view.detail,
    nextCursor: view.nextCursor,
    menuActions: view.menuActions,
    unavailableReason: view.unavailableReason,
    minBuild: view.minBuild,
    presentation: {
      'renderer': 'account',
      'props': {
        'layout': 'wallet',
        'summaryTitle': (head.label?.isNotEmpty ?? false)
            ? head.label
            : view.title,
        if (entry != null && page(entry)) 'rowEntryAction': entry.id,
      },
      'actions': {
        for (final (index, action) in slots.indexed)
          index == 0 ? 'primary' : 'secondary': action.id,
      },
    },
  );
}

/// Returns the authorized display for this page, or null on refusal/cancel.
/// The host owns verification and error wording. Results stay off page data
/// and are discarded when the page loses visibility.
typedef FlareAccountReveal =
    Future<FlarePluginViewModel?> Function(FlarePluginViewModel masked);

/// The first field is the headline. All amounts remain server-formatted text.
/// Existing PluginView owns confirmations/forms and emits the bound row unchanged.
class FlareAccountView extends StatefulWidget {
  const FlareAccountView({
    super.key,
    required this.view,
    this.busyActionId,
    this.error,
    this.formErrors = const [],
    this.fileStates = const {},
    this.onFileAction,
    this.members = const [],
    this.membersLoading = false,
    this.membersRevision = 0,
    this.membersError,
    this.onMemberSearch,
    this.onMembersRetry,
    this.settleToken = 0,
    this.offline = false,
    this.visible = true,
    this.onRevealBalance,
    this.resolveUser,
    this.viewerId,
    this.onAction,
  });
  final FlarePluginViewModel view;

  /// The host's directory: person cells and entries read as names.
  final FlarePluginResolveUser? resolveUser;

  /// The viewer, whose own entries read 我.
  final String? viewerId;

  /// Every action is disabled, not hidden, while the host is offline (R8).
  final bool offline;

  /// A kept-alive account must mask its balances when its pane is hidden.
  final bool visible;
  final FlareAccountReveal? onRevealBalance;

  /// Reserved for the eye. Never offer a second ordinary action for it.
  static const revealBalanceAction = 'revealBalance';
  final String? busyActionId;
  final String? error;
  final List<FlarePluginFormError> formErrors;
  final Map<String, FlarePluginFileState> fileStates;
  final ValueChanged<FlarePluginFileAction>? onFileAction;
  final List<FlarePluginMember> members;
  final bool membersLoading;

  /// An authoritative roster/permission invalidation, never an ordinary search result.
  final int membersRevision;
  final String? membersError;
  final ValueChanged<String>? onMemberSearch;
  final VoidCallback? onMembersRetry;
  final int settleToken;
  final FlarePluginActionCallback? onAction;
  @override
  State<FlareAccountView> createState() => _FlareAccountViewState();
}

class _FlareAccountViewState extends State<FlareAccountView>
    with WidgetsBindingObserver {
  /// The view as drawn: a structure-derived account reads as the wallet
  /// presentation (R12, §12.23).
  late FlarePluginViewModel _view = flareAccountDocument(widget.view);
  bool _hidden = true;
  int _generation = 0;
  bool _verifying = false;
  bool _foreground = true;

  void _mask() {
    _generation++;
    _hidden = true;
    _verifying = false;
    _view = flareAccountDocument(widget.view);
  }

  final _names = <String, String>{};

  /// The action failure the reader closed (R8).
  String? _dismissedError;

  /// The view that runs the setup keys (§5.2).
  final _runner = GlobalKey<FlarePluginViewState>();
  final _revision = ValueNotifier(0);
  final _locked = ValueNotifier(false);
  bool _updateQueued = false;
  Map get _presentation {
    final props = _view.presentation?["props"];
    return props is Map ? props : const {};
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _foreground = state == AppLifecycleState.resumed;
      if (!_foreground) _mask();
    });
    // Rebuild the account information panel even if it covers this route.
    _revision.value++;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // An opaque route or a hidden tab deactivates the subtree. The wallet's
    // own transient information sheet stays part of the same page.
    if (!TickerMode.valuesOf(context).enabled) _mask();
  }

  @override
  void didUpdateWidget(covariant FlareAccountView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible ||
        widget.offline ||
        widget.onRevealBalance == null ||
        oldWidget.viewerId != widget.viewerId ||
        oldWidget.view != widget.view) {
      _mask();
    }
    if (_updateQueued) return;
    _updateQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateQueued = false;
      if (!mounted) return;
      _locked.value = widget.busyActionId != null;
      _revision.value++;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _revision.dispose();
    _locked.dispose();
    super.dispose();
  }

  FlarePluginViewModel _projection({
    List<FlarePluginField> fields = const [],
    List<FlarePluginAction> actions = const [],
    List<FlarePluginBlock> blocks = const [],
  }) => FlarePluginViewModel(
    available: _view.available,
    title: _view.title,
    fields: fields,
    inputs: _view.inputs,
    actions: actions,
    blocks: blocks,
    unavailableReason: _view.unavailableReason,
  );
  Widget _actions(
    FlarePluginViewModel view, {
    Key? key,
    FlareAccountEntry? entry,
    FlarePluginActionLayout layout = FlarePluginActionLayout.inline,
    bool labelRows = false,
    String? inlineFormActionId,
    String? inlineFormTitle,
    String? inlineFormDescription,
    bool showError = true,
    Widget? listLead,
  }) => FlarePluginView(
    key: key,
    listLead: listLead,
    resolveUser: widget.resolveUser,
    viewerId: widget.viewerId,
    fileStates: widget.fileStates,
    onFileAction: widget.onFileAction,
    view: view,
    embedded: true,
    actionLayout: layout,
    labelRows: labelRows,
    inlineFormActionId: inlineFormActionId,
    inlineFormTitle: inlineFormTitle,
    inlineFormDescription: inlineFormDescription,
    showError: showError,
    offline: widget.offline,
    busyActionId: widget.busyActionId,
    error: widget.error,
    formErrors: widget.formErrors,
    members: widget.members,
    membersLoading: widget.membersLoading,
    membersRevision: widget.membersRevision,
    membersError: widget.membersError,
    onMemberSearch: widget.onMemberSearch,
    onMembersRetry: widget.onMembersRetry,
    settleToken: widget.settleToken,
    onAction: widget.onAction == null
        ? null
        : (id, payload) {
            final binding = entry?.row.actions
                .where((a) => a.id == id)
                .firstOrNull;
            widget.onAction!(
              id,
              FlarePluginActionPayload(
                selection: payload.selection,
                formValues: payload.formValues,
                row: entry == null
                    ? payload.row
                    : (key: entry.row.key, input: binding?.input),
              ),
            );
          },
  );

  List<FlarePluginAction> get _allActions {
    final seen = <String>{};
    return [
      for (final action in [..._view.actions, ..._view.menuActions])
        if (action.id != FlareAccountView.revealBalanceAction &&
            seen.add(action.id))
          action,
    ];
  }

  List<FlarePluginAction> _boundActions(List<String> slots) {
    final bindings = _view.presentation?['actions'];
    if (bindings is! Map) return const [];
    final ids = <String>{};
    return [
      for (final slot in slots)
        for (final action in _allActions)
          if (action.id == bindings[slot] && ids.add(action.id)) action,
    ];
  }

  /// The overview card and the wallet cards (§5.1, R2.1): bg.primary,
  /// radius.card, a hairline border.
  Widget _surface(Widget child, FlareColors colors, {Key? key}) => Container(
    key: key,
    padding: const EdgeInsets.all(FlareSizes.spacingLg),
    decoration: BoxDecoration(
      color: colors.bgPrimary,
      borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
      border: Border.all(color: colors.borderSecondary),
    ),
    child: child,
  );

  // The flow's stage (填写信息 / 核对信息) is emphasised by weight only: brand colour stays with actions and links.
  Widget _copy(String key, FlareColors colors, {bool emphasis = false}) => Text(
    _presentation[key] as String,
    style: TextStyle(
      color: colors.textSecondary,
      fontWeight: emphasis ? FontWeight.w500 : FontWeight.w400,
      fontSize: FlareSizes.fontSizeSm,
    ),
  );

  bool _hasCopy(String key) =>
      _presentation[key] is String &&
      (_presentation[key] as String).trim().isNotEmpty;

  bool _urgent(FlarePluginBlock block) {
    final (text, tone) = switch (block) {
      FlarePluginNoteBlock() => (block.text, block.tone),
      FlarePluginStatusBlock() => (block.text, block.tone),
      // §5.1: the pending-operations banner leads the page with its key.
      FlarePluginBannerBlock(tone: FlarePluginBannerTone.warning) => (
        block.text,
        FlarePluginTone.warning,
      ),
      FlarePluginBannerBlock(tone: FlarePluginBannerTone.danger) => (
        block.text,
        FlarePluginTone.danger,
      ),
      _ => ('', FlarePluginTone.neutral),
    };
    return text.trim().isNotEmpty &&
        (tone == FlarePluginTone.warning || tone == FlarePluginTone.danger);
  }

  Widget _sectionTitle(String title, FlareColors colors) => Padding(
    padding: const EdgeInsets.only(
      top: FlareSizes.spacingMd,
      bottom: FlareSizes.spacingSm,
    ),
    child: Semantics(
      header: true,
      child: Text(title, style: _groupTitleStyle(colors)),
    ),
  );

  /// A group's title (账户与安全 / 账单明细 / a flow's section): one quiet label over its group, as the Vue kit's
  /// account view and plugin list titles — the host's bar already carries the page title.
  TextStyle _groupTitleStyle(FlareColors colors) => TextStyle(
    color: colors.textSecondary,
    fontWeight: FontWeight.w500,
    fontSize: FlareSizes.fontSizeSm,
  );

  /// The service list (R2.1): list cards by `group`, the danger rows in a
  /// card of their own, last, every one confirmed. The account information
  /// ([information], W-06) is the first row of its first untitled card.
  Widget _services(
    List<FlarePluginAction> actions,
    Widget? information,
    FlareColors colors,
  ) {
    if (actions.isEmpty && information == null) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('flare-account-services'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hasCopy('servicesTitle'))
          _sectionTitle(_presentation['servicesTitle'] as String, colors)
        else
          const SizedBox(height: FlareSizes.spacingLg),
        if (actions.isEmpty)
          Container(
            decoration: BoxDecoration(
              color: colors.bgPrimary,
              borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
              border: Border.all(color: colors.borderSecondary),
            ),
            clipBehavior: Clip.antiAlias,
            child: information,
          )
        else
          _actions(
            _projection(actions: actions),
            layout: FlarePluginActionLayout.list,
            showError: false,
            listLead: information,
          ),
      ],
    );
  }

  Widget _shortcuts(List<FlarePluginAction> actions, FlareColors colors) =>
      Column(
        key: const ValueKey('flare-account-shortcuts'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_hasCopy('shortcutsTitle'))
            _sectionTitle(_presentation['shortcutsTitle'] as String, colors)
          else
            const SizedBox(height: FlareSizes.spacingMd),
          _actions(
            _projection(actions: actions),
            layout: FlarePluginActionLayout.compact,
            showError: false,
          ),
        ],
      );

  /// The overview's quick keys (R2.1, §5.1 W-13): a phone's equal widths 48
  /// high, a PC's natural widths ≥ 120, 40 high.
  Widget _quick(List<FlarePluginAction> actions) => _actions(
    _projection(actions: actions),
    layout: FlarePluginActionLayout.quick,
    showError: false,
  );

  bool get _canReveal =>
      _foreground &&
      !_verifying &&
      widget.visible &&
      !widget.offline &&
      widget.busyActionId == null &&
      widget.onRevealBalance != null;

  Future<void> _toggleBalance() async {
    if (!_hidden) {
      setState(_mask);
      _revision.value++;
      return;
    }
    if (!_canReveal || ModalRoute.isCurrentOf(context) == false) return;
    final generation = ++_generation;
    setState(() => _verifying = true);
    try {
      final revealed = await widget.onRevealBalance!(_view);
      if (!mounted ||
          generation != _generation ||
          revealed == null ||
          !revealed.available ||
          ModalRoute.isCurrentOf(context) == false ||
          !_foreground) {
        return;
      }
      setState(() {
        _view = flareAccountDocument(revealed);
        _hidden = false;
      });
      _revision.value++;
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _verifying = false);
      }
    }
  }

  Widget _eye(FlareStrings strings) => FlareIconButton(
    icon: _hidden ? 'eye-off' : 'eye',
    semanticLabel: _hidden
        ? strings.accountShowBalance
        : strings.accountHideBalance,
    toggled: _hidden,
    disabled: _hidden && !_canReveal,
    onPressed: _toggleBalance,
  );

  /// A person's name from the host's directory, the id's tail until then.
  String _nameOf(String id) {
    final known = _names[id];
    if (known != null) return known;
    _names[id] = flarePluginFallbackName(id);
    final resolved = widget.resolveUser?.call(id);
    if (resolved is FlarePluginUser) {
      _names[id] = resolved.name;
    } else if (resolved is Future<FlarePluginUser?>) {
      resolved.then((user) {
        if (mounted && user != null) setState(() => _names[id] = user.name);
      }, onError: (Object _) {});
    }
    return _names[id]!;
  }

  /// R8: an action failure leads the page and can be closed.
  List<Widget> _errorBanner() {
    final error = widget.error;
    if (error == null || error.isEmpty || error == _dismissedError) {
      return const [];
    }
    return [
      FlareStatusBanner(
        key: const ValueKey('flare-account-error'),
        text: error,
        tone: FlareStatusTone.danger,
        dismissible: true,
        onDismiss: () => setState(() => _dismissedError = error),
      ),
      const SizedBox(height: FlareSizes.spacingMd),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!_view.available) return _actions(_view);
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final layout = _presentation['layout'];
    if (layout == 'flow') return _flow(colors);
    if (layout == 'wallet') return _wallet(colors, strings);
    final fields = _view.fields;
    final structured = layout == 'ledger';
    // R2.1: the ledger's bound slots, else the overview places of the page.
    final places = flarePluginActionPlaces(
      _view,
      embedded: true,
      archetype: FlarePluginPageArchetype.overview,
    );
    final quick = structured
        ? _boundActions(const ['primary', 'secondary', 'tertiary'])
        : places.quick;
    final services = structured
        ? _allActions.where((a) => !quick.any((q) => q.id == a.id)).toList()
        : [for (final group in places.list) ...group.actions, ...places.danger];
    final urgent = _view.blocks
        .where(
          (b) => structured
              ? _urgent(b)
              : b is FlarePluginNoteBlock &&
                    (b.tone == FlarePluginTone.warning ||
                        b.tone == FlarePluginTone.danger),
        )
        .toList();
    final information = _view.blocks
        .where((b) => b is! FlarePluginRowsBlock && !urgent.contains(b))
        .toList();
    final hasSummary = fields.isNotEmpty || (structured && quick.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._errorBanner(),
        if (structured &&
            (_hasCopy('contextLabel') || _hasCopy('description'))) ...[
          if (_hasCopy('contextLabel'))
            KeyedSubtree(
              key: const ValueKey('flare-account-context'),
              child: Text(
                _presentation['contextLabel'] as String,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: FlareSizes.fontSizeMd,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          if (_hasCopy('description')) ...[
            if (_hasCopy('contextLabel'))
              const SizedBox(height: FlareSizes.spacingSm),
            _copy('description', colors),
          ],
          const SizedBox(height: FlareSizes.spacingMd),
        ],
        if (urgent.isNotEmpty) ...[
          _actions(_projection(blocks: urgent), showError: false),
          const SizedBox(height: FlareSizes.spacingMd),
        ],
        if (hasSummary)
          _walletSummary(quick, colors, strings, titled: structured)
        else if (quick.isNotEmpty)
          _quick(quick),
        if (fields.isNotEmpty || _hasCopy('sectionTitle'))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingMd),
            child: Semantics(
              header: true,
              child: Text(
                _hasCopy('sectionTitle')
                    ? _presentation['sectionTitle'] as String
                    : strings.accountTransactions,
                style: _groupTitleStyle(colors),
              ),
            ),
          ),
        ..._ledger(colors, strings),
        _services(
          services,
          _informationRow(
            structured ? fields.skip(1).toList() : const [],
            information,
            strings,
          ),
          colors,
        ),
      ],
    );
  }
}
