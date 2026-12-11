import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart';
import '../models/plugin_layout.dart';
import '../models/plugin_view.dart';
import '../models/plural.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_action_menu.dart';
import 'flare_resolved_presentation.dart';
import 'flare_avatar.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'flare_message_card_shell.dart';
import 'flare_plugin_blocks_extra.dart';
import 'flare_plugin_form.dart';
import 'flare_plugin_protected_media.dart';
import 'flare_plugin_upgrade_notice.dart';
import 'flare_empty_state.dart';
import 'flare_result_view.dart';
import 'flare_settings_list.dart';
import 'flare_scene_panels.dart';
import 'flare_screen.dart';
import 'flare_status_banner.dart';
import 'flare_tag.dart';

part 'flare_plugin_view_placements.dart';
part 'flare_plugin_view_text_blocks.dart';
part 'flare_plugin_view_choices.dart';
part 'flare_plugin_view_people.dart';
part 'flare_plugin_view_rows.dart';
part 'flare_plugin_view_task_bar.dart';
part 'flare_plugin_view_status.dart';

/// Visual placement only; every layout keeps the same guarded action runner.
/// [roles] is a plugin page's (rules.actionRoles): each top-level action is
/// drawn where its role and the page's archetype put it — the overview's
/// quick keys and grouped list cards, a task's action row, a records page's
/// command keys and "more actions" card, the danger card last. The page
/// itself draws the records header key, and a task's pinned bar when
/// [FlarePluginView.pinBar] is set. [list] draws the account layout's
/// service list as R2.1 list cards (by `group`, the danger rows in a card of
/// their own, last); [quick] draws its keys as the overview's quick row.
enum FlarePluginActionLayout { inline, compact, list, roles, quick }

/// A plugin card: the core SDK's resolved view drawn as a kit business card
/// (spec Message/PluginView; facts in spec/plugin-view-vectors.json). Inert —
/// it reads no paths, evaluates nothing and calls no network; actions go out
/// through [onAction] as opaque ids with the viewer's selection or form
/// values, and the host invokes them.
///
/// Choices are marked at once when submitted and settle when a new [view]
/// arrives; a new non-empty [error] reverts them. An action with a form opens
/// [FlarePluginForm] on the kit sheet. The host's settle signal is
/// [settleToken] (incremented once per finished action, after [error] and
/// [formErrors] are set for it): without either a submitted form closes and
/// the mark stays until the new view; with [error] the mark reverts and the
/// form stays; with [formErrors] the form stays with them. [busyActionId]
/// leaving the action settles the same way as a fallback.
///
/// Protocol v2 (`spec/plugin-view-vectors.json` rules.menuActions,
/// entriesGrouped, unavailableReason, shell): [FlarePluginViewModel.menuActions]
/// open from a ⋯ key at the end of the title row (the kit action menu; an
/// embedded view draws them as keys after its actions) and run like buttons;
/// a grouped entries list draws "选项 · N 票 · P%" before each group and tags
/// the [viewerId]'s rows "我"; an unavailable view says why after its title,
/// led by [displayName]; a read-only copy draws its content and closes with
/// "副本，仅供查看". The card shell is the message's card surface — nothing is
/// drawn around it — and a quoted reply ([FlareCardQuote]) sits inside it,
/// above the title row.
///
/// Entries and rows draw their badge as the kit tag in its tone (rules.badge).
/// A multiple choice with maxSelections disables the options outside a full
/// draft, submits only a draft within the cap and leads its footer with
/// "最多选 n 项" (rules.maxSelections). A rows block (a plugin page) is a list:
/// each key once, the badge and the first cell, the other cells, and the
/// row's action keys, which run like buttons and carry the row
/// (rules.pageRows).
class FlarePluginView extends StatefulWidget {
  const FlarePluginView({
    super.key,
    required this.view,
    this.onInteractionChanged,
    this.icon,
    this.displayName,
    this.viewerId,
    this.busy = false,
    this.busyActionId,
    this.error,
    this.embedded = false,
    this.actionLayout = FlarePluginActionLayout.inline,
    this.archetype,
    this.labelRows = false,
    this.inlineFormActionId,
    this.inlineFormTitle,
    this.inlineFormDescription,
    this.showError = true,
    this.inset = FlarePluginViewInset.none,
    this.listLead,
    this.resolveUser,
    this.members = const [],
    this.membersLoading = false,
    this.membersRevision = 0,
    this.membersError,
    this.onMemberSearch,
    this.onMembersRetry,
    this.formErrors = const [],
    this.fileStates = const {},
    this.onFileAction,
    this.locationStates = const {},
    this.onLocationAction,
    this.protectedMedia = const {},
    this.onProtectedMediaRead,
    this.settleToken = 0,
    this.onAction,
    this.onOpenDetail,
    this.resolveImage,
    this.onQrRefresh,
    this.upgradeStatus,
    this.onUpdate,
    this.upgradeBusy = false,
    this.offline = false,
    this.pinBar = false,
    this.onDone,
    this.onClearFilters,
  });

  final FlarePluginViewModel view;

  /// The host is offline: every action is disabled, not hidden (R8).
  final bool offline;

  /// [FlarePluginActionLayout.roles]: the page pins a task's bar and
  /// bar-secondary keys itself (a phone), so the view leaves them out.
  final bool pinBar;

  /// A result block's done key (R7); without it the result has none.
  final VoidCallback? onDone;

  /// A page filter other than "all" is chosen (§5.8): an empty list says
  /// so and offers to clear it.
  final VoidCallback? onClearFilters;
  final ValueChanged<bool>? onInteractionChanged;

  /// Kit icon name before the title (the plugin's icon).
  final String? icon;

  /// The card envelope's displayName (the plugin's name): leads the reason
  /// line of an unavailable view ("投票 · 插件已停用").
  final String? displayName;

  /// The viewer's user id: entries rows of that user carry the "我" tag.
  final String? viewerId;

  /// The whole card is busy: every action, choice and submit is disabled.
  final bool busy;

  /// The action in flight: its key spins and every other control waits.
  final String? busyActionId;

  /// Failure text from the host, at the bottom of the card (and in an open
  /// form).
  final String? error;

  /// No card shell or title row (the detail sheet draws the view). An
  /// unavailable embedded view still says what it was: its title as one line
  /// of secondary text.
  final bool embedded;

  final FlarePluginActionLayout actionLayout;

  /// With [FlarePluginActionLayout.roles], the page prototype to place the
  /// actions by instead of the derived one (the account layout's overview).
  final FlarePluginPageArchetype? archetype;

  /// Show page row details as column label/value pairs below each row title.
  final bool labelRows;

  /// A top-level action whose eligible form is composed into this view.
  final String? inlineFormActionId;

  /// Optional heading immediately before an eligible inline form.
  final String? inlineFormTitle;

  /// Supporting copy for that inline form; no effect on action eligibility.
  final String? inlineFormDescription;

  /// Composed pages may draw the host error once, while open forms still receive it.
  final bool showError;

  /// Where the view sits: [FlarePluginViewInset.sheet] gives it the
  /// bottom-sheet insets (md / lg / xl, as [FlarePluginForm]) for a view put
  /// straight into a kit sheet; [FlarePluginViewInset.sheetTop] the same
  /// without the bottom one, for a view with more of the sheet under it (a
  /// preface above [FlarePluginForm]). It pads every state: the embedded
  /// body, available or not, and a card shell kept in a sheet (around the
  /// shell, which keeps its own padding).
  final FlarePluginViewInset inset;

  /// A row drawn first in the [FlarePluginActionLayout.list] layout's first
  /// untitled card, above its actions (the account view's "账户信息 ›", W-06);
  /// with no such card it gets a card of its own, first.
  final Widget? listLead;
  final FlarePluginResolveUser? resolveUser;

  /// Candidates for members inputs in action forms.
  final List<FlarePluginMember> members;

  /// Server member-search state; without onMemberSearch the picker filters locally.
  final bool membersLoading;

  /// An authoritative roster/permission invalidation, never an ordinary search result.
  final int membersRevision;
  final String? membersError;
  final ValueChanged<String>? onMemberSearch;
  final VoidCallback? onMembersRetry;

  /// The host's validation errors for the open action form.
  final List<FlarePluginFormError> formErrors;
  final Map<String, FlarePluginFileState> fileStates;
  final ValueChanged<FlarePluginFileAction>? onFileAction;

  /// Location inputs: the host's fix, a running locate or a failure, by input
  /// id ([FlarePluginForm.locationStates]).
  final Map<String, FlarePluginLocationState> locationStates;

  /// A location input's locate or clear key: the host runs the page's
  /// locationOnce action into the input ([FlarePluginForm.onLocationAction]).
  final ValueChanged<FlarePluginLocationAction>? onLocationAction;

  /// What the host has for each protected media item, by item id: the read's
  /// address (the server's https grant address), a running read or a failure.
  final Map<String, FlarePluginProtectedMediaState> protectedMedia;

  /// A protected media read (with its reason when the block asks one): the
  /// host runs and audits it, then fills [protectedMedia] with
  /// [flarePluginProtectedMediaUrl] of the result.
  final ValueChanged<FlarePluginProtectedMediaRead>? onProtectedMediaRead;

  /// The host's settle signal: incremented once per finished action, after
  /// that result's [error] / [formErrors] are set. Every change settles the
  /// optimistic choice and a submitted form (spec rules.settle).
  final int settleToken;
  final FlarePluginActionCallback? onAction;

  /// "See all" of an entries block, and the card's view details key: shown
  /// under the action keys when the view has a detail no entries block offers
  /// (spec rules.detailKey). Without it the card offers no view details key.
  final VoidCallback? onOpenDetail;

  /// Image blocks: turns the block's asset path or private file id into what
  /// the host fetched. Without it an image block keeps its frame and says the
  /// image is unavailable.
  final FlarePluginImageResolver? resolveImage;

  /// An expired QR code with a refresh query asks the host for a fresh one:
  /// the host runs the query and passes back a view. Without it no refresh
  /// key is drawn.
  final ValueChanged<FlarePluginQrRefresh>? onQrRefresh;

  /// [FlarePluginUnavailableReason.upgradeRequired]: the engine's
  /// update.plugin_upgrade_status for the view's minBuild.
  final FlarePluginUpgradeStatus? upgradeStatus;

  /// [FlarePluginUnavailableReason.upgradeRequired]: opens the update flow;
  /// without it the notice has no update key.
  final VoidCallback? onUpdate;

  /// The update flow is opening.
  final bool upgradeBusy;

  /// The view details key (a test hook).
  static const Key detailKey = ValueKey('flare-plugin-detail-key');

  /// The ⋯ key of the card's menu actions (a test hook).
  static const Key menuKey = ValueKey('flare-plugin-menu-key');

  /// The reason line of an unavailable view or a read-only copy.
  static const Key reasonKey = ValueKey('flare-plugin-reason');

  /// The list item of the row [key] in a rows block (a test hook).
  static Key rowKey(String key) => ValueKey('flare-plugin-row:$key');

  /// The key of [actionId] on the row [key] (a test hook).
  static Key rowActionKey(String key, String actionId) =>
      ValueKey('flare-plugin-row-action:$key:$actionId');

  /// The empty text of a rows block without rows.
  static const Key rowsEmptyKey = ValueKey('flare-plugin-rows-empty');

  /// The clear-filter key of an empty filtered list (§5.8).
  static const Key clearFiltersKey = ValueKey('flare-plugin-clear-filters');

  @override
  State<FlarePluginView> createState() => FlarePluginViewState();
}

class _Pending {
  const _Pending(this.block, this.actionId, this.selection);
  final int block;
  final String actionId;
  final List<int> selection;
}

class _FormState {
  const _FormState({this.busy = false, this.errors = const [], this.error});
  final bool busy;
  final List<FlarePluginFormError> errors;
  final String? error;
}

/// The view's state: [runAction] runs a top-level action the host page draws
/// itself (a records header key, a phone task's pinned bar) through the same
/// confirm and form flow as the view's own keys.
class FlarePluginViewState extends State<FlarePluginView> {
  final Map<String, FlarePluginUser?> _users = {};

  /// A section's fold the reader chose, by its index in the flat blocks.
  final Map<int, bool> _folded = {};
  final Map<int, List<int>> _drafts = {};
  _Pending? _pending;

  /// The row whose action was run last: its key spins while that action is
  /// in flight.
  String? _rowInFlight;

  FlarePluginAction? _formAction;
  // What the action carried when its form opened (a choices selection and its
  // optimistic mark): the form adds its values to it.
  FlarePluginActionPayload _formCarry = const FlarePluginActionPayload();
  VoidCallback? _formBefore;
  bool _formSubmitted = false;
  BuildContext? _sheetContext;
  final ValueNotifier<_FormState> _form = ValueNotifier(const _FormState());
  final ValueNotifier<bool> _formBusy = ValueNotifier(false);
  String? _inlineSubmitted;
  int _inlineRevision = 0;

  // The forms on this view: a page action whose native target writes into
  // one of their inputs runs through it. The inline form's key changes with
  // its action and revision, like the value key it replaced.
  GlobalKey<FlarePluginFormState>? _inlineFormKey;
  String _inlineFormKeyId = '';
  GlobalKey<FlarePluginFormState>? _sheetFormKey;
  GlobalKey<FlarePluginFormState> _inlineKey(String id) {
    if (_inlineFormKey == null || _inlineFormKeyId != id) {
      _inlineFormKeyId = id;
      _inlineFormKey = GlobalKey<FlarePluginFormState>(
        debugLabel: 'flare-plugin-inline-form:$id',
      );
    }
    return _inlineFormKey!;
  }

  bool get _locked =>
      widget.busy || widget.busyActionId != null || _inlineSubmitted != null;

  /// Every action key waits: locked, offline or no host.
  bool get _keysOff => _locked || widget.offline || widget.onAction == null;

  /// Runs the top-level action [id] (a key the page draws); a danger one
  /// always asks first.
  void runAction(String id) {
    final action = flarePluginTopLevelActions(
      widget.view,
      embedded: true,
    ).where((a) => a.id == id).firstOrNull;
    if (action == null) return;
    // The page's own form submits through its inline form's checks.
    if (action.id == _inlineAction?.id) {
      _inlineFormKey?.currentState?.submit();
      return;
    }
    _run(
      action,
      const FlarePluginActionPayload(),
      confirmDanger: action.style == FlarePluginActionStyle.danger,
    );
  }

  FlarePluginAction? get _inlineAction => flarePluginInlineFormAction(
    widget.view,
    widget.inlineFormActionId,
    interactive: widget.onAction != null,
  );

  @override
  void initState() {
    super.initState();
    _requestUsers();
  }

  @override
  void didUpdateWidget(FlarePluginView old) {
    super.didUpdateWidget(old);
    // Answers are kept per id: hosts pass resolvers as closures built in
    // build, so a new function is not a new directory.
    if (old.view != widget.view) {
      _pending = null;
      _drafts.clear();
    }
    final previousInline = flarePluginInlineFormAction(
      old.view,
      old.inlineFormActionId,
      interactive: old.onAction != null,
    );
    if (previousInline?.id != _inlineAction?.id) {
      _inlineSubmitted = null;
      _inlineRevision++;
    }
    final error = widget.error;
    if (error != null && error.isNotEmpty && error != old.error) _revert();
    // The fallback: busyActionId leaving the action.
    final before = old.busyActionId;
    if (before != null && widget.busyActionId != before) _settle(before);
    // The explicit signal: every change of the token (a busyActionId set and
    // cleared within one frame never shows a change).
    if (widget.settleToken != old.settleToken) _settle(null);
    // The open form's sheet is another route: update it after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncForm();
    });
    _requestUsers();
  }

  @override
  void dispose() {
    _form.dispose();
    _formBusy.dispose();
    super.dispose();
  }

  // ── users ──────────────────────────────────────────────────────────────
  void _requestUsers() {
    final resolve = widget.resolveUser;
    if (resolve == null) return;
    for (final id in _userIds()) {
      if (_users.containsKey(id)) continue;
      _users[id] = null;
      try {
        final answer = resolve(id);
        if (answer is Future<FlarePluginUser?>) {
          answer.then((user) {
            if (user != null && mounted) setState(() => _users[id] = user);
          }, onError: (_) {});
        } else if (answer != null) {
          _users[id] = answer;
        }
      } catch (_) {
        // The fallback stands.
      }
    }
  }

  // ── vocabulary 2: sections and QR refresh ──────────────────────────────
  /// Whether the section at [index] of [flat] is folded: the reader's choice,
  /// else what the plugin declared; a section without a label never is.
  bool _sectionCollapsed(
    List<({FlarePluginBlock block, int? section})> flat,
    int index,
  ) {
    final block = flat[index].block;
    if (block is! FlarePluginSectionBlock || (block.label ?? '').isEmpty) {
      return false;
    }
    return _folded[index] ?? block.collapsed;
  }

  void _refreshQr(FlarePluginQrBlock block) {
    final operation = block.refreshOperation;
    if (_locked || operation == null) return;
    widget.onQrRefresh?.call((
      operation: operation,
      valuePath: block.valuePath,
      expiresAtPath: block.expiresAtPath,
    ));
  }

  // ── choices ────────────────────────────────────────────────────────────
  void _pick(FlarePluginChoicesBlock block, int index, int option) {
    if (!_interactive(block, index)) return;
    if (flarePluginChoiceCapped(block, _draft(block, index), option)) return;
    if (block.multiple) {
      final draft = {...(_drafts[index] ?? _viewSelection(block))};
      if (!draft.remove(option)) draft.add(option);
      setState(() => _drafts[index] = draft.toList()..sort());
      return;
    }
    final current = _viewSelection(block);
    if (current.length == 1 && current.first == option) return;
    _submitChoices(block, index, [option]);
  }

  void _submitChoices(
    FlarePluginChoicesBlock block,
    int index,
    List<int> selection,
  ) {
    final action = block.action;
    if (action == null) return;
    final sorted = List<int>.of(selection)..sort();
    _run(
      action,
      FlarePluginActionPayload(selection: sorted),
      before: () =>
          setState(() => _pending = _Pending(index, action.id, sorted)),
    );
  }

  void _runRow(FlarePluginAction action, FlarePluginRow row, Object? input) =>
      _run(
        action,
        FlarePluginActionPayload(row: (key: row.key, input: input)),
        before: () => setState(() => _rowInFlight = row.key),
      );

  void _revert() {
    final pending = _pending;
    if (pending == null) return;
    _drafts.remove(pending.block);
    _pending = null;
  }

  /// The host finished an action ([actionId] when the fallback knows which):
  /// an optimistic choice reverts when the result carries an error or form
  /// errors and otherwise stays until the new view; a submitted form closes
  /// unless it came back with errors. Settling twice is the same as once.
  void _settle(String? actionId) {
    final failed =
        (widget.error ?? '').isNotEmpty || widget.formErrors.isNotEmpty;
    if (_inlineSubmitted != null &&
        (actionId == null || actionId == _inlineSubmitted)) {
      _inlineSubmitted = null;
      if (!failed) _inlineRevision++;
    }
    final pending = _pending;
    if (failed &&
        pending != null &&
        (actionId == null || pending.actionId == actionId)) {
      _revert();
    }
    final form = _formAction;
    if (form != null &&
        _formSubmitted &&
        !failed &&
        (actionId == null || form.id == actionId)) {
      _closeForm();
    }
  }

  // ── actions, confirmation and forms ───────────────────────────────────
  Future<void> _run(
    FlarePluginAction action,
    FlarePluginActionPayload payload, {
    VoidCallback? before,
    bool confirmDanger = false,
  }) async {
    if (_locked || widget.offline || widget.onAction == null) return;
    // A native target writing `into` an input of a form on this view runs
    // through that input's own key, so the host's answer is written into the
    // form's current scope (no earlier touch of the input needed).
    final target = action.target;
    if (payload.row == null &&
        target?.kind == 'native' &&
        target?.into != null &&
        ((_inlineFormKey?.currentState?.nativeInto(target) ?? false) ||
            (_sheetFormKey?.currentState?.nativeInto(target) ?? false))) {
      return;
    }
    // The input belongs to another action's form that is not open (a page's
    // capture keys beside its submit): open that form and run the target
    // through the input's key there, so the answer lands in the form.
    final holder = payload.row == null && _formAction == null
        ? _nativeIntoHolder(target, action.id)
        : null;
    if (holder != null) {
      _openForm(holder, const FlarePluginActionPayload(), before);
      _runInOpenedForm(target!, holder.id, 30);
      return;
    }
    final confirm = (action.confirm?.isNotEmpty ?? false)
        ? action.confirm
        // R2: a page's danger action always goes through DangerConfirm.
        : confirmDanger
        ? ''
        : null;
    if (confirm != null) {
      widget.onInteractionChanged?.call(true);
      final ok = await FlareDangerConfirm.show(
        context,
        title: action.label,
        description: confirm,
        confirmText: action.label,
      );
      widget.onInteractionChanged?.call(false);
      if (!ok || !mounted) return;
    }
    if (action.form.isNotEmpty) {
      _openForm(action, payload, before);
      return;
    }
    before?.call();
    widget.onAction?.call(action.id, payload);
  }

  /// Another action of this view, asking no confirmation, whose form holds
  /// the input [target] writes into (and the host has that input's key).
  FlarePluginAction? _nativeIntoHolder(
    FlarePluginActionTarget? target,
    String excluding,
  ) {
    if (target?.kind != 'native' || target?.into == null) return null;
    return widget.view.actions
        .where(
          (other) =>
              other.id != excluding &&
              (other.confirm == null || other.confirm!.isEmpty) &&
              _formInputs(other).any((input) {
                switch (flarePluginNativeIntoKey(target, input)) {
                  case 'file':
                    return widget.onFileAction != null;
                  case 'location':
                    return widget.onLocationAction != null;
                  default:
                    return false;
                }
              }),
        )
        .firstOrNull;
  }

  /// Runs [target] through the form opened for it once the form is built; a
  /// form closed (or another opened) meanwhile drops it.
  void _runInOpenedForm(
    FlarePluginActionTarget target,
    String formActionId,
    int frames,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _formAction?.id != formActionId) return;
      final form = _sheetFormKey?.currentState;
      if (form != null) {
        form.nativeInto(target);
      } else if (frames > 0) {
        _runInOpenedForm(target, formActionId, frames - 1);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// The inputs [action]'s form draws: block-bound ones are the block's
  /// (R6.1).
  List<FlarePluginInput> _formInputs(FlarePluginAction action) =>
      flarePluginFormFields(widget.view, action);

  void _submitFormValues(
    FlarePluginAction action,
    Map<String, Object?> values, {
    FlarePluginActionPayload carry = const FlarePluginActionPayload(),
    VoidCallback? before,
    bool inline = false,
  }) {
    if (!mounted ||
        _locked ||
        widget.onAction == null ||
        !widget.view.available ||
        flarePluginReadOnly(widget.view))
      return;
    if (inline && _inlineAction?.id != action.id) return;
    if (inline) setState(() => _inlineSubmitted = action.id);
    before?.call();
    widget.onAction!(
      action.id,
      FlarePluginActionPayload(
        selection: carry.selection,
        row: carry.row,
        formValues: values,
      ),
    );
  }

  void _syncForm() {
    final action = _formAction;
    final busy =
        widget.busy || (action != null && widget.busyActionId == action.id);
    _formBusy.value = busy;
    _form.value = _FormState(
      busy: busy,
      errors: _formSubmitted ? widget.formErrors : const [],
      error: _formSubmitted ? widget.error : null,
    );
  }

  void _openForm(
    FlarePluginAction action,
    FlarePluginActionPayload carry,
    VoidCallback? before,
  ) {
    widget.onInteractionChanged?.call(true);
    _formAction = action;
    _formCarry = carry;
    _formBefore = before;
    _formSubmitted = false;
    _syncForm();
    final inputs = _formInputs(action);
    _sheetFormKey = GlobalKey<FlarePluginFormState>();
    Widget form(BuildContext sheetContext) {
      _sheetContext = sheetContext;
      return ValueListenableBuilder<_FormState>(
        valueListenable: _form,
        builder: (context, state, _) => FlarePluginForm(
          key: _sheetFormKey,
          fileStates: widget.fileStates,
          onFileAction: widget.onFileAction,
          locationStates: widget.locationStates,
          onLocationAction: widget.onLocationAction,
          inputs: inputs,
          errors: state.errors,
          busy: state.busy,
          error: state.error,
          members: widget.members,
          membersLoading: widget.membersLoading,
          membersRevision: widget.membersRevision,
          membersError: widget.membersError,
          onMemberSearch: widget.onMemberSearch,
          onMembersRetry: widget.onMembersRetry,
          onSubmit: (values) {
            if (!mounted || _locked) return;
            _formSubmitted = true;
            _syncForm();
            // Every platform sends the carried selection with the values.
            _submitFormValues(
              action,
              values,
              carry: _formCarry,
              before: _formBefore,
            );
          },
          onCancel: () => Navigator.of(sheetContext).maybePop(),
        ),
      );
    }

    // R6: ≤ 4 plain fields on a sheet (a dialog off phones); more, or a
    // file, document, image or members input, as a page of its own.
    final Future<void> shown =
        flarePluginFormPlacement([
              for (final input in inputs) input.kind,
            ], inline: false) ==
            FlarePluginFormPlacement.page
        ? Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (routeContext) => ValueListenableBuilder<bool>(
                valueListenable: _formBusy,
                builder: (context, busy, child) =>
                    PopScope(canPop: !busy, child: child!),
                child: FlareScreen(
                  key: const ValueKey('flare-plugin-form-page'),
                  title: action.label,
                  onBack: () => Navigator.of(routeContext).maybePop(),
                  scroll: false,
                  surface: FlareScreenSurface.surface,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: FlareSizes.componentFormColumnWidth,
                      ),
                      child: Builder(builder: form),
                    ),
                  ),
                ),
              ),
            ),
          )
        : FlareBottomSheet.show<void>(
            context,
            title: action.label,
            busy: _formBusy,
            builder: form,
          );
    shown.whenComplete(() {
      widget.onInteractionChanged?.call(false);
      _sheetContext = null;
      if (_formAction == action) {
        _formAction = null;
        _formCarry = const FlarePluginActionPayload();
        _formBefore = null;
        _formSubmitted = false;
      }
    });
  }

  void _closeForm() {
    final sheet = _sheetContext;
    _formAction = null;
    _formCarry = const FlarePluginActionPayload();
    _formBefore = null;
    _formSubmitted = false;
    if (sheet != null && sheet.mounted) {
      final route = ModalRoute.of(sheet);
      final navigator = Navigator.of(sheet);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A successful action may already have pushed its next page. Remove
        // this form's route specifically instead of popping that new page.
        if (navigator.mounted && route != null && route.isActive) {
          navigator.removeRoute(route);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (flareHasResolvedPresentation(widget.view)) {
      return FlareResolvedPresentation(
        view: widget.view,
        fileStates: widget.fileStates,
        onFileAction: widget.onFileAction,
        busy: _locked,
        onRequest: (id) {
          final action = widget.view.actions
              .where((a) => a.id == id)
              .firstOrNull;
          if (action != null) _run(action, const FlarePluginActionPayload());
        },
      );
    }
    final colors = FlareColors.of(context);
    final view = widget.view;
    final children = <Widget>[];
    // The children that open a section (R1: 24 above them on a page).
    final sectionStarts = <int>{};
    final strings = FlareStrings.of(context);
    final reason = flarePluginReasonLine(
      view,
      strings,
      displayName: widget.displayName,
    );
    // A read-only copy runs nothing, even if a copy still carried actions.
    final readOnly = flarePluginReadOnly(view);
    final inlineAction = _inlineAction;
    final hasInlineFormCopy =
        (widget.inlineFormTitle?.trim().isNotEmpty ?? false) ||
        (widget.inlineFormDescription?.trim().isNotEmpty ?? false);
    final interactive = view.available && !readOnly;
    final roles =
        widget.embedded && widget.actionLayout == FlarePluginActionLayout.roles;
    // A card (R2.4) and a plugin page (R2) place their actions by role; the
    // account layout's embedded projections keep their own layouts.
    final places = !interactive || (widget.embedded && !roles)
        ? null
        : flarePluginActionPlaces(
            view,
            embedded: widget.embedded,
            inlineFormActionId: inlineAction?.id,
            archetype: widget.archetype,
          );
    final menuActions = !interactive
        ? const <FlarePluginAction>[]
        : places != null && !widget.embedded
        ? places.menu
        : view.menuActions;
    final keys = !interactive || roles
        ? <FlarePluginAction>[]
        : places != null
        ? places.footer
        : [
            for (final action in [
              ...view.actions,
              if (widget.embedded) ...menuActions,
            ])
              if (action.id != inlineAction?.id) action,
          ];
    final result = widget.embedded && view.available
        ? flarePluginResultOf(view)
        : null;
    final statusCard =
        widget.embedded &&
        view.available &&
        result == null &&
        flarePluginShowsStatusCard(view);
    final openDetail = widget.onOpenDetail;
    final detail =
        openDetail != null &&
            !readOnly &&
            flarePluginShowsDetailKey(view, embedded: widget.embedded)
        ? FlareButton(
            key: FlarePluginView.detailKey,
            label: strings.pluginViewDetail,
            variant: FlareButtonVariant.quiet,
            size: FlareControlSize.sm,
            appearance: FlareButtonAppearance.text,
            disabled: _locked,
            onPressed: openDetail,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(strings.pluginViewDetail),
                const SizedBox(width: FlareSizes.spacing3xs),
                const FlareIcon('chevron-right', size: FlareSizes.iconSizeSm),
              ],
            ),
          )
        : null;
    if (!widget.embedded) {
      children.add(
        _TitleRow(
          title: view.title,
          icon: widget.icon,
          detail: keys.isEmpty ? detail : null,
          menu: menuActions.isEmpty
              ? null
              : Builder(
                  builder: (context) => FlareIconButton(
                    key: FlarePluginView.menuKey,
                    icon: 'more',
                    semanticLabel: strings.pluginViewMore,
                    size: FlareControlSize.sm,
                    disabled: _keysOff,
                    onPressed: () => _openMenu(context, menuActions),
                  ),
                ),
        ),
      );
    } else if (!view.available && view.title.isNotEmpty) {
      // No title row: an unavailable view still says what it was.
      children.add(
        Text(
          view.title,
          key: const ValueKey('flare-plugin-unavailable-title'),
          style: TextStyle(
            fontSize: FlareSizes.fontSizeMd,
            color: colors.textSecondary,
          ),
        ),
      );
    }
    if (!view.available &&
        view.unavailableReason ==
            FlarePluginUnavailableReason.upgradeRequired) {
      // A contribution this build cannot draw: the line and, when a newer
      // build is offered, the update key.
      children.add(
        FlarePluginUpgradeNotice(
          status: widget.upgradeStatus,
          onUpdate: widget.onUpdate,
          busy: widget.upgradeBusy,
        ),
      );
    } else if (!view.available && reason != null) {
      children.add(_reasonLine(colors, reason, secondary: true));
    }
    if (view.available) {
      final flat = flarePluginFlatBlocks(view.blocks);
      // §6.1 status card: the toned field, the first text or note, the
      // steps and the first primary are drawn by the card, banners never.
      final cardField = statusCard
          ? (view.fields.where((f) => f.tone != null).firstOrNull ??
                view.fields.firstOrNull)
          : null;
      final cardText = statusCard
          ? flat.indexWhere(
              (e) =>
                  e.block is FlarePluginTextBlock ||
                  e.block is FlarePluginNoteBlock,
            )
          : -1;
      final cardSteps = statusCard
          ? flat.indexWhere((e) => e.block is FlarePluginStepsBlock)
          : -1;
      final cardPrimary = statusCard && interactive
          ? flarePluginTopLevelActions(view, embedded: true)
                .where((a) => a.style == FlarePluginActionStyle.primary)
                .firstOrNull
          : null;
      bool drawn(FlarePluginAction action) => action.id != cardPrimary?.id;
      // Overview: the quick keys close the card that holds the hero or stats.
      // R2.1: inside the overview card — the first hero takes them as its
      // footer; without a hero they close the stats' section.
      final heroAt = places?.archetype == FlarePluginPageArchetype.overview
          ? flat.indexWhere((e) => e.block is FlarePluginHeroBlock)
          : -1;
      final quickAt = heroAt >= 0
          ? -2
          : places?.archetype == FlarePluginPageArchetype.overview
          ? () {
              final at = flat.indexWhere(
                (e) =>
                    e.block is FlarePluginHeroBlock ||
                    e.block is FlarePluginStatsBlock,
              );
              final section = flat[at].section;
              return section == null
                  ? at
                  : flat.lastIndexWhere((e) => e.section == section);
            }()
          : -1;
      if (result != null) {
        final top = interactive
            ? flarePluginTopLevelActions(view, embedded: true)
            : const <FlarePluginAction>[];
        children.add(
          FlareResultView(
            key: const ValueKey('flare-plugin-result'),
            title: flarePluginStatusText(
              result.title,
              unmapped: result.unmapped,
              strings: strings,
              where: 'result',
            ),
            tone: result.unmapped ? FlarePluginTone.neutral : result.tone,
            amount: result.amount == null
                ? null
                : flarePluginFormatText(result.amount!, result.format, strings),
            description: result.description,
            details: view.fields,
            busy: _locked,
            // A phone page pins the done key itself (R7).
            onDone: widget.pinBar ? null : widget.onDone,
            secondaryLabel: top.firstOrNull?.label,
            onSecondary: top.isEmpty || _keysOff
                ? null
                : () => _run(top.first, const FlarePluginActionPayload()),
            actions: [
              for (final action in top.skip(1))
                _key(
                  action,
                  variant: FlareButtonVariant.secondary,
                  block: true,
                ),
            ],
          ),
        );
      } else if (statusCard) {
        // §6.1: a banner with a key (the journal's 处理) is not what the card
        // replaces; it leads, above the card.
        for (final entry in flat) {
          if (entry.block case final FlarePluginBannerBlock banner
              when banner.action != null) {
            children.add(
              FlarePluginBannerView(
                block: banner,
                busy: _locked,
                onAction: readOnly || widget.onAction == null
                    ? null
                    : (action) =>
                          _run(action, const FlarePluginActionPayload()),
              ),
            );
          }
        }
        children.add(
          _StatusCard(
            field: cardField,
            description: switch (cardText < 0 ? null : flat[cardText].block) {
              FlarePluginTextBlock(:final text) => text,
              FlarePluginNoteBlock(:final text) => text,
              _ => null,
            },
            steps: cardSteps < 0
                ? null
                : flat[cardSteps].block as FlarePluginStepsBlock,
            primary: cardPrimary == null
                ? null
                : _key(cardPrimary, block: true, size: FlareControlSize.lg),
            caption: cardPrimary != null && widget.offline
                ? strings.pluginViewAvailableOnline
                : null,
          ),
        );
        final rest = [
          for (final field in view.fields)
            if (!identical(field, cardField)) field,
        ];
        if (rest.isNotEmpty) children.add(_FieldsList(fields: rest));
      } else if (view.fields.isNotEmpty) {
        children.add(_FieldsList(fields: view.fields));
      }
      for (var i = 0; i < flat.length; i += 1) {
        final (:block, :section) = flat[i];
        // The children of a folded section are not drawn.
        if (section != null && _sectionCollapsed(flat, section)) continue;
        // What the result view or the status card already drew.
        if (block is FlarePluginResultBlock) continue;
        if (statusCard &&
            (i == cardText ||
                i == cardSteps ||
                block is FlarePluginBannerBlock)) {
          continue;
        }
        if (block is FlarePluginSectionBlock)
          sectionStarts.add(children.length);
        children.add(
          KeyedSubtree(
            key: ValueKey('flare-plugin-block-$i'),
            child: switch (block) {
              FlarePluginTextBlock() => _TextBlock(block: block),
              FlarePluginFieldsBlock() => _FieldsList(fields: block.fields),
              FlarePluginChoicesBlock() => _ChoicesBlock(
                block: block,
                selected: _shown(block, i),
                interactive: _interactive(block, i),
                capped: _capped(block, i),
                submitEnabled: _submitEnabled(block, i),
                submitLoading:
                    block.action != null &&
                    widget.busyActionId == block.action!.id,
                onPick: (option) => _pick(block, i, option),
                onSubmit: () =>
                    _submitChoices(block, i, _drafts[i] ?? const []),
              ),
              FlarePluginEntriesBlock() => _EntriesBlock(
                block: block,
                userOf: _userOf,
                viewerId: widget.viewerId,
                onSeeAll: widget.onOpenDetail,
              ),
              FlarePluginPeopleBlock() => _PeopleBlock(
                block: block,
                userOf: _userOf,
              ),
              FlarePluginStatusBlock() => _StatusBlock(block: block),
              FlarePluginProgressBlock() => _ProgressBlock(block: block),
              FlarePluginTimeBlock() => _TimeBlock(block: block),
              FlarePluginDividerBlock() => Divider(
                height: 1,
                thickness: 1,
                color: colors.borderSecondary,
              ),
              FlarePluginNoteBlock() => _NoteBlock(
                block: block,
                plain: section != null && block.tone == FlarePluginTone.info,
              ),
              FlarePluginRowsBlock() => _RowsBlock(
                block: block,
                labelRows: widget.labelRows,
                readOnly: readOnly,
                locked: _locked || widget.onAction == null,
                busyActionId: widget.busyActionId,
                rowInFlight: _rowInFlight,
                nameOf: (id) => _userOf(id).name,
                onAction: (action, row, input) => _runRow(action, row, input),
                onClearFilters: widget.onClearFilters,
                // R8: an empty list offers the page's create action.
                // (an overview already has it among its quick keys).
                emptyAction:
                    places?.archetype == FlarePluginPageArchetype.records
                    ? flarePluginTopLevelActions(view, embedded: true)
                          .where(
                            (a) => a.style == FlarePluginActionStyle.primary,
                          )
                          .map((a) => _key(a))
                          .firstOrNull
                    : null,
              ),
              FlarePluginSectionBlock() => FlarePluginSectionHeader(
                block: block,
                collapsed: _sectionCollapsed(flat, i),
                onToggle: () =>
                    setState(() => _folded[i] = !_sectionCollapsed(flat, i)),
              ),
              FlarePluginStatsBlock() => FlarePluginStatsView(block: block),
              FlarePluginChartBlock() => FlarePluginChartView(block: block),
              FlarePluginImageBlock() => FlarePluginImageView(
                block: block,
                resolve: widget.resolveImage,
              ),
              FlarePluginQrBlock() => FlarePluginQrView(
                block: block,
                busy: _locked,
                onRefresh: widget.onQrRefresh == null || readOnly
                    ? null
                    : () => _refreshQr(block),
              ),
              FlarePluginHeroBlock() => FlarePluginHeroView(
                block: block,
                busy: _locked,
                busyActionId: widget.busyActionId,
                footer: i == heroAt
                    ? _quickRow(places!.quick.where(drawn).toList(), strings)
                    : null,
                onAction: readOnly || widget.onAction == null
                    ? null
                    : (action) =>
                          _run(action, const FlarePluginActionPayload()),
              ),
              FlarePluginStepsBlock() => FlarePluginStepsView(block: block),
              FlarePluginBannerBlock() => FlarePluginBannerView(
                block: block,
                busy: _locked,
                onAction: readOnly || widget.onAction == null
                    ? null
                    : (action) =>
                          _run(action, const FlarePluginActionPayload()),
              ),
              FlarePluginTimelineBlock() => FlarePluginTimelineView(
                block: block,
              ),
              FlarePluginProtectedMediaBlock() => FlarePluginProtectedMediaView(
                block: block,
                states: widget.protectedMedia,
                busy: _locked,
                onRead: readOnly ? null : widget.onProtectedMediaRead,
              ),
              FlarePluginResultBlock() => const SizedBox.shrink(),
            },
          ),
        );
        if (i == quickAt) {
          children.add(_quickRow(places!.quick.where(drawn).toList(), strings));
        }
      }
      if (inlineAction != null) {
        children.add(
          Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              // R6 / G-14: the page's form column (560) at the start side;
              // the account flow layout's titled form keeps its 420
              // (spec/account-layout-vectors.json formWidth).
              constraints: BoxConstraints(
                maxWidth: hasInlineFormCopy
                    ? FlareSizes.primaryPaneMaxWidth
                    : FlareSizes.componentFormColumnWidth,
              ),
              child: SizedBox(
                key: const ValueKey('flare-plugin-inline-form-region'),
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.inlineFormTitle case final title?
                        when title.trim().isNotEmpty) ...[
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: FlareSizes.fontSizeXl,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: FlareSizes.spacingSm),
                    ],
                    if (widget.inlineFormDescription case final description?
                        when description.trim().isNotEmpty) ...[
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeSm,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: FlareSizes.spacingMd),
                    ],
                    FlarePluginForm(
                      fileStates: widget.fileStates,
                      onFileAction: widget.onFileAction,
                      locationStates: widget.locationStates,
                      onLocationAction: widget.onLocationAction,
                      key: _inlineKey('${inlineAction.id}:$_inlineRevision'),
                      inputs: _formInputs(inlineAction),
                      embedded: true,
                      pinSubmit: widget.pinBar,
                      submitLabel: inlineAction.label,
                      busy: _locked,
                      errors: widget.formErrors,
                      error: widget.error,
                      members: widget.members,
                      membersLoading: widget.membersLoading,
                      membersRevision: widget.membersRevision,
                      membersError: widget.membersError,
                      onMemberSearch: widget.onMemberSearch,
                      onMembersRetry: widget.onMembersRetry,
                      onSubmit: (values) =>
                          _submitFormValues(inlineAction, values, inline: true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      if (keys.isNotEmpty) {
        children.add(
          DecoratedBox(
            decoration: BoxDecoration(
              border: widget.embedded
                  ? null
                  : Border(top: BorderSide(color: colors.borderSecondary)),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                top: widget.embedded ? 0 : FlareSizes.spacing2xs,
              ),
              // List rows never take the primary's brand colour (R2.1).
              child: widget.actionLayout == FlarePluginActionLayout.list
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [..._listGroups(keys, strings), ?detail],
                    )
                  : widget.actionLayout == FlarePluginActionLayout.quick
                  ? _quickRow(keys, strings)
                  : widget.actionLayout == FlarePluginActionLayout.compact
                  ? Wrap(
                      spacing: FlareSizes.spacingSm,
                      runSpacing: FlareSizes.spacingSm,
                      children: [
                        for (final action in keys)
                          FlareButton(
                            key: ValueKey('flare-plugin-action-${action.id}'),
                            label: action.label,
                            variant: _variantOf(action),
                            size: FlareControlSize.sm,
                            maintainTouchTarget: true,
                            loading: widget.busyActionId == action.id,
                            disabled: _keysOff,
                            onPressed: () =>
                                _run(action, const FlarePluginActionPayload()),
                          ),
                        if (detail != null) detail,
                      ],
                    )
                  : OverflowBar(
                      spacing: FlareSizes.spacingSm,
                      overflowSpacing: FlareSizes.spacingSm,
                      alignment: MainAxisAlignment.spaceBetween,
                      overflowAlignment: OverflowBarAlignment.end,
                      children: [
                        Wrap(
                          spacing: FlareSizes.spacingMd,
                          runSpacing: FlareSizes.spacingSm,
                          children: [
                            for (final action in keys)
                              FlareButton(
                                key: ValueKey(
                                  'flare-plugin-action-${action.id}',
                                ),
                                label: action.label,
                                variant: _variantOf(action),
                                size: FlareControlSize.sm,
                                // A card's footer keys are kit buttons
                                // (R2.4); the text keys stay only for the
                                // embedded inline layout.
                                appearance: widget.embedded
                                    ? FlareButtonAppearance.text
                                    : FlareButtonAppearance.standard,
                                maintainTouchTarget: !widget.embedded,
                                loading: widget.busyActionId == action.id,
                                disabled: _keysOff,
                                onPressed: () => _run(
                                  action,
                                  const FlarePluginActionPayload(),
                                ),
                              ),
                          ],
                        ),
                        if (detail != null) detail,
                      ],
                    ),
            ),
          ),
        );
      }
      if (places != null && roles && result == null) {
        children.addAll(
          _placed(
            places,
            drawn,
            strings,
            quickAt: quickAt,
            inline: inlineAction,
          ),
        );
      }
      if (reason != null) {
        children.add(_reasonLine(colors, reason, secondary: false));
      }
    }
    final error = widget.error;
    if (widget.showError &&
        inlineAction == null &&
        error != null &&
        error.isNotEmpty) {
      children.add(
        FlareStatusBanner(text: error, tone: FlareStatusTone.danger),
      );
    }
    final body = Column(
      crossAxisAlignment:
          widget.actionLayout == FlarePluginActionLayout.compact &&
              inlineAction == null &&
              view.fields.isEmpty &&
              view.blocks.isEmpty
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i += 1) ...[
          // R1: a page's blocks 16 apart, its sections 24; a card keeps 12.
          if (i > 0)
            SizedBox(
              height: !widget.embedded
                  ? FlareSizes.spacingMd
                  : sectionStarts.contains(i)
                  ? FlareSizes.spacing2xl
                  : FlareSizes.spacingLg,
            ),
          children[i],
        ],
      ],
    );
    final content = Semantics(
      container: true,
      label: view.title,
      explicitChildNodes: true,
      child: body,
    );
    if (widget.embedded) return _inset(content);
    // The card width token, never wider than the parent allows (a tight
    // parent is loosened so the card keeps its width). A card kept in a sheet
    // takes the sheet's insets around its shell.
    return _inset(
      Align(
        alignment: AlignmentDirectional.topStart,
        widthFactor: 1,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: FlareSizes.componentRichCardWidth,
          ),
          child: DecoratedBox(
            key: const ValueKey('flare-plugin-card'),
            decoration: BoxDecoration(
              color: colors.bgPrimary,
              borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
              border: Border.all(
                color: colors.borderSecondary.withValues(
                  alpha: colors.borderSecondary.a * 0.6,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(FlareSizes.spacingMd),
              child: SizedBox(
                width: double.infinity,
                child: switch (FlareCardQuote.maybeOf(context)) {
                  final quote? => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      quote,
                      const SizedBox(height: FlareSizes.spacingSm),
                      content,
                    ],
                  ),
                  null => content,
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
