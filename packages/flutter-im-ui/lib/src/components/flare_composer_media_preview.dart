import 'package:flutter/material.dart';

import '../models/directory_data.dart'
    show FlareButtonVariant, FlareSettingsItem, FlareSettingKind;
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'composer/attachment_frame.dart';
import 'flare_button.dart';
import 'flare_icon_button.dart';
import 'flare_media_upload.dart';
import 'flare_settings_list.dart';
import 'flare_storage_usage.dart';
import 'flare_textarea.dart';

/// Contents of a composer's attachment confirmation dialog or sheet.
///
/// With [onOriginalChanged], a selection of pictures (every item has an
/// [FlareMediaUploadItem.image] preview) offers 原图: off, the core sends a
/// compressed copy; on ([original]), the picture as picked. The host owns the
/// value and passes it with the send.
class FlareComposerMediaPreview extends StatelessWidget {
  const FlareComposerMediaPreview({
    super.key,
    required this.items,
    required this.onRemove,
    required this.onCancel,
    required this.onSend,
    this.onPreview,
    this.captionPlaceholder,
    this.caption = '',
    this.onCaptionChanged,
    this.readOnce = false,
    this.onReadOnceChanged,
    this.original = false,
    this.onOriginalChanged,
    this.notice,
    this.error,
    this.sendKey,
  });

  final List<FlareMediaUploadItem> items;
  final ValueChanged<String> onRemove;
  final VoidCallback onCancel;
  final VoidCallback onSend;
  final ValueChanged<String>? onPreview;
  final String? captionPlaceholder;
  final String caption;
  final ValueChanged<String>? onCaptionChanged;
  final bool readOnce;
  final ValueChanged<bool>? onReadOnceChanged;
  final bool original;
  final ValueChanged<bool>? onOriginalChanged;
  final Widget? notice;
  final Widget? error;
  final Key? sendKey;

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (notice != null) ...[
          notice!,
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
            onRemove: onRemove,
            onPreview: onPreview,
          ),
        if (onReadOnceChanged != null && items.length == 1)
          FlareSettingsRow(
            item: FlareSettingsItem(
              key: 'readOnce',
              kind: FlareSettingKind.toggle,
              label: strings.messageReadOnce,
              sub: strings.messageReadOnceHint,
              value: readOnce,
              disabled: caption.trim().isNotEmpty,
            ),
            onToggle: (_, value) => onReadOnceChanged!(value),
          ),
        if (onOriginalChanged != null &&
            items.isNotEmpty &&
            items.every((item) => item.image != null))
          FlareSettingsRow(
            item: FlareSettingsItem(
              key: 'original',
              kind: FlareSettingKind.toggle,
              label: strings.composerOriginalImage,
              value: original,
            ),
            onToggle: (_, value) => onOriginalChanged!(value),
          ),
        if (!readOnce && captionPlaceholder != null && items.isNotEmpty) ...[
          const SizedBox(height: FlareSizes.spacingMd),
          FlareTextarea(
            value: caption,
            placeholder: captionPlaceholder,
            semanticLabel: captionPlaceholder,
            rows: 2,
            maxRows: 4,
            onChanged: onCaptionChanged,
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          error!,
        ],
        const SizedBox(height: FlareSizes.spacingMd),
        Divider(height: 1, color: FlareColors.of(context).borderPrimary),
        const SizedBox(height: FlareSizes.spacingMd),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: FlareSizes.spacingSm,
          runSpacing: FlareSizes.spacingSm,
          children: [
            FlareButton(
              label: strings.cancel,
              variant: FlareButtonVariant.secondary,
              onPressed: onCancel,
            ),
            FlareButton(
              key: sendKey,
              label: strings.send,
              disabled: items.isEmpty,
              onPressed: onSend,
            ),
          ],
        ),
      ],
    );
  }

  Widget _single(BuildContext context, FlareMediaUploadItem item) {
    final colors = FlareColors.of(context);
    final size = formatBytes(item.sizeBytes);
    final image = item.image;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bgSecondary,
        border: Border.all(color: colors.borderPrimary),
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            alignment: AlignmentDirectional.topEnd,
            children: [
              if (image != null)
                Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 44),
                  child: InkWell(
                    onTap: onPreview == null ? null : () => onPreview!(item.id),
                    child: SizedBox(
                      width: double.infinity,
                      height: MediaQuery.sizeOf(context).height * 0.37,
                      child: Image(
                        image: image,
                        fit: BoxFit.contain,
                        frameBuilder: attachmentFrame,
                        errorBuilder: (context, error, stack) =>
                            const SizedBox(height: 44),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(height: 44),
              FlareIconButton(
                icon: 'close',
                semanticLabel: FlareStrings.of(context).pluginFileRemove,
                onPressed: () => onRemove(item.id),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(FlareSizes.spacingMd),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.textSecondary),
                  ),
                ),
                if (size != null) ...[
                  const SizedBox(width: FlareSizes.spacingSm),
                  Text(size, style: TextStyle(color: colors.textSecondary)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
