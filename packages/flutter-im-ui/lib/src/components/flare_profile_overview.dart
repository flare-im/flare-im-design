import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_button.dart';
import 'flare_section_title.dart';
import 'flare_settings_list.dart';

/// The viewer's own profile at a glance (the wide 我 pane's 个人资料, M18):
/// a 112 avatar beside the name (24/700), the Flare ID and a solid 编辑资料
/// key ([onEdit]); a hairline; then 个人信息 with the 签名 row ([onSignature]).
/// Spec: Profile/ProfileOverview (`FlareProfileOverview`).
class FlareProfileOverview extends StatelessWidget {
  const FlareProfileOverview({
    super.key,
    required this.user,
    this.onEdit,
    this.onSignature,
  });

  final FlareUserProfile user;
  final VoidCallback? onEdit;
  final VoidCallback? onSignature;

  /// The overview's avatar (prototype 112).
  static const double avatarSize = 112;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareAppStrings.of(context);
    final flareId = user.flareId ?? '';
    final signature = user.signature?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            flarePageInset,
            FlareSizes.spacing2xl,
            flarePageInset,
            FlareSizes.spacing2xl,
          ),
          child: Row(
            children: [
              FlareAvatar(
                userId: user.id,
                displayName: user.name,
                avatarUrl: user.avatarUrl,
                localPath: user.avatarLocalPath,
                size: avatarSize,
              ),
              const SizedBox(width: FlareSizes.spacingXl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      user.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: FlareSizes.fontSize5xl,
                        fontWeight: FontWeight.w700,
                        height: FlareSizes.lineHeightSnug,
                      ),
                    ),
                    if (flareId.isNotEmpty)
                      Text(
                        'Flare ID · $flareId',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: FlareSizes.fontSizeLg,
                          height: FlareSizes.lineHeightNormal,
                        ),
                      ),
                    if (onEdit != null) ...[
                      const SizedBox(height: FlareSizes.spacingMd),
                      FlareButton(
                        icon: 'pencil-line',
                        label: strings.meEditProfile,
                        onPressed: onEdit,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: flarePageInset),
          child: Divider(height: 1, thickness: 1, color: colors.borderPrimary),
        ),
        const SizedBox(height: FlareSizes.spacingXl),
        FlareSectionTitle(strings.mePersonalInfo),
        FlareSettingsRow(
          item: FlareSettingsItem(
            key: 'signature',
            label: strings.profileBio,
            icon: 'quote',
            detail: signature.isEmpty ? null : signature,
          ),
          onSelect: onSignature == null ? null : (_) => onSignature!(),
        ),
      ],
    );
  }
}
