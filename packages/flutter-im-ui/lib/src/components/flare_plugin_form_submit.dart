part of 'flare_plugin_form.dart';

extension _FlarePluginFormSubmit on FlarePluginFormState {
  String? _submitNote(FlareStrings strings) {
    if (widget.offline) return strings.pluginViewAvailableOnline;
    final uploads = _uploads;
    if (_filesPending && uploads.total > 0) {
      return strings.pluginViewUploading
          .replaceAll('{done}', '${uploads.done}')
          .replaceAll('{total}', '${uploads.total}');
    }
    final missing = _photosMissing;
    if (missing == 0) return null;
    return (missing == 1
            ? strings.realnamePhotosNeededOne
            : strings.realnamePhotosNeeded)
        .replaceAll('{count}', '$missing');
  }

  Widget _submitControls(FlareStrings strings, FlareColors colors) {
    final pinned = widget.embedded && widget.pinSubmit;
    final submit = FlareButton(
      key: const ValueKey('flare-plugin-form-submit'),
      label: widget.submitLabel ?? strings.pluginViewSubmit,
      size: pinned ? FlareControlSize.lg : FlareControlSize.md,
      block: pinned,
      loading: widget.busy,
      disabled: _submitDisabled,
      onPressed: _submit,
    );
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.embedded)
          submit
        else
          Row(
            children: [
              Expanded(
                child: FlareButton(
                  key: const ValueKey('flare-plugin-form-cancel'),
                  label: strings.cancel,
                  variant: FlareButtonVariant.secondary,
                  disabled: widget.busy,
                  onPressed: widget.onCancel,
                ),
              ),
              const SizedBox(width: FlareSizes.spacingMd),
              Expanded(child: submit),
            ],
          ),
        if (_submitNote(strings) case final note?)
          Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
            child: Semantics(
              liveRegion: true,
              child: Text(
                note,
                key: const ValueKey('flare-plugin-form-submit-note'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: FlareTextRoles.caption.fontSize,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
    if (!pinned) return controls;
    // R6: a phone page's form keeps room for the pinned bar.
    return OverlayPortal(
      controller: _pinned,
      overlayChildBuilder: (context) => Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: FlarePluginPinnedBar(child: controls),
      ),
      child: SizedBox(
        height:
            FlareSizes.controlHeightLg +
            FlareSizes.spacingMd * 2 +
            FlareSizes.spacingXl +
            MediaQuery.paddingOf(context).bottom,
      ),
    );
  }
}
