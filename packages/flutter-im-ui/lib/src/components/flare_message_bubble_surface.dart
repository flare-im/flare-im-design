part of 'flare_message_bubble.dart';

extension _FlareMessageRowSurface on _FlareMessageRowState {
  String _senderLabel(FlareStrings strings) => groupMemberLabel(
    strings,
    _self ? strings.callYou : message.senderName,
    _group && b.rowPresentation.showSenderName ? message.senderRole : null,
  );

  // Read in the row's label.
  Widget _senderName(BuildContext context, FlareColors colors) => Padding(
    padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
    child: ExcludeSemantics(
      child: groupMemberName(
        context,
        message.senderName,
        _group ? message.senderRole : null,
        style: TextStyle(
          color: colors.messageMetaForeground,
          fontSize: FlareSizes.fontSizeMd,
        ),
      ),
    ),
  );

  Widget _content(BuildContext context, FlareMessageSurface surface) {
    if (surface == FlareMessageSurface.card &&
        !message.isEphemeral &&
        message.cardPresentation != null &&
        FlareContentScope.builderFor(context, message.content.type) == null) {
      return FlareProjectedMessageCard(
        message: message,
        selecting: b.multiSelectMode,
      );
    }
    final self = _self;
    return FlareMessageContentView(
      content: message.content,
      self: self,
      surface: surface,
      selectionMode: b.multiSelectMode,
      canCopy: b.canCopy,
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
      onPollDetails: b.onPollDetails == null || b.multiSelectMode
          ? null
          : () => b.onPollDetails!(message),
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
    final receipt = _self;
    final onBubble = layout.tone == FlareMessageMetaTone.onOutgoing;
    final edited =
        message.edited ||
        message.lifecycle?.mutation == FlareMessageMutationState.edited;
    final meta = FlareMessageMeta(
      timestamp: message.timeLabel,
      edited: edited,
      status: receipt ? message.status : null,
      lifecycle: receipt ? message.lifecycle : null,
      ephemeral:
          message.lifecycle?.ephemeral ?? FlareMessageEphemeralState.none,
      placement: layout.placement,
      wrap: wrap,
      group: _group,
      readSummary: receipt && _group ? message.readSummary : null,
      onResend: b.onResend == null || b.multiSelectMode
          ? null
          : () => b.onResend!(message),
      resendDisabledReason: b.resendDisabledReason,
      tint: onBubble ? colors.messageOutgoingForeground : null,
      onReadReceiptOpen: b.onReadReceiptOpen == null || b.multiSelectMode
          ? null
          : () => b.onReadReceiptOpen!(message),
    );
    return ExcludeSemantics(child: meta);
  }

  /// Room under a below-the-surface meta that holds the read ring button, so
  /// its `layout.touchTarget` square stays inside this row — there is only the
  /// row's own padding below it, and a square must not reach into the next
  /// message.
  double _belowKeyRoom(FlareMessageMetaLayout layout) {
    if (layout.placement != FlareMessageMetaPlacement.below || !_self) {
      return 0;
    }
    final hasKey = _failedBadge
        ? b.onResend != null
        : _group && b.onReadReceiptOpen != null;
    if (!hasKey) return 0;
    return math.max(
      0,
      (FlareSizes.touchTarget - FlareSizes.componentReadReceiptRingSize) / 2 -
          _FlareMessageRowState.rowPadding,
    );
  }

  double _bubbleWidth(double pane) {
    // A phone-width pane: the ratio of the whole row inside its gutters, avatar
    // included (iOS and Android alike, T6).
    if (pane < FlareSizes.navigationRailMinWidth) {
      return (pane * FlareSizes.componentBubbleMaxWidthRatioCompact).clamp(
        0.0,
        FlareSizes.bubbleMaxWidth,
      );
    }
    // Wider, the ratio of the room beside the avatar column.
    final content = b.rowPresentation.reserveAvatarSpace
        ? pane - FlareSizes.componentMessageAvatarSize - _avatarGap(pane)
        : pane;
    return (content * FlareSizes.componentBubbleMaxWidthRatioRegular).clamp(
      0.0,
      FlareSizes.bubbleMaxWidth,
    );
  }

  double _surfaceWidth(double pane) =>
      widget.surface == FlareMessageSurface.card
      ? math.max(
          _bubbleWidth(pane),
          math.min(pane, FlareSizes.componentRichCardWidth),
        )
      : _bubbleWidth(pane);

  Widget _uploadProgress({bool overlay = false, Color? color}) {
    final resume = b.multiSelectMode ? null : b.onResumeUpload;
    final cancel = b.multiSelectMode ? null : b.onCancelUpload;
    return FlareUploadProgress(
      percent: message.uploadProgress!,
      paused: message.uploadPaused,
      overlay: overlay,
      color: color,
      onResume: resume == null ? null : () => resume(message),
      onCancel: cancel == null ? null : () => cancel(message),
    );
  }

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
      status: _failedBadge ? FlareMessageDeliveryStatus.sent : _status,
    );
    // SPEC M2: the voice bubble's meta sits under it, like media.
    final metaBelow = layout.placement == FlareMessageMetaPlacement.below;
    final voice =
        surface == FlareMessageSurface.bubble && key.contentType == 'audio';
    final hasMeta = _hasMeta && !_hasReactions;
    final body = FlareMessageMotionScope.body(
      context,
      _content(context, surface),
    );

    /// [frame] with the meta row under it at the trailing edge, the side
    /// controls beside the frame.
    Widget below(Widget frame) => ConstrainedBox(
      // The content cap excludes its side controls. The surrounding timeline
      // Flex still constrains both to the actual pane width.
      constraints: BoxConstraints(maxWidth: maxWidth + _toolbarSpace(toolbar)),
      child: _BubbleColumn(
        end: _trailing,
        trailingLast: hasMeta,
        textDirection: Directionality.of(context),
        children: [
          _withActions(frame, toolbar),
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

    if (surface == FlareMessageSurface.card) {
      // The content's shell is the surface: nothing is drawn around it. A
      // quote goes into the shell's quote slot; an upload (a file card) shows
      // its progress under the card.
      final card = message.uploadProgress == null
          ? body
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: _trailing
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                body,
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: _uploadProgress(),
                ),
              ],
            );
      return below(
        _locateMark(
          context,
          colors,
          BorderRadius.circular(FlareSizes.radiusCard),
          quote == null
              ? card
              : FlareCardQuote(
                  quote: _quote(context, colors, quote, onCard: true),
                  child: card,
                ),
        ),
      );
    }

    if (surface == FlareMessageSurface.bareMedia) {
      // Keep the upload overlay on the frame, clear of any caption below it.
      final captioned = flareMediaCaption(message.content).isNotEmpty;
      return below(
        _locateMark(
          context,
          colors,
          BorderRadius.circular(FlareSizes.radiusCard),
          message.uploadProgress == null
              ? body
              : message.uploadPaused
              ? FlareMessageCardShell(
                  maxWidth: maxWidth,
                  padding: EdgeInsets.zero,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      body,
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: FlareSizes.spacingSm,
                          vertical: FlareSizes.spacing2xs,
                        ),
                        child: _uploadProgress(),
                      ),
                    ],
                  ),
                )
              : Stack(
                  children: [
                    body,
                    Positioned(
                      left: FlareSizes.spacingSm,
                      right: FlareSizes.spacingSm,
                      top: captioned ? FlareSizes.spacingSm : null,
                      bottom: captioned ? null : FlareSizes.spacingSm,
                      child: _uploadProgress(overlay: true),
                    ),
                  ],
                ),
        ),
      );
    }

    // The prototype's bubble: radius.bubble with the corner next to the
    // avatar (top-leading for others, top-trailing for the viewer) at
    // radius.bubbleTail on every message, snug 14/9 padding.
    const radius = Radius.circular(FlareSizes.radiusBubble);
    const tail = Radius.circular(FlareSizes.radiusBubbleTail);
    final shape = BorderRadiusDirectional.only(
      topStart: _trailing ? radius : tail,
      topEnd: _trailing ? tail : radius,
      bottomStart: radius,
      bottomEnd: radius,
    ).resolve(Directionality.of(context));
    // A voice bubble hugs its 44 keys (the prototype's 4 7).
    final padding = voice
        ? const EdgeInsets.symmetric(
            horizontal: 7,
            vertical: FlareSizes.spacingXs,
          )
        : const EdgeInsets.symmetric(
            horizontal: FlareSizes.componentBubblePaddingX,
            vertical: FlareSizes.componentBubblePaddingY,
          );
    final metaInside = hasMeta && !metaBelow;
    final rows = <Widget>[
      body,
      if (message.uploadProgress != null)
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: _uploadProgress(
            color: self ? colors.messageStatusOnOutgoing : null,
          ),
        ),
      if (metaInside) _meta(colors, layout),
    ];
    final inline =
        layout.placement == FlareMessageMetaPlacement.inline &&
        metaInside &&
        message.uploadProgress == null;
    final content = _BubbleColumn(
      end: _trailing,
      quote: quote != null,
      trailingLast: metaInside,
      inlineMeta: inline,
      metaGap: metaInside ? 3 : 0,
      textDirection: Directionality.of(context),
      children: [if (quote != null) _quote(context, colors, quote), ...rows],
    );
    final palette = flareMessageBubblePalette(
      flareMessageBubbleTone(self: self, status: _status),
      colors,
    );
    final unsupported = switch (message.content) {
      FlarePlaceholderContent(kind: FlarePlaceholderKind.unsupported) => true,
      _ => false,
    };
    final edge = unsupported ? null : palette.edge;
    final decoration = BoxDecoration(
      color: unsupported ? Colors.transparent : palette.background,
      borderRadius: shape,
      border: edge == null ? null : Border.all(color: edge),
    );
    final bubble = ConstrainedBox(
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
    );
    return metaBelow ? below(bubble) : _withActions(bubble, toolbar);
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
  /// accent bar and a single line with its sender and preview. A button that
  /// locates the original when the host can; otherwise plain grouped text.
  Widget _quote(
    BuildContext context,
    FlareColors colors,
    FlareReplyTarget quote, {
    bool onCard = false,
  }) {
    final sender = flareQuoteSenderText(quote, FlareStrings.of(context));
    final textColor = onCard
        ? colors.textSecondary
        : _self
        ? colors.messageOutgoingForeground
        : colors.textPrimary;
    final decoration = BoxDecoration(
      color: onCard ? colors.messageReplyBackground : null,
      borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
      border: BorderDirectional(
        start: BorderSide(
          color: onCard ? colors.messageReplyBorder : textColor,
          width: 3,
        ),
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
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          child: Text(
            onCard ? quote.summary : '$sender · ${quote.summary}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor,
              fontSize: onCard ? FlareSizes.fontSizeSm : FlareSizes.fontSizeMd,
            ),
          ),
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
    final image = quote.quotedImage;
    final quoteStrip =
        image == null ||
            image.target.part != FlareCopyImagePart.quote ||
            b.multiSelectMode
        ? strip
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: strip),
              const SizedBox(width: FlareSizes.spacingXs),
              FlareQuotedImageThumbnail(
                image: image,
                source: b.imageCopy,
                locate: id == null || locate == null ? null : () => locate(id),
              ),
            ],
          );
    if (onCard) return quoteStrip;
    return Padding(
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
      child: quoteStrip,
    );
  }
}
