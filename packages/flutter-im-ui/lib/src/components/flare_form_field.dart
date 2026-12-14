import 'package:flutter/material.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'auth_scope.dart';
import 'flare_icon.dart';

/// Persistent label, control, then one hint or error. Under FlareAuthShell
/// requiredness belongs to the editor's semantics and only optional fields
/// carry a visible marker.
class FlareFormField extends StatelessWidget {
  const FlareFormField({
    super.key,
    this.label,
    this.required = false,
    this.hint,
    this.error,
    this.counter,
    this.labelColor,
    required this.child,
  });

  final String? label;
  final bool required;
  final String? hint;
  final String? error;

  /// A count under the control at its end ("3/24").
  final String? counter;

  /// The label's colour; text.secondary when null (the Vue form-label seam).
  /// A plugin form passes text.primary (R6).
  final Color? labelColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final scope = FlareAuthScope.maybeOf(context);
    final auth = scope != null;
    final note = error ?? hint;
    final caption = TextStyle(
      fontSize: auth ? FlareSizes.fontSizeLg : FlareTextRoles.caption.fontSize,
      height: auth ? 1.5 : FlareTextRoles.caption.lineHeight,
      color: colors.textSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          if (auth)
            ExcludeSemantics(child: _authLabel(context, colors))
          else
            _label(context, colors),
          SizedBox(height: scope?.labelGap ?? FlareSizes.spacing2xs),
        ],
        if (auth)
          FlareAuthField(
            label: label,
            required: required,
            error: error,
            child: child,
          )
        else
          child,
        if (note != null || counter != null) ...[
          const SizedBox(height: FlareSizes.spacing2xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (error != null) ...[
                Padding(
                  padding: EdgeInsets.only(top: auth ? 2 : 0),
                  child: FlareIcon(
                    'error',
                    size: FlareSizes.iconSizeSm,
                    color: colors.errorText,
                  ),
                ),
                SizedBox(width: auth ? 7 : FlareSizes.spacingXs),
              ],
              Expanded(
                child: note == null
                    ? const SizedBox.shrink()
                    : Semantics(
                        liveRegion: auth && error != null,
                        child: Text(
                          note,
                          style: error != null
                              ? caption.copyWith(color: colors.errorText)
                              : caption,
                        ),
                      ),
              ),
              if (counter != null) ...[
                const SizedBox(width: FlareSizes.spacingSm),
                Text(counter!, style: caption),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _authLabel(BuildContext context, FlareColors colors) => Wrap(
    spacing: 9,
    runSpacing: FlareSizes.spacingXs,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        label!,
        style: TextStyle(
          color: labelColor ?? colors.textPrimary,
          fontSize: FlareSizes.fontSizeXl,
          fontWeight: FontWeight.w600,
          height: 1.45,
          letterSpacing: 0,
        ),
      ),
      if (!required)
        Text(
          FlareStrings.of(context).inviteCodeOptional,
          style: TextStyle(
            fontSize: FlareSizes.fontSizeLg,
            color: colors.textSecondary,
            height: 1.45,
          ),
        ),
    ],
  );

  Widget _label(BuildContext context, FlareColors colors) => Semantics(
    container: required,
    label: required
        ? '$label ${FlareStrings.of(context).pluginFormRequired}'
        : null,
    excludeSemantics: required,
    child: Text.rich(
      TextSpan(
        text: label,
        style: TextStyle(
          fontSize: FlareSizes.fontSizeMd,
          fontWeight: FontWeight.w500,
          color: labelColor ?? colors.textSecondary,
        ),
        children: [
          if (required)
            TextSpan(
              text: ' *',
              style: TextStyle(color: colors.errorText),
            ),
        ],
      ),
    ),
  );
}
