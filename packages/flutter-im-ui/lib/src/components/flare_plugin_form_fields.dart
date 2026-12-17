part of 'flare_plugin_form.dart';

extension _FlarePluginFormFields on FlarePluginFormState {
  void _clearDisabledToggles() {
    for (final id in widget.disabledToggles.keys) {
      if (_draft[id] == true) _draft[id] = false;
    }
  }

  bool get _unchangedText {
    final edit = widget.editText;
    if (edit == null) return false;
    final value = '${_draft[edit.inputId] ?? ''}'.trim();
    return value.isEmpty || value == edit.value.trim();
  }

  ({int index, FlarePluginFormIssue issue})? _optionError(
    FlarePluginInput input,
  ) => widget.distinctOptions && input.kind == FlarePluginInputKind.options
      ? flarePluginOptionError(input, _draft[input.id])
      : null;

  bool get _memberSearchBlocked =>
      widget.offline && widget.onMemberSearch != null;

  Future<void> _pickMembers(FlarePluginInput input) async {
    // fill: the picker takes the sheet's height and brings its own header, so
    // the sheet's title is its accessible name only.
    if (widget.busy || _memberSearchBlocked) return;
    // Closing the sheet would hand focus back to a typed field and raise the
    // touch keyboard again.
    FocusManager.instance.primaryFocus?.unfocus();
    final revision = widget.membersRevision;
    widget.onMemberSearch?.call('');
    final picked = await FlareBottomSheet.show<List<FlareContactPickerEntry>>(
      context,
      title: input.label,
      fill: true,
      listenable: _memberRevision,
      builder: (sheetContext) {
        _memberRoute = ModalRoute.of(sheetContext);
        _memberNavigator = Navigator.of(sheetContext);
        return FlareContactPicker(
          groups: [
            FlareContactPickerGroup(
              id: 'members',
              label: input.label,
              entries: [
                for (final m in widget.members)
                  FlareContactPickerEntry(
                    userId: m.userId,
                    name: m.name,
                    avatarUrl: m.avatarUrl,
                  ),
              ],
            ),
          ],
          multiple: flarePluginMaxItems(input) != 1,
          title: input.label,
          loading: widget.membersLoading,
          error: widget.membersError,
          // Keep server search mode so selections from earlier queries survive.
          searchable: !_memberSearchBlocked,
          onSearch: widget.onMemberSearch == null
              ? null
              : (query) {
                  if (mounted && !widget.offline)
                    widget.onMemberSearch?.call(query);
                },
          onRetry: widget.offline ? null : widget.onMembersRetry,
          onSelect: (chosen) {
            if (!mounted ||
                revision != widget.membersRevision ||
                widget.busy ||
                widget.membersLoading ||
                (widget.membersError?.isNotEmpty ?? false))
              return;
            Navigator.of(sheetContext).pop(chosen);
          },
          onCancel: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
    _memberRoute = null;
    _memberNavigator = null;
    if (picked == null ||
        !mounted ||
        revision != widget.membersRevision ||
        widget.membersLoading ||
        (widget.membersError?.isNotEmpty ?? false))
      return;
    final current = widget.members.map((member) => member.userId).toSet();
    if (widget.onMemberSearch != null) {
      for (final entry in picked) {
        _selectedMembers[entry.userId] = FlarePluginMember(
          userId: entry.userId,
          name: entry.name,
          avatarUrl: entry.avatarUrl,
        );
      }
    }
    for (final member in widget.members.where(
      (member) => picked.any((entry) => entry.userId == member.userId),
    )) {
      _selectedMembers[member.userId] = member;
    }
    _set(input.id, [
      for (final e
          in picked
              .where(
                (entry) =>
                    current.contains(entry.userId) ||
                    (widget.onMemberSearch != null &&
                        _selectedMembers.containsKey(entry.userId)),
              )
              .take(flarePluginMaxItems(input)))
        e.userId,
    ]);
  }

  Widget _optionField(FlarePluginInput input, int index, String? error) {
    final control = FlareInput(
      controller: _rows[input.id]![index],
      semanticLabel: '${input.label} ${index + 1}',
      placeholder: input.placeholder,
      disabled: widget.busy,
      error: error,
      onSubmitted: widget.distinctOptions ? (_) => _submit() : null,
      onChanged: (_) => _set(input.id, _rowTexts(input.id)),
    );
    if (!widget.distinctOptions) return control;
    return FlareFormField(
      key: _anchor((input.id, index)),
      error: error,
      child: control,
    );
  }

  Widget _field(
    FlarePluginInput input,
    FlareStrings strings,
    FlareColors colors,
  ) {
    final error = _errorText(input, strings);
    final blocked = widget.disabledToggles[input.id];
    final disabled = widget.busy || blocked != null;
    final wrongRow = error == null ? null : _optionError(input)?.index;
    // R6 / §12.9: kit Input large (48) on a phone, 40 from the PC breakpoint.
    final size =
        (MediaQuery.maybeSizeOf(context)?.width ?? 0) >=
            FlareSizes.appShellCompactMinWidth
        ? FlareControlSize.md
        : FlareControlSize.lg;
    // R11: Enter in a single-line input submits the form, as its key does.
    void enter(String _) => _submit();
    Widget wrap(Widget child, {bool labelled = true}) => KeyedSubtree(
      key: ValueKey('flare-plugin-input-${input.id}'),
      child: FlareFormField(
        label: labelled ? input.label : null,
        labelColor: colors.textPrimary,
        required: input.required,
        counter: flarePluginCounter(input, _draft[input.id]),
        hint: blocked ?? input.help,
        error: wrongRow == null ? error : null,
        child: child,
      ),
    );
    switch (input.kind) {
      case FlarePluginInputKind.file:
      case FlarePluginInputKind.image:
      case FlarePluginInputKind.document:
        final file = _fileState(input);
        final policy = input.file;
        final max = policy?.maxBytes ?? 0;
        final size = max >= 1048576
            ? '${(max / 1048576).toStringAsFixed(max % 1048576 == 0 ? 0 : 1)} MiB'
            : '${(max / 1024).ceil()} KiB';
        // A document input names the side it takes after its label.
        final side = switch (input.side) {
          FlarePluginDocumentSide.front =>
            ' · ${strings.pluginFormDocumentFront}',
          FlarePluginDocumentSide.back =>
            ' · ${strings.pluginFormDocumentBack}',
          FlarePluginDocumentSide.holding =>
            ' · ${strings.pluginFormDocumentHolding}',
          null => '',
        };
        final hint = policy == null
            ? strings.pluginFileChoose
            : '${policy.accept.map((mime) => mime.split('/').last.toUpperCase()).join(', ')} · ≤ $size';
        return wrap(
          FlareFileUpload(
            title: '${input.label}$side${input.required ? ' *' : ''}',
            pickLabel: switch (input.kind) {
              FlarePluginInputKind.image => strings.pluginFormChooseImage,
              FlarePluginInputKind.document =>
                strings.pluginFormCaptureDocument,
              _ => null,
            },
            icon: input.kind == FlarePluginInputKind.file ? 'file' : 'image',
            state: FlareImageUploadState.values.byName(file.phase.name),
            fileName: file.fileName,
            progress: file.progress,
            statusText:
                file.error ??
                switch (file.phase) {
                  FlarePluginFilePhase.empty => hint,
                  FlarePluginFilePhase.selected => strings.pluginFileSelected,
                  FlarePluginFilePhase.uploading => strings.pluginFileUploading,
                  FlarePluginFilePhase.uploaded => strings.pluginFileUploaded,
                  FlarePluginFilePhase.failed => strings.pluginFileFailed,
                },
            image: input.kind != FlarePluginInputKind.file,
            replaceLabel: strings.pluginFileReplace,
            retryLabel: strings.retry,
            cancelLabel: strings.cancel,
            removeLabel: strings.pluginFileRemove,
            previewLabel: file.preview ? strings.pluginFilePreview : null,
            previewLoading: file.previewLoading,
            disabled:
                disabled ||
                widget.offline ||
                widget.onFileAction == null ||
                policy == null,
            onChoose: () =>
                _fileAction(input, FlarePluginFileActionKind.choose),
            onReplace: () =>
                _fileAction(input, FlarePluginFileActionKind.replace),
            onRetry: () => _fileAction(input, FlarePluginFileActionKind.retry),
            onCancel: () =>
                _fileAction(input, FlarePluginFileActionKind.cancel),
            onRemove: () =>
                _fileAction(input, FlarePluginFileActionKind.remove),
            onPreview: () =>
                _fileAction(input, FlarePluginFileActionKind.preview),
          ),
          labelled: false,
        );
      case FlarePluginInputKind.location:
        final state = widget.locationStates[input.id];
        final fix = FlarePluginLocationValue.of(
          _draft[input.id],
          input.precision,
        );
        final locating = state?.locating == true;
        return KeyedSubtree(
          key: ValueKey('flare-plugin-input-${input.id}'),
          child: FlareFormField(
            label: input.label,
            labelColor: colors.textPrimary,
            required: input.required,
            hint: input.help,
            error: state?.error ?? error,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: FlareSizes.touchTarget,
              ),
              child: Row(
                children: [
                  const FlareIcon('location'),
                  const SizedBox(width: FlareSizes.spacingSm),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: locating
                          ? Text(
                              strings.pluginLocationLocating,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: FlareSizes.fontSizeMd,
                              ),
                            )
                          : fix == null
                          ? Text(
                              strings.pluginLocationEmpty,
                              key: const ValueKey(
                                'flare-plugin-location-empty',
                              ),
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: FlareSizes.fontSizeMd,
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fix.text,
                                  key: const ValueKey(
                                    'flare-plugin-location-place',
                                  ),
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: FlareSizes.fontSizeLg,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${fix.precision == FlarePluginLocationPrecision.fine ? strings.pluginLocationFine : strings.pluginLocationCoarse}'
                                  ' · ${strings.pluginLocationAccuracy.replaceAll('{m}', '${fix.accuracyM}')}',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: FlareSizes.fontSizeSm,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  if (fix != null && !locating)
                    FlareButton(
                      key: const ValueKey('flare-plugin-location-clear'),
                      size: FlareControlSize.sm,
                      variant: FlareButtonVariant.quiet,
                      label: strings.pluginLocationClear,
                      disabled: disabled,
                      onPressed: () => _locationAction(
                        input,
                        FlarePluginLocationActionKind.clear,
                      ),
                    ),
                  const SizedBox(width: FlareSizes.spacingXs),
                  FlareButton(
                    key: const ValueKey('flare-plugin-location-locate'),
                    size: FlareControlSize.sm,
                    variant: FlareButtonVariant.secondary,
                    label: fix == null
                        ? strings.pluginLocationLocate
                        : strings.pluginLocationRelocate,
                    loading: locating,
                    disabled:
                        disabled ||
                        widget.offline ||
                        widget.onLocationAction == null,
                    onPressed: () => _locationAction(
                      input,
                      FlarePluginLocationActionKind.locate,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      case FlarePluginInputKind.password
          when input.maxLength == FlarePinInput.length:
        // §5.10: a 6-digit payment password is six PIN cells; the last digit
        // submits a form that has nothing else to fill.
        // The field's error reads under the cells, which only turn red.
        return wrap(
          FlarePinInput(
            value: '${_draft[input.id] ?? ''}',
            label: input.label,
            error: error != null,
            disabled: disabled,
            onChange: (v) => _set(input.id, v),
            onComplete: (v) {
              _set(input.id, v);
              // §5.10: the sixth digit submits unless a required field after
              // it still waits.
              final after = _visible
                  .skipWhile((other) => other.id != input.id)
                  .skip(1);
              if (!after.any(
                (other) =>
                    other.required &&
                    flarePluginCheckInput(other, _draft[other.id]) != null,
              )) {
                _submit();
              }
            },
          ),
          labelled: false,
        );
      case FlarePluginInputKind.password:
      case FlarePluginInputKind.text:
        return wrap(
          FlareInput(
            controller: _text[input.id],
            secure: input.kind == FlarePluginInputKind.password,
            semanticLabel: input.label,
            placeholder: input.placeholder,
            size: size,
            error: error,
            disabled: disabled,
            onChanged: (v) => _set(input.id, v),
            onSubmitted: enter,
          ),
        );
      case FlarePluginInputKind.money:
        final currency = input.money?.currency;
        final scale = flarePluginMoneyScale(input);
        return wrap(
          Row(
            children: [
              Expanded(
                child: FlareInput(
                  key: ValueKey('flare-plugin-money-${input.id}'),
                  controller: _text[input.id],
                  semanticLabel: input.label,
                  placeholder:
                      input.placeholder ??
                      (scale == 0 ? '0' : '0.${'0' * scale}'),
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: scale > 0,
                  ),
                  size: size,
                  error: error,
                  onSubmitted: enter,
                  disabled: disabled || currency == null,
                  // The locale's decimal separator is kept as "." (spec
                  // moneyInput.typed).
                  onChanged: (v) => _set(
                    input.id,
                    flarePluginMoneyTyped(
                      v,
                      flarePluginDecimalSeparator(
                        Localizations.maybeLocaleOf(context)?.languageCode,
                        Localizations.maybeLocaleOf(context)?.countryCode,
                      ),
                    ),
                  ),
                ),
              ),
              if (currency != null) ...[
                const SizedBox(width: FlareSizes.spacingSm),
                Text(
                  currency,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeLg,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        );
      case FlarePluginInputKind.textarea:
        return wrap(
          FlareTextarea(
            value: '${_draft[input.id] ?? ''}',
            placeholder: input.placeholder,
            semanticLabel: input.label,
            error: error,
            maxRows: 6,
            disabled: disabled,
            onChanged: (v) => _set(input.id, v),
          ),
        );
      case FlarePluginInputKind.number:
        return wrap(
          FlareInput(
            controller: _text[input.id],
            semanticLabel: input.label,
            placeholder: input.placeholder,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            size: size,
            error: error,
            onSubmitted: enter,
            disabled: disabled,
            onChanged: (v) => _set(
              input.id,
              v.trim().isEmpty ? null : num.tryParse(v.trim()),
            ),
          ),
        );
      case FlarePluginInputKind.toggle:
        return wrap(
          Row(
            children: [
              Expanded(
                child: Text(
                  input.label,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeLg,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              FlareSwitch(
                value: _draft[input.id] == true,
                disabled: disabled,
                onChanged: (v) => _set(input.id, v),
              ),
            ],
          ),
          labelled: false,
        );
      case FlarePluginInputKind.select:
        // R6: ≤ 4 choices as cards, more as a select, none as a disabled
        // select that says why.
        final pick = flarePluginSelectControl(input.choices.length);
        final options = [
          for (final c in input.choices)
            FlareSelectOption(value: c.value, label: c.label),
        ];
        if (pick.disabled) {
          return KeyedSubtree(
            key: ValueKey('flare-plugin-input-${input.id}'),
            child: FlareFormField(
              label: input.label,
              labelColor: colors.textPrimary,
              required: input.required,
              hint: strings.pluginViewNoOptionsHelp,
              error: error,
              child: FlareSelect(
                key: ValueKey('flare-plugin-select-empty-${input.id}'),
                options: const [],
                value: '',
                placeholder: strings.pluginViewNoOptions,
                title: input.label,
                size: size,
                disabled: true,
              ),
            ),
          );
        }
        return wrap(
          pick.control == FlarePluginSelectControl.cards
              ? FlareRadioGroup(
                  options: options,
                  value: '${_draft[input.id] ?? ''}',
                  optionLayout: FlareRadioOptionLayout.cards,
                  onSelect: disabled ? null : (v) => _set(input.id, v),
                )
              : FlareSelect(
                  options: options,
                  value: '${_draft[input.id] ?? ''}',
                  placeholder: input.placeholder ?? strings.select,
                  title: input.label,
                  size: size,
                  disabled: disabled,
                  onChanged: (v) => _set(input.id, v),
                ),
        );
      case FlarePluginInputKind.datetime:
        final parts = _dateParts[input.id] ?? (date: '', time: '');
        return wrap(
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FlareDatePicker(
                  value: parts.date,
                  placeholder: strings.selectDate,
                  title: input.label,
                  size: size,
                  disabled: disabled,
                  onChanged: (v) => _setDatePart(input.id, date: v),
                ),
              ),
              const SizedBox(width: FlareSizes.spacingSm),
              Expanded(
                flex: 2,
                child: FlareTimePicker(
                  value: parts.time,
                  placeholder: strings.selectTime,
                  title: input.label,
                  size: size,
                  disabled: disabled,
                  onChanged: (v) => _setDatePart(input.id, time: v),
                ),
              ),
              if (!input.required && (parts.date.isNotEmpty || parts.time.isNotEmpty))
                FlareIconButton(icon:'close',semanticLabel:strings.clear,disabled:disabled,
                  onPressed:()=>_setDatePart(input.id,date:'',time:'')),
            ],
          ),
        );
      case FlarePluginInputKind.options:
        final rows = _rows[input.id]!;
        return wrap(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < rows.length; i += 1)
                Padding(
                  key: ObjectKey(rows[i]),
                  padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
                  child: Row(
                    children: [
                      Expanded(
                        child: _optionField(
                          input,
                          i,
                          i == wrongRow ? error : null,
                        ),
                      ),
                      FlareIconButton(
                        key: ValueKey('flare-plugin-option-remove-$i'),
                        icon: 'close',
                        semanticLabel: strings.removeOption,
                        disabled:
                            disabled ||
                            rows.length <= flarePluginMinRows(input),
                        onPressed: () => _removeRow(input, i),
                      ),
                    ],
                  ),
                ),
              FlareButton(
                key: const ValueKey('flare-plugin-option-add'),
                variant: FlareButtonVariant.text,
                icon: 'add',
                label: strings.addOption,
                disabled: disabled || rows.length >= flarePluginMaxItems(input),
                onPressed: () => _addRow(input),
              ),
            ],
          ),
        );
      case FlarePluginInputKind.members:
        final ids = _draft[input.id] is List
            ? (_draft[input.id] as List).whereType<String>().toList()
            : <String>[];
        final names = [
          for (final id in ids)
            widget.members
                    .where((m) => m.userId == id)
                    .map((m) => m.name)
                    .firstOrNull ??
                _selectedMembers[id]?.name ??
                id,
        ].join('、');
        return wrap(
          Wrap(
            spacing: FlareSizes.spacingSm,
            runSpacing: FlareSizes.spacingXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (names.isNotEmpty)
                Text(
                  names,
                  key: ValueKey('flare-plugin-members-${input.id}'),
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeLg,
                    color: colors.textPrimary,
                  ),
                ),
              FlareButton(
                key: ValueKey('flare-plugin-members-choose-${input.id}'),
                variant: FlareButtonVariant.secondary,
                size: FlareControlSize.sm,
                label: input.placeholder ?? strings.select,
                disabled: disabled || _memberSearchBlocked,
                onPressed: () => _pickMembers(input),
              ),
            ],
          ),
        );
    }
  }

  /// §6.3: document inputs as capture slots, 2 per row on a phone and 3 on
  /// PC; a slot runs the input's own file keys (the host captures).
  // A captured slot draws the photo the host holds in the file state.
  Widget _documentGrid(
    List<FlarePluginInput> inputs,
    FlareStrings strings,
    FlareColors colors,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          (MediaQuery.maybeSizeOf(context)?.width ?? 0) >=
              FlareSizes.appShellCompactMinWidth
          ? 3
          : 2;
      final width =
          (constraints.maxWidth - FlareSizes.spacingMd * (columns - 1)) /
          columns;
      return Wrap(
        spacing: FlareSizes.spacingMd,
        runSpacing: FlareSizes.spacingMd,
        children: [
          for (final input in inputs)
            SizedBox(
              key: _anchor(input.id),
              width: width,
              child: KeyedSubtree(
                key: ValueKey('flare-plugin-input-${input.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    () {
                      final file = _fileState(input);
                      final ready =
                          !widget.busy &&
                          !widget.offline &&
                          widget.onFileAction != null &&
                          input.file != null;
                      return FlareDocumentSlot(
                        label: input.label,
                        side: input.side ?? FlarePluginDocumentSide.front,
                        state: switch (file.phase) {
                          FlarePluginFilePhase.empty =>
                            FlareDocumentSlotState.empty,
                          FlarePluginFilePhase.selected ||
                          FlarePluginFilePhase.uploading =>
                            FlareDocumentSlotState.uploading,
                          FlarePluginFilePhase.uploaded =>
                            FlareDocumentSlotState.captured,
                          FlarePluginFilePhase.failed =>
                            FlareDocumentSlotState.failed,
                        },
                        progress: file.progress,
                        image: file.image == null
                            ? null
                            : MemoryImage(file.image!),
                        disabled: !ready,
                        onCapture: () => _fileAction(
                          input,
                          file.phase == FlarePluginFilePhase.empty
                              ? FlarePluginFileActionKind.choose
                              : FlarePluginFileActionKind.replace,
                        ),
                        onRetry: () =>
                            _fileAction(input, FlarePluginFileActionKind.retry),
                      );
                    }(),
                    if (_errorText(input, strings) case final message?)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: FlareSizes.spacingXs,
                        ),
                        child: Text(
                          message,
                          style: TextStyle(
                            fontSize: FlareTextRoles.caption.fontSize,
                            color: colors.errorText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
