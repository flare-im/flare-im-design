part of 'flare_message_bubble.dart';

extension _FlareMessageRowSurface on _FlareMessageRowState {
  FlareMessageContentView _content(FlareMessageSurface surface) {
    final self = _self;
    return FlareMessageContentView(
      content: message.content,
      self: self,
      surface: surface,
      failed: self && _status == FlareMessageDeliveryStatus.failed,
      selectionMode: b.multiSelectMode,
      uploading: message.uploadProgress != null,
      senderId: message.senderId,
      senderName: message.senderName,
      messageId: message.id,
      rendererMessageId: message.serverId ?? message.id,
      conversationId: b.conversationId,
      mediaState: b.mediaState,
      onMediaAction: b.onMediaAction == null
          ? null
          : (c) => b.onMediaAction!(message, c),
      onOpenFile: b.onOpenFile == null
          ? null
          : (file) => b.onOpenFile!(message, file),
      onOpenLink: b.onOpenLink == null
          ? null
          : (url) => b.onOpenLink!(message, url),
      onVote: b.onVote == null ? null : (index) => b.onVote!(message, index),
      onTaskToggle: b.onTaskToggle == null
          ? null
          : (done) => b.onTaskToggle!(message, done),
      onCardOpen: b.onCardOpen == null
          ? null
          : (userId) => b.onCardOpen!(message, userId),
      onLocationOpen: b.onLocationOpen == null
          ? null
          : (location) => b.onLocationOpen!(message, location),
      onMediaDownload: b.onMediaDownload == null
          ? null
          : (content) => b.onMediaDownload!(message, content),
      onMediaReveal: b.onMediaReveal == null
          ? null
          : (content) => b.onMediaReveal!(message, content),
    );
  }

  /// The meta row for [layout].
  Widget _meta(
    FlareColors colors,
    FlareMessageMetaLayout layout, {
    bool wrap = false,
  }) {
    // The failed badge sits outside the bubble (_withActions), so the meta of
    // a failed message shows no mark.
    final receipt = _self && !_failedBadge;
    final onBubble = layout.tone == FlareMessageMetaTone.onOutgoing;
    // Read in the row's label; its keys are the row's custom actions.
    return ExcludeSemantics(
      child: FlareMessageMeta(
        timestamp: message.timeLabel,
        edited:
            message.edited ||
            message.lifecycle?.mutation == FlareMessageMutationState.edited,
        status: receipt ? message.status : null,
        lifecycle: receipt ? message.lifecycle : null,
        ephemeral:
            message.lifecycle?.ephemeral ?? FlareMessageEphemeralState.none,
        placement: layout.placement,
        wrap: wrap,
        group: _group,
        readSummary: receipt && _group ? message.readSummary : null,
        tint: onBubble ? colors.messageStatusOnOutgoing : null,
        onReadReceiptOpen: b.onReadReceiptOpen == null || b.multiSelectMode
            ? null
            : () => b.onReadReceiptOpen!(message),
      ),
    );
  }

  /// Room under a below-the-surface meta that holds the read ring button, so
  /// its `layout.touchTarget` square stays inside this row — under the last
  /// row of a run there is only the row's own padding, and a square must not
  /// reach into the next message.
  double _belowKeyRoom(FlareMessageMetaLayout layout) {
    final ring =
        layout.placement == FlareMessageMetaPlacement.below &&
        b.onReadReceiptOpen != null &&
        flareMessageReceiptPresentation(
              self: _self,
              status: _status,
              group: _group,
              readSummary: message.readSummary,
            ).ring !=
            null;
    if (b.multiSelectMode || !ring) return 0;
    final groupEnd =
        b.groupPosition == FlareMessageGroupPosition.single ||
        b.groupPosition == FlareMessageGroupPosition.last;
    final rowPadding = groupEnd ? FlareSizes.spacingSm : 2.0;
    return math.max(
      0,
      (FlareSizes.touchTarget - FlareSizes.componentReadReceiptRingSize) / 2 -
          rowPadding,
    );
  }

  double _bubbleWidth(double pane) {
    final ratio = pane < FlareSizes.navigationRailMinWidth
        ? FlareSizes.componentBubbleMaxWidthRatioCompact
        : FlareSizes.componentBubbleMaxWidthRatioRegular;
    // Vue takes the ratio of the room beside the avatar column, not of the row.
    final content = b.rowPresentation.reserveAvatarSpace
        ? pane - FlareSizes.componentMessageAvatarSize - FlareSizes.spacingSm
        : pane;
    return (content * ratio).clamp(0.0, FlareSizes.bubbleMaxWidth);
  }

  double _surfaceWidth(double pane) =>
      widget.surface == FlareMessageSurface.card
      ? math.max(
          _bubbleWidth(pane),
          math.min(pane, FlareSizes.componentRichCardWidth),
        )
      : _bubbleWidth(pane);

  Widget _surface(
    BuildContext context,
    FlareColors colors,
    double pane, {
    Widget? toolbar,
  }) {
    final self = _self;
    final surface = widget.surface;
    final maxWidth = _surfaceWidth(pane);
    final quote = message.replyTo;
    final key = flareMessageContentKey(message.content);
    final layout = flareMessageMetaPlacement(
      surface: surface,
      contentType: key.contentType,
      self: self,
      status: _status,
    );
    final hasMeta = _hasMeta && !_hasReactions;
    final body = _content(surface);

    if (surface == FlareMessageSurface.card) {
      // The content's shell is the surface: nothing is drawn around it. A
      // quote goes into the shell's quote slot.
      final card = quote == null
          ? body
          : FlareCardQuote(
              quote: _quote(context, colors, quote, onCard: true),
              child: body,
            );
      return ConstrainedBox(
        constraints: BoxConstraints(
          // The content cap excludes its side controls. The surrounding
          // timeline Flex still constrains both to the actual pane width.
          maxWidth: maxWidth + _toolbarSpace(toolbar),
        ),
        child: _BubbleColumn(
          end: self,
          trailingLast: hasMeta,
          textDirection: Directionality.of(context),
          children: [
            _withActions(
              _locateMark(
                context,
                colors,
                BorderRadius.circular(FlareSizes.radiusLg),
                card,
              ),
              toolbar,
            ),
            if (hasMeta)
              _footerWithActions(
                Padding(
                  padding: EdgeInsets.only(
                    top: FlareSizes.spacingXs,
                    bottom: _belowKeyRoom(layout),
                  ),
                  child: _meta(colors, layout),
                ),
                toolbar,
              ),
          ],
        ),
      );
    }

    if (surface == FlareMessageSurface.bareMedia) {
      // Bare media carries its own frame; the meta row under it lines up with
      // its trailing edge.
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth + _toolbarSpace(toolbar),
        ),
        child: _BubbleColumn(
          end: self,
          trailingLast: hasMeta,
          textDirection: Directionality.of(context),
          children: [
            _withActions(
              _locateMark(
                context,
                colors,
                BorderRadius.circular(FlareSizes.radiusCard),
                message.uploadProgress == null
                    ? body
                    : Stack(
                        children: [
                          body,
                          Positioned(
                            left: FlareSizes.spacingSm,
                            right: FlareSizes.spacingSm,
                            bottom: FlareSizes.spacingSm,
                            child: IgnorePointer(
                              child: FlareUploadProgress(
                                percent: message.uploadProgress!,
                                overlay: true,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              toolbar,
            ),
            if (hasMeta)
              _footerWithActions(
                Padding(
                  padding: EdgeInsets.only(
                    top: FlareSizes.spacingXs,
                    bottom: _belowKeyRoom(layout),
                  ),
                  child: _meta(colors, layout),
                ),
                toolbar,
              ),
          ],
        ),
      );
    }

    // Flare thread bubble grammar (from the reference app): radius 16 with a
    // 4px tail toward the sender on the last of a run, snug 14/9 padding.
    const radius = Radius.circular(16);
    const tail = Radius.circular(4);
    final groupEnd =
        b.groupPosition == FlareMessageGroupPosition.single ||
        b.groupPosition == FlareMessageGroupPosition.last;
    final shape = BorderRadius.only(
      topLeft: radius,
      topRight: radius,
      bottomLeft: self || !groupEnd ? radius : tail,
      bottomRight: !self || !groupEnd ? radius : tail,
    );
    const padding = EdgeInsets.symmetric(
      horizontal: FlareSizes.componentBubblePaddingX,
      vertical: FlareSizes.componentBubblePaddingY,
    );
    final failed = self && _status == FlareMessageDeliveryStatus.failed;
    final rows = <Widget>[
      body,
      if (message.uploadProgress != null)
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: FlareUploadProgress(
            percent: message.uploadProgress!,
            color: self && !failed ? colors.messageStatusOnOutgoing : null,
          ),
        ),
      if (hasMeta) _meta(colors, layout),
    ];
    final inline =
        layout.placement == FlareMessageMetaPlacement.inline &&
        hasMeta &&
        message.uploadProgress == null;
    final content = _BubbleColumn(
      end: self,
      quote: quote != null,
      trailingLast: hasMeta,
      inlineMeta: inline,
      metaGap: hasMeta ? 3 : 0,
      textDirection: Directionality.of(context),
      children: [if (quote != null) _quote(context, colors, quote), ...rows],
    );
    // A failed bubble is the failure surface with its red edge (status has
    // meaning); the others are drawn by their fill
    // (spec/message-surface-vectors.json palette). The incoming one, as every
    // kit draws it, is a step darker than the chat canvas (bg.primary) under
    // the small shadow token, so the bubble and the gap between two of them
    // read without a hairline.
    final palette = flareMessageBubblePalette(
      flareMessageBubbleTone(self: self, status: _status),
      colors,
    );
    final edge = palette.edge;
    final decoration = BoxDecoration(
      color: palette.background,
      borderRadius: shape,
      border: edge == null ? null : Border.all(color: edge),
      boxShadow: self ? null : FlareShadows.of(Theme.of(context).brightness).sm,
    );
    return _withActions(
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: _locateMark(
          context,
          colors,
          shape,
          DecoratedBox(
            key: FlareMessageBubble.bubbleSurfaceKey,
            decoration: decoration,
            child: Padding(padding: padding, child: content),
          ),
        ),
      ),
      toolbar,
    );
  }

  /// The ring a row wears after a jump landed on it
  /// (`spec/locate-highlight-vectors.json`). Only the marked row listens to the
  /// clock, and only this decoration rebuilds while it runs — the bubble itself
  /// is passed through untouched.
  Widget _locateMark(
    BuildContext context,
    FlareColors colors,
    BorderRadius shape,
    Widget bubble,
  ) {
    final scope = FlareLocateHighlightScope.maybeOf(context);
    if (scope == null || scope.messageId != message.id) return bubble;
    return AnimatedBuilder(
      animation: scope.elapsedMs,
      child: bubble,
      builder: (context, child) {
        final mark = flareLocateHighlight(
          scope.elapsedMs.value,
          reduceMotion: scope.reduceMotion,
        );
        if (!mark.marked) return child!;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: [
              BoxShadow(
                color: colors.primary.withValues(alpha: mark.alpha),
                spreadRadius: mark.spread,
              ),
            ],
          ),
          child: child,
        );
      },
    );
  }

  /// The quoted message on top of the bubble (or inside a card's shell): an
  /// accent bar, who said it and one line of what was said. A button that
  /// locates the original when the host can; otherwise plain grouped text.
  Widget _quote(
    BuildContext context,
    FlareColors colors,
    FlareReplyTarget quote, {
    bool onCard = false,
  }) {
    final sender = flareQuoteSenderText(quote, FlareStrings.of(context));
    final decoration = BoxDecoration(
      color: colors.messageReplyBackground,
      borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
      border: BorderDirectional(
        start: BorderSide(color: colors.messageReplyBorder, width: 3),
      ),
    );
    final lines = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingSm,
        vertical: FlareSizes.spacingXs,
      ),
      child: ConstrainedBox(
        // With its padding the strip is a full touch target.
        constraints: const BoxConstraints(
          minHeight: FlareSizes.touchTarget - 2 * FlareSizes.spacingXs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Never blank and never an id: the projected sender, the host's
            // name, else the kit's unnamed person.
            Text(
              sender,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: FlareSizes.fontSizeSm,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              quote.summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: FlareSizes.fontSizeSm,
              ),
            ),
          ],
        ),
      ),
    );
    final id = quote.messageId;
    final locate = b.onLocateMessage;
    final strip = id == null || locate == null || b.multiSelectMode
        ? MergeSemantics(
            child: DecoratedBox(decoration: decoration, child: lines),
          )
        : Semantics(
            container: true,
            button: true,
            label: FlareStrings.of(
              context,
            ).quotedMessage(sender, quote.summary),
            onTap: () => locate(id),
            excludeSemantics: true,
            // Ink on a surface of its own, so the pressed state shows above
            // the bubble fill instead of under it.
            child: Material(
              type: MaterialType.transparency,
              child: Ink(
                decoration: decoration,
                child: InkWell(
                  onTap: () => locate(id),
                  borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
                  hoverColor: colors.bgHover,
                  highlightColor: colors.bgHover,
                  focusColor: colors.focusRing,
                  child: lines,
                ),
              ),
            ),
          );
    if (onCard) return strip;
    return Padding(
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
      child: strip,
    );
  }
}
