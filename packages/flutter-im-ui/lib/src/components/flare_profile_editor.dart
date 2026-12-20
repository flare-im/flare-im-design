import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_input.dart';
import 'flare_overlay.dart';
import 'flare_status_banner.dart';

/// Profile editor — avatar, name and signature fields with save / cancel.
/// Spec: Profile/ProfileEditor (`FlareProfileEditor`).
class FlareProfileEditor extends StatefulWidget {
  const FlareProfileEditor({
    super.key,
    required this.user,
    this.labels = const FlareProfileEditorLabels(),
    this.busy = false,
    this.saveError,
    this.onSave,
    this.onCancel,
    this.onPickAvatar,
    this.onDraftChange,
  });

  final FlareUserProfile user;

  /// Field / button copy; a gap is filled from [FlareStrings].
  final FlareProfileEditorLabels labels;
  final bool busy;

  /// Save failure shown below the draft, cleared when retry starts.
  final String? saveError;
  final void Function(String name, String signature)? onSave;
  final VoidCallback? onCancel;
  final VoidCallback? onPickAvatar;

  /// The name and signature as typed, after every edit: the host compares them
  /// with [user] to ask before discarding unsaved changes.
  final void Function(String name, String signature)? onDraftChange;

  @override
  State<FlareProfileEditor> createState() => _FlareProfileEditorState();
}

class _FlareProfileEditorState extends State<FlareProfileEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.user.name,
  );
  late final TextEditingController _signature = TextEditingController(
    text: widget.user.signature ?? '',
  );

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _name.addListener(_changed);
    _signature.addListener(_changed);
  }

  void _changed() => widget.onDraftChange?.call(_name.text, _signature.text);

  @override
  void dispose() {
    _name.dispose();
    _signature.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    // Host copy wins; the kit fills every gap from the strings table.
    final labels = widget.labels.resolve(FlareStrings.of(context));
    final canSave = _name.text.trim().isNotEmpty && !widget.busy;
    return Padding(
      padding: const EdgeInsets.all(FlareSizes.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _avatar(colors),
          const SizedBox(height: FlareSizes.spacingLg),
          Text(labels.nickname!, style: TextStyle(color: colors.textSecondary)),
          FlareInput(
            controller: _name,
            placeholder: labels.nickname!,
            maxLength: 24,
            clearable: true,
          ),
          const SizedBox(height: FlareSizes.spacingMd),
          Text(labels.bio!, style: TextStyle(color: colors.textSecondary)),
          FlareInput(
            controller: _signature,
            placeholder: labels.bioPlaceholder!,
            multiline: true,
            maxLength: 60,
          ),
          _saveFeedback(context),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onCancel,
                  child: Text(labels.cancel!),
                ),
              ),
              const SizedBox(width: FlareSizes.spacingMd),
              Expanded(
                child: TextFieldTapRegion(
                  child: FilledButton(
                    onPressed: canSave
                        ? () => widget.onSave?.call(_name.text, _signature.text)
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                    ),
                    child: widget.busy ? _saving(context) : Text(labels.save!),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _avatar(FlareColors colors) => Center(
    child: GestureDetector(
      onTap: widget.onPickAvatar,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          FlareAvatar(
            userId: widget.user.id,
            displayName: _name.text.isEmpty ? widget.user.name : _name.text,
            avatarUrl: widget.user.avatarUrl,
            localPath: widget.user.avatarLocalPath,
            size: 80,
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.photo_camera,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _saveFeedback(BuildContext context) {
    final error = widget.saveError;
    final banner = error == null
        ? const SizedBox(width: double.infinity, height: FlareSizes.spacingLg)
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingMd),
            child: FlareStatusBanner(text: error, tone: FlareStatusTone.danger),
          );
    // Enlarged text may wrap beyond the existing gap on the first frame.
    final enlarged =
        MediaQuery.textScalerOf(context).scale(FlareSizes.fontSizeMd) >
        FlareSizes.fontSizeMd;
    return Semantics(
      liveRegion: error != null,
      label: error,
      excludeSemantics: true,
      child: flareReduceMotion(context) || enlarged
          ? banner
          : AnimatedSize(
              duration: error == null ? FlareMotion.fast : FlareMotion.normal,
              curve: error == null
                  ? FlareMotion.fastCurve.flipped
                  : FlareMotion.normalCurve,
              child: banner,
            ),
    );
  }

  Widget _saving(BuildContext context) => flareReduceMotion(context)
      ? Text(
          FlareStrings.of(context).loading,
          style: TextStyle(color: FlareColors.of(context).textPrimary),
        )
      : const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        );
}

/// Localizable copy for [FlareProfileEditor].
class FlareProfileEditorLabels {
  const FlareProfileEditorLabels({
    this.nickname,
    this.bio,
    this.bioPlaceholder,
    this.cancel,
    this.save,
  });

  /// Null takes the copy from [FlareStrings] (Chinese by default), so a host
  /// that overrides the strings table reaches this editor too.
  final String? nickname;
  final String? bio;
  final String? bioPlaceholder;
  final String? cancel;
  final String? save;

  /// This editor's copy with every gap filled from [strings].
  FlareProfileEditorLabels resolve(FlareStrings strings) =>
      FlareProfileEditorLabels(
        nickname: nickname ?? strings.profileEditorNickname,
        bio: bio ?? strings.profileEditorBio,
        bioPlaceholder: bioPlaceholder ?? strings.profileEditorBioPlaceholder,
        cancel: cancel ?? strings.profileEditorCancel,
        save: save ?? strings.profileEditorSave,
      );
}
