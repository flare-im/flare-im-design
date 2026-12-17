part of 'flare_task_list.dart';

@immutable
class FlareTaskFile {
  const FlareTaskFile({
    required this.id,
    required this.name,
    required this.size,
    this.failed = false,
    this.uploading = false,
    this.image = false,
  });
  final String id, name;
  final int size;
  final bool failed, uploading, image;
}

class FlareTaskFiles extends StatelessWidget {
  const FlareTaskFiles({
    super.key,
    required this.files,
    this.disabled = false,
    this.onPreview,
    this.onAdd,
    this.onRemove,
    this.onRetry,
  });
  final List<FlareTaskFile> files;
  final bool disabled;
  final VoidCallback? onAdd;
  final ValueChanged<String>? onPreview, onRemove, onRetry;

  @override
  Widget build(BuildContext context) {
    final s = FlareAppStrings.of(context);
    final colors = FlareColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: FlareSizes.spacingLg),
        Row(
          children: [
            Expanded(
              child: Text(
                [
                  s.taskAttachments,
                  if (files.isNotEmpty) files.length,
                ].join(' · '),
                style: _quiet(colors).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (onAdd != null)
              FlareButton(
                label: s.taskAddFile,
                icon: 'add',
                appearance: FlareButtonAppearance.text,
                disabled: disabled,
                onPressed: onAdd,
              ),
          ],
        ),
        const SizedBox(height: FlareSizes.spacingSm),
        if (files.isNotEmpty)
          _panel(colors, [
            for (final file in files)
              Row(
                children: [
                  Expanded(
                    child: _taskLink(
                      file.image ? 'image' : 'file',
                      file.name,
                      file.uploading
                          ? s.taskUploading
                          : formatBytes(file.size) ?? '',
                      disabled || onPreview == null
                          ? null
                          : () => onPreview!(file.id),
                      colors,
                    ),
                  ),
                  if (file.failed && onRetry != null)
                    FlareButton(
                      label: s.taskFileRetry,
                      size: FlareControlSize.sm,
                      disabled: disabled,
                      onPressed: () => onRetry!(file.id),
                    ),
                  if (onRemove != null)
                    FlareIconButton(
                      key: ValueKey('task-remove-${file.id}'),
                      icon: 'close',
                      semanticLabel: '${s.taskRemoveFile} ${file.name}',
                      disabled: disabled,
                      onPressed: () => onRemove!(file.id),
                    ),
                ],
              ),
          ], padding: FlareSizes.spacingSm),
        if (onRemove != null) Text(s.taskFileHint, style: _quiet(colors)),
        if (files.any((file) => file.failed))
          Text(s.taskUploadFailed, style: TextStyle(color: colors.errorText)),
      ],
    );
  }
}

/// Only host-provided bytes are displayed. No file paths or remote image URLs.
class FlareTaskPreview extends StatelessWidget {
  const FlareTaskPreview({
    super.key,
    required this.name,
    required this.onBack,
    this.image,
    this.text,
    this.error,
    this.onRetry,
    this.onSave,
  });
  final String name;
  final String? text, error;
  final Uint8List? image;
  final VoidCallback onBack;
  final VoidCallback? onRetry, onSave;
  @override
  Widget build(BuildContext context) {
    final s = FlareAppStrings.of(context);
    final words = FlareStrings.of(context);
    return FlareScreen(
      title: name,
      onBack: onBack,
      padded: true,
      detail: true,
      actions: [
        if (onSave != null)
          FlareIconButton(
            icon: 'download',
            semanticLabel: s.taskSave,
            onPressed: onSave,
          ),
      ],
      child: switch ((image, text, error)) {
        (_, _, final failure?) => FlareEmptyState(
          title: failure,
          actionText: words.retry,
          onAction: onRetry,
        ),
        (final bytes?, _, _) => InteractiveViewer(
          child: Image.memory(
            bytes,
            cacheWidth: 1600,
            errorBuilder: (_, _, _) => Text(s.taskPreviewFailed),
          ),
        ),
        (_, final body?, _) => SelectableText(body),
        _ => FlareEmptyState(loading: true, title: s.taskReading),
      },
    );
  }
}
