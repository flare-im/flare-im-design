part of 'flare_plugin_view.dart';

/// A form opened above the view follows its host across route rebuilds.
extension _FlarePluginViewFormSheet on FlarePluginViewState {
  Future<bool> _confirmAction(FlarePluginAction action, String confirm) async {
    final scope = FlarePluginActionScope.of(context);
    final reason = _confirmBlock = ValueNotifier<String?>(null);
    try {
      final confirmed = await FlareDangerConfirm.show(
        context,
        scope: scope,
        title: action.label,
        description: confirm,
        confirmText: action.label,
        blockedReason: reason,
      );
      return confirmed && scope?.revoked != true;
    } finally {
      _confirmBlock = null;
      reason.dispose();
    }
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
    final scope = FlarePluginActionScope.of(context);
    _formAction = action;
    _formCarry = carry;
    _formBefore = before;
    _formSubmitted = false;
    _syncForm();
    final inputs = _formInputs(action);
    final edit = widget.editText;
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
          editText: edit != null && edit.actionId == action.id
              ? (inputId: edit.inputId, value: edit.value)
              : null,
          errors: state.errors,
          busy: state.busy,
          offline: widget.offline,
          error: state.error,
          members: widget.members,
          membersLoading: widget.membersLoading,
          membersRevision: widget.membersRevision,
          membersError: widget.membersError,
          onMemberSearch: widget.onMemberSearch,
          onMembersRetry: widget.onMembersRetry,
          onSubmit: (values) {
            if (!mounted || scope?.revoked == true || _keysOff) return;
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
              builder: (routeContext) {
                final page = ValueListenableBuilder<bool>(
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
                );
                return scope?.guard(routeContext, page) ?? page;
              },
            ),
          )
        : FlareBottomSheet.show<void>(
            context,
            scope: scope,
            title: action.label,
            busy: _formBusy,
            builder: form,
          );
    shown.whenComplete(() {
      if (!mounted) return;
      if (scope?.revoked != true) widget.onInteractionChanged?.call(false);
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
}
