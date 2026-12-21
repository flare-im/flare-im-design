import 'package:flutter/material.dart';

import '../models/directory_data.dart' show FlareButtonVariant;
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'composer/attachment_frame.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'flare_media_upload.dart';
import 'flare_status_banner.dart';
import 'flare_storage_usage.dart';
import 'flare_textarea.dart';

/// Contents of a composer's attachment confirmation dialog or sheet.
///
/// With [onOriginalChanged], a selection of pictures (every item has an
/// [FlareMediaUploadItem.image] preview) offers 原图: off, the core sends a
/// compressed copy; on ([original]), the picture as picked. The host owns the
/// value and passes it with the send.
class FlareComposerMediaPreview extends StatefulWidget {
  const FlareComposerMediaPreview({
    super.key,
    required this.items,
    required this.onRemove,
    required this.onCancel,
    required this.onSend,
    this.kind,
    this.onPreview,
    this.captionPlaceholder,
    this.caption = '',
    this.onCaptionChanged,
    this.readOnce = false,
    this.onReadOnceChanged,
    this.original = false,
    this.onOriginalChanged,
    this.sendBlocked = false,
    this.notice,
    this.error,
    this.sendKey,
  });

  final List<FlareMediaUploadItem> items;
  final ValueChanged<String> onRemove;
  final VoidCallback onCancel;
  final VoidCallback onSend;

  /// Optional attachment kind (`image`, `imageGroup`, `video`, `file`).
  final String? kind;
  final ValueChanged<String>? onPreview;
  final String? captionPlaceholder;
  final String caption;
  final ValueChanged<String>? onCaptionChanged;
  final bool readOnce;
  final ValueChanged<bool>? onReadOnceChanged;
  final bool original;
  final ValueChanged<bool>? onOriginalChanged;
  final bool sendBlocked;
  final Widget? notice;
  final Widget? error;
  final Key? sendKey;

  @override
  State<FlareComposerMediaPreview> createState() =>
      _FlareComposerMediaPreviewState();
}

class _FlareComposerMediaPreviewState extends State<FlareComposerMediaPreview> {
  late bool _captionExpanded = widget.caption.trim().isNotEmpty;
  bool _captionAutofocus = false;
  final Set<String> _failedImageIds = <String>{};

  @override
  void didUpdateWidget(covariant FlareComposerMediaPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.caption.trim().isNotEmpty && !_captionExpanded) {
      _captionExpanded = true;
      _captionAutofocus = false;
    }
    if (widget.readOnce) {
      _captionAutofocus = false;
    }
    final activeIds = widget.items.map((item) => item.id).toSet();
    _failedImageIds.removeWhere((id) => !activeIds.contains(id));
  }

  double _previewHeight(BuildContext context) {
    final media = MediaQuery.of(context);
    final available =
        media.size.height - media.viewInsets.bottom - media.padding.vertical;
    return (available * 0.34).clamp(132.0, 280.0);
  }

  bool get _isVideo => widget.kind == 'video';
  bool get _isFile => widget.kind == 'file';

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final colors = FlareColors.of(context);
    final items = widget.items;
    final canOfferReadOnce =
        widget.onReadOnceChanged != null && items.length == 1 && !_isVideo && !_isFile;
    final canOfferOriginal =
        widget.onOriginalChanged != null &&
        !widget.readOnce &&
        items.isNotEmpty &&
        items.every((item) => item.image != null);
    final captionAvailable =
        !widget.readOnce && widget.captionPlaceholder != null && items.isNotEmpty;
    final showCaptionField =
        captionAvailable && (_captionExpanded || widget.caption.trim().isNotEmpty);
    final showCaptionTrigger = captionAvailable && !showCaptionField;
    final showControls =
        items.isNotEmpty &&
        (canOfferOriginal || canOfferReadOnce || showCaptionTrigger);

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.notice != null) ...[
          widget.notice!,
          const SizedBox(height: FlareSizes.spacingSm),
        ],
        if (items.length == 1)
          _single(context, items.single)
        else if (items.isNotEmpty)
          FlareMediaUpload(
            title: strings.composerImagePreview,
            items: items,
            statusText: '',
            pickLabel: strings.pluginFileChoose,
            removeLabel: strings.pluginFileRemove,
            showPicker: false,
            onRemove: widget.onRemove,
            onPreview: widget.onPreview,
          ),
        if (showControls) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          Wrap(
            spacing: FlareSizes.spacingXs,
            runSpacing: FlareSizes.spacingXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (canOfferOriginal)
                _CompactOptionChip(
                  label: strings.composerOriginalImage,
                  selected: widget.original,
                  isToggle: true,
                  leading: _OriginalIndicator(selected: widget.original),
                  onPressed: () => widget.onOriginalChanged!(!widget.original),
                ),
              if (canOfferReadOnce)
                _CompactOptionChip(
                  label: strings.messageReadOnce,
                  selected: widget.readOnce,
                  isToggle: true,
                  disabled:
                      !widget.readOnce && widget.caption.trim().isNotEmpty,
                  semanticHint:
                      widget.readOnce ? strings.messageReadOnceHint : null,
                  leading: FlareIcon(
                    'eye',
                    size: FlareSizes.iconSizeSm,
                    color: widget.readOnce
                        ? colors.primaryText
                        : colors.textSecondary,
                  ),
                  onPressed: () => widget.onReadOnceChanged!(!widget.readOnce),
                ),
              if (showCaptionTrigger)
                _CompactOptionChip(
                  label: widget.captionPlaceholder!,
                  selected: false,
                  isToggle: false,
                  dashed: true,
                  leading: FlareIcon(
                    'edit',
                    size: FlareSizes.iconSizeSm,
                    color: colors.textSecondary,
                  ),
                  onPressed: () => setState(() {
                    _captionExpanded = true;
                    _captionAutofocus = true;
                  }),
                ),
            ],
          ),
        ],
        if (widget.readOnce && items.isNotEmpty) ...[
          const SizedBox(height: FlareSizes.spacingXs),
          Text(
            strings.messageReadOnceHint,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeXs,
            ),
          ),
        ],
        if (showCaptionField) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          FlareTextarea(
            value: widget.caption,
            placeholder: widget.captionPlaceholder,
            semanticLabel: widget.captionPlaceholder,
            autofocus: _captionAutofocus,
            rows: 2,
            maxRows: 4,
            onChanged: widget.onCaptionChanged,
          ),
        ],
        if (widget.sendBlocked) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          FlareStatusBanner(
            text: strings.composerOffline,
            tone: FlareStatusTone.warning,
          ),
        ] else if (widget.error != null) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          widget.error!,
        ],
      ],
    );

    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: FlareSizes.spacingSm),
        Divider(height: 1, color: colors.borderPrimary),
        const SizedBox(height: FlareSizes.spacingMd),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: FlareSizes.spacingSm,
          runSpacing: FlareSizes.spacingSm,
          children: [
            FlareButton(
              label: strings.cancel,
              variant: FlareButtonVariant.secondary,
              onPressed: widget.onCancel,
            ),
            FlareButton(
              key: widget.sendKey,
              label: strings.send,
              disabled: widget.sendBlocked || items.isEmpty,
              onPressed: widget.onSend,
            ),
          ],
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (constraints.hasBoundedHeight)
            Flexible(child: SingleChildScrollView(child: body))
          else
            body,
          footer,
        ],
      ),
    );
  }

  Widget _single(BuildContext context, FlareMediaUploadItem item) {
    final strings = FlareStrings.of(context);
    final image = item.image;
    if (_isVideo) {
      if (widget.onPreview != null) {
        return _videoHero(context, item);
      }
      return _fileOrFallbackCard(
        context,
        item,
        icon: 'video',
        fallbackReason: strings.videoLoadFailed,
      );
    }
    if (!_isFile && image != null && !_failedImageIds.contains(item.id)) {
      return _imageHero(context, item, image);
    }
    if (!_isFile && image != null && _failedImageIds.contains(item.id)) {
      return _fileOrFallbackCard(
        context,
        item,
        icon: 'image',
        fallbackReason: strings.imageLoadFailed,
      );
    }
    return _fileOrFallbackCard(context, item, icon: 'file');
  }

  Widget _imageHero(
    BuildContext context,
    FlareMediaUploadItem item,
    ImageProvider image,
  ) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final canPreview = widget.onPreview != null && !widget.readOnce;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bgSecondary,
        border: Border.all(color: colors.borderPrimary),
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        child: Stack(
          alignment: AlignmentDirectional.topEnd,
          children: [
            Semantics(
              button: canPreview,
              enabled: canPreview,
              label: '${strings.pluginFilePreview}: ${item.name}',
              onTap: canPreview ? () => widget.onPreview!(item.id) : null,
              excludeSemantics: true,
              child: InkWell(
                onTap: canPreview ? () => widget.onPreview!(item.id) : null,
                child: SizedBox(
                  width: double.infinity,
                  height: _previewHeight(context),
                  child: Image(
                    image: image,
                    fit: BoxFit.contain,
                    frameBuilder: attachmentFrame,
                    errorBuilder: (context, error, stack) {
                      if (!_failedImageIds.contains(item.id)) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && !_failedImageIds.contains(item.id)) {
                            setState(() => _failedImageIds.add(item.id));
                          }
                        });
                      }
                      return _inlineFallback(
                        context,
                        item,
                        icon: 'image',
                        reason: strings.imageLoadFailed,
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(FlareSizes.spacingXs),
              child: FlareIconButton(
                icon: 'close',
                semanticLabel: '${strings.pluginFileRemove}: ${item.name}',
                tintColor: Colors.white,
                backgroundColor: colors.scrim,
                onPressed: () => widget.onRemove(item.id),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _videoHero(BuildContext context, FlareMediaUploadItem item) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final poster = item.image;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bgSecondary,
        border: Border.all(color: colors.borderPrimary),
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        child: Stack(
          alignment: AlignmentDirectional.topEnd,
          children: [
            Semantics(
              button: true,
              enabled: true,
              label: '${strings.play}: ${item.name}',
              onTap: () => widget.onPreview!(item.id),
              excludeSemantics: true,
              child: InkWell(
                onTap: () => widget.onPreview!(item.id),
                child: SizedBox(
                  width: double.infinity,
                  height: _previewHeight(context),
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      if (poster != null)
                        Image(
                          image: poster,
                          fit: BoxFit.contain,
                          frameBuilder: attachmentFrame,
                          errorBuilder: (_, _, _) =>
                              ColoredBox(color: colors.bgSecondary),
                        )
                      else
                        ColoredBox(color: colors.bgSecondary),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: colors.scrim,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const FlareIcon(
                                'play',
                                color: Colors.white,
                                size: FlareSizes.iconSizeXl,
                              ),
                            ),
                            const SizedBox(height: FlareSizes.spacingXs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: FlareSizes.spacingSm,
                                vertical: FlareSizes.spacing3xs,
                              ),
                              decoration: BoxDecoration(
                                color: colors.bgPrimary.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(
                                  FlareSizes.radiusFull,
                                ),
                              ),
                              child: Text(
                                strings.play,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: FlareSizes.fontSizeXs,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(FlareSizes.spacingXs),
              child: FlareIconButton(
                icon: 'close',
                semanticLabel: '${strings.pluginFileRemove}: ${item.name}',
                tintColor: Colors.white,
                backgroundColor: colors.scrim,
                onPressed: () => widget.onRemove(item.id),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inlineFallback(
    BuildContext context,
    FlareMediaUploadItem item, {
    required String icon,
    required String reason,
  }) {
    final colors = FlareColors.of(context);
    final size = formatBytes(item.sizeBytes);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FlareSizes.spacingLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FlareIcon(icon, color: colors.textSecondary, size: FlareSizes.iconSizeXl),
            const SizedBox(height: FlareSizes.spacingXs),
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: FlareSizes.fontSizeSm,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (size != null) ...[
              const SizedBox(height: FlareSizes.spacing3xs),
              Text(
                size,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: FlareSizes.fontSizeXs,
                ),
              ),
            ],
            const SizedBox(height: FlareSizes.spacingXs),
            Semantics(
              liveRegion: true,
              child: Text(
                reason,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.errorText,
                  fontSize: FlareSizes.fontSizeXs,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fileOrFallbackCard(
    BuildContext context,
    FlareMediaUploadItem item, {
    required String icon,
    String? fallbackReason,
  }) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final size = formatBytes(item.sizeBytes);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bgSecondary,
        border: Border.all(color: colors.borderPrimary),
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsets.all(FlareSizes.spacingMd),
        child: Row(
          children: [
            FlareIcon(icon, color: colors.textSecondary),
            const SizedBox(width: FlareSizes.spacingSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (size != null)
                    Text(
                      size,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: FlareSizes.fontSizeXs,
                      ),
                    ),
                  if (fallbackReason != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        fallbackReason,
                        style: TextStyle(
                          color: colors.errorText,
                          fontSize: FlareSizes.fontSizeXs,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: FlareSizes.spacingXs),
            FlareIconButton(
              icon: 'close',
              semanticLabel: '${strings.pluginFileRemove}: ${item.name}',
              onPressed: () => widget.onRemove(item.id),
            ),
          ],
        ),
      ),
    );
  }
}

class _OriginalIndicator extends StatelessWidget {
  const _OriginalIndicator({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Container(
      width: 15,
      height: 15,
      decoration: BoxDecoration(
        color: selected ? colors.primary : Colors.transparent,
        border: Border.all(
          color: selected ? colors.primary : colors.textSecondary,
          width: 1.5,
        ),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: selected
          ? const FlareIcon('check', size: 10, color: Colors.white)
          : null,
    );
  }
}

class _CompactOptionChip extends StatelessWidget {
  const _CompactOptionChip({
    required this.label,
    required this.selected,
    required this.isToggle,
    required this.leading,
    required this.onPressed,
    this.disabled = false,
    this.dashed = false,
    this.semanticHint,
  });

  final String label;
  final bool selected;
  final bool isToggle;
  final Widget leading;
  final VoidCallback onPressed;
  final bool disabled;
  final bool dashed;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final background = selected ? colors.bgSelected : colors.bgSecondary;
    final borderColor = selected
        ? colors.borderSelected
        : dashed
        ? colors.borderHover
        : colors.borderPrimary;
    final foreground = selected ? colors.primaryText : colors.textSecondary;
    return Semantics(
      button: true,
      enabled: !disabled,
      toggled: isToggle ? selected : null,
      label: label,
      hint: semanticHint,
      onTap: disabled ? null : onPressed,
      excludeSemantics: true,
      child: Opacity(
        opacity: disabled ? 0.45 : 1,
        child: InkWell(
          onTap: disabled ? null : onPressed,
          borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: FlareSizes.touchTarget,
            ),
            child: Center(
              widthFactor: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingMd,
                  vertical: FlareSizes.spacingXs,
                ),
                decoration: BoxDecoration(
                  color: background,
                  border: Border.all(color: borderColor),
                  borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    leading,
                    const SizedBox(width: FlareSizes.spacingXs),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: FlareSizes.fontSizeSm,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
