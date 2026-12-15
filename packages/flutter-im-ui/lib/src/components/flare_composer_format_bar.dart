part of 'flare_composer.dart';

// The rich-text format bar over the field: inline styles, blocks, headings and
// inserts.
extension _FlareComposerFormatBar on FlareComposerState {
  Widget _formatControl({
    required String id,
    required String label,
    required Widget glyph,
    required FlareColors colors,
    required bool coarse,
    VoidCallback? onTap,
    String? disabledReason,
    bool active = false,
    double? visualWidth,
    double? layoutWidth,
  }) {
    final visualExtent = coarse ? 36.0 : FlareSizes.controlHeightSm;
    final hitExtent = coarse
        ? FlareSizes.touchTargetMin
        : FlareSizes.controlHeightSm;
    final radius = BorderRadius.circular(FlareSizes.radiusSm);
    final disabled = widget.disabled || disabledReason != null;
    final foreground = disabled
        ? colors.textDisabled
        : active
        ? colors.primaryText
        : colors.textSecondary;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: active,
        enabled: !disabled,
        hint: disabledReason,
        label: label,
        child: SizedBox(
          key: ValueKey('composer-format-$id'),
          width: layoutWidth ?? hitExtent,
          height: hitExtent,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: disabled ? null : onTap,
              borderRadius: radius,
              child: Center(
                child: Ink(
                  width: visualWidth ?? visualExtent,
                  height: visualExtent,
                  decoration: BoxDecoration(
                    color: active ? colors.bgSelected : Colors.transparent,
                    borderRadius: radius,
                  ),
                  child: IconTheme(
                    data: IconThemeData(
                      color: foreground,
                      size: flareControlIconSize(
                        context,
                        desktop: FlareSizes.iconSizeSm,
                      ),
                    ),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: foreground),
                      child: Center(child: glyph),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formatBar(_Metrics m, FlareColors colors) {
    final s = FlareStrings.of(context);
    final coarse =
        FlarePlatform.of(context).capabilities.pointer ==
        FlarePointerKind.coarse;
    final heading = _formatting.blockStyle == RichComposerBlockStyle.heading
        ? _formatting.headingLevel
        : 0;
    final headingLabel = heading == 0
        ? s.composerParagraph
        : '${s.composerHeading} $heading';

    Text textGlyph(
      String value, {
      FontStyle? style,
      TextDecoration? decoration,
      double size = 14,
    }) => Text(
      value,
      style: TextStyle(
        fontSize: size,
        height: 1,
        fontWeight: FontWeight.w700,
        fontStyle: style,
        decoration: decoration,
        decorationThickness: 2,
      ),
    );

    Widget inlineAction(
      String id,
      String label,
      Widget glyph,
      RichComposerInlineStyle style,
    ) => _formatControl(
      id: id,
      label: label,
      glyph: glyph,
      colors: colors,
      coarse: coarse,
      active: _formatting.isInlineActive(style),
      onTap: () =>
          _setState(() => _formatting = _formatting.toggleInline(style)),
    );

    Widget blockAction(
      String id,
      String label,
      Widget glyph,
      RichComposerBlockStyle style,
    ) => _formatControl(
      id: id,
      label: label,
      glyph: glyph,
      colors: colors,
      coarse: coarse,
      active: _formatting.isBlockActive(style),
      onTap: () =>
          _setState(() => _formatting = _formatting.toggleBlock(style)),
    );

    Widget groupDivider(String id) => Container(
      key: ValueKey('composer-format-divider-$id'),
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: FlareSizes.spacingXs),
      color: colors.borderPrimary,
    );

    Widget headingFace({VoidCallback? onTap}) => _formatControl(
      id: 'heading',
      label: headingLabel,
      glyph: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            heading == 0 ? 'P' : 'H$heading',
            style: const TextStyle(
              fontSize: FlareSizes.fontSizeLg,
              height: 1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: FlareSizes.spacing3xs),
          Icon(
            _formatLevelsOpen
                ? Icons.keyboard_arrow_up
                : Icons.keyboard_arrow_down,
            size: 14,
          ),
        ],
      ),
      colors: colors,
      coarse: coarse,
      active: heading > 0,
      onTap: onTap,
      visualWidth: 48,
      layoutWidth: coarse ? 52 : 48,
    );

    final headingControl = coarse
        ? headingFace(
            onTap: () =>
                _setState(() => _formatLevelsOpen = !_formatLevelsOpen),
          )
        : PopupMenuButton<int>(
            enabled: !widget.disabled,
            tooltip: headingLabel,
            position: PopupMenuPosition.over,
            initialValue: heading,
            onSelected: (level) => _setState(
              () => _formatting = _formatting.withHeadingLevel(
                level == 0 ? null : level,
              ),
            ),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 0,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('P'),
                ),
              ),
              for (var level = 1; level <= 6; level++)
                PopupMenuItem(
                  value: level,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('H$level'),
                  ),
                ),
            ],
            child: headingFace(),
          );

    final controls = coarse && _formatLevelsOpen
        ? <Widget>[
            for (var level = 0; level <= 6; level++)
              _formatControl(
                id: level == 0 ? 'paragraph' : 'heading-$level',
                label: level == 0
                    ? s.composerParagraph
                    : '${s.composerHeading} $level',
                glyph: textGlyph(level == 0 ? 'P' : 'H$level', size: 12),
                colors: colors,
                coarse: coarse,
                active: heading == level,
                onTap: () => _setState(() {
                  _formatting = _formatting.withHeadingLevel(
                    level == 0 ? null : level,
                  );
                  _formatLevelsOpen = false;
                }),
              ),
          ]
        : <Widget>[
            headingControl,
            inlineAction(
              'bold',
              s.composerBold,
              textGlyph('B'),
              RichComposerInlineStyle.bold,
            ),
            inlineAction(
              'strike',
              s.composerStrike,
              textGlyph('S', decoration: TextDecoration.lineThrough),
              RichComposerInlineStyle.strike,
            ),
            inlineAction(
              'italic',
              s.composerItalic,
              textGlyph('I', style: FontStyle.italic),
              RichComposerInlineStyle.italic,
            ),
            inlineAction(
              'underline',
              s.composerUnderline,
              textGlyph('U', decoration: TextDecoration.underline),
              RichComposerInlineStyle.underline,
            ),
            groupDivider('inline-block'),
            blockAction(
              'ordered',
              s.composerOrderedList,
              const Icon(Icons.format_list_numbered),
              RichComposerBlockStyle.orderedList,
            ),
            blockAction(
              'bullet',
              s.composerList,
              const Icon(Icons.format_list_bulleted),
              RichComposerBlockStyle.bulletList,
            ),
            blockAction(
              'quote',
              s.composerQuote,
              const Icon(Icons.format_quote_outlined),
              RichComposerBlockStyle.quote,
            ),
            groupDivider('block-insert'),
            inlineAction(
              'link',
              s.composerLink,
              const Icon(Icons.link_outlined),
              RichComposerInlineStyle.link,
            ),
            if (_allowsTool('image'))
              _formatControl(
                id: 'image',
                label: s.actionImage,
                glyph: const Icon(Icons.image_outlined),
                disabledReason: widget.onImage == null
                    ? null
                    : _sendDisabledReason,
                colors: colors,
                coarse: coarse,
                onTap: () {
                  if (widget.disabled || !_allowsTool('image')) return;
                  if (widget.onImage != null) {
                    _openImage();
                  } else {
                    _insert('![]()');
                  }
                },
              ),
            inlineAction(
              'code',
              s.composerCode,
              textGlyph('<>', size: 12),
              RichComposerInlineStyle.inlineCode,
            ),
            blockAction(
              'code-block',
              s.composerCodeBlock,
              textGlyph('</>', size: 11),
              RichComposerBlockStyle.codeBlock,
            ),
            _formatControl(
              id: 'horizontal-rule',
              label: s.composerDivider,
              glyph: const Icon(Icons.horizontal_rule),
              colors: colors,
              coarse: coarse,
              onTap: () => _insert('\n---\n'),
            ),
          ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: m.stripHeight,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: m.stripInset),
            child: Row(children: controls),
          ),
        ),
        // The format row owns this lower hairline. The wide rich composer drops
        // its generic top inset below so both sides of the row have the same
        // visual gap, matching the Web/Tauri reference.
        Container(
          key: const ValueKey('composer-format-divider-line'),
          height: 1,
          color: colors.borderPrimary,
        ),
      ],
    );
  }
}
