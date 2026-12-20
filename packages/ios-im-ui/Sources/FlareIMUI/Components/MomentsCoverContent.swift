import SwiftUI

extension MomentsCoverHeaderView {
    /// Grants are short-lived. Reject local sources and embedded credentials before any read.
    var remoteImage: URL? {
        guard let coverURL, let url = URL(string: coverURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", url.host?.isEmpty == false,
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    @ViewBuilder public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if coverImage == nil && remoteImage == nil {
            compactIdentity(colors)
        } else {
            let overlap = FlareSizes.componentMeIdentityAvatarSize / 2
            VStack(spacing: .zero) {
                cover(colors)
                photoIdentity(colors)
                    .padding(.horizontal, FlareSizes.spacingLg)
                    .offset(y: -overlap)
            }
            .padding(.bottom, FlareSizes.spacingXl - overlap)
        }
    }

    /// Without a cover the avatar, name, signature and edit action occupy one row.
    private func compactIdentity(_ colors: FlareColors) -> some View {
        HStack(spacing: FlareSizes.spacingMd) {
            avatar(size: FlareSizes.touchTarget)
            VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                Text(name)
                    .font(.system(size: FlareSizes.fontSizeLg, weight: .bold))
                    .foregroundColor(colors.textPrimary)
                    .lineLimit(1)
                if let signature {
                    Text(signature)
                        .font(.system(size: FlareSizes.fontSizeSm))
                        .foregroundColor(colors.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: FlareSizes.spacingSm)
            if let onEditCover {
                Button(action: onEditCover) {
                    Text(strings.changeCover).font(.system(size: FlareSizes.fontSizeSm))
                        .foregroundColor(colors.textSecondary)
                        .padding(.horizontal, FlareSizes.spacingSm).padding(.vertical, FlareSizes.spacingXs)
                        .flareTouchTarget()
                }
                .buttonStyle(.plain)
            }
        }
        .padding(FlareSizes.spacingLg)
        .frame(maxWidth: .infinity)
        .background(colors.bgPrimary)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func cover(_ colors: FlareColors) -> some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let coverImage {
                    coverImage.resizable().scaledToFill()
                } else if let remoteImage {
                    PrivateRemoteImageView(url: remoteImage, label: name, failure: strings.imageLoadFailed,
                                           contentMode: .fill)
                        .id(remoteImage)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.coverHeight(hasImage: true))
            .clipped()
            .overlay(LinearGradient(colors: [.clear, .clear, colors.scrim],
                                    startPoint: .top, endPoint: .bottom))
            if let onEditCover {
                Button(action: onEditCover) {
                    HStack(spacing: FlareSizes.spacingXs) {
                        FlareIconImage(name: "image", size: FlareSizes.iconSizeXs).accessibilityHidden(true)
                        Text(strings.changeCover).font(.system(size: FlareSizes.fontSizeSm))
                    }
                    .foregroundColor(colors.mediaOnStage)
                    .padding(.horizontal, FlareSizes.spacingMd).padding(.vertical, FlareSizes.spacingXs)
                    .background(Capsule().fill(colors.mediaStageShade))
                    .flareTouchTarget()
                }
                .buttonStyle(.plain)
                .padding(.trailing, FlareSizes.spacing2md).padding(.top, FlareSizes.spacingXs)
            }
        }
    }

    private func photoIdentity(_ colors: FlareColors) -> some View {
        HStack(alignment: .bottom, spacing: FlareSizes.spacingMd) {
            Spacer(minLength: .zero)
            VStack(alignment: .trailing, spacing: FlareSizes.spacingXs) {
                Text(name)
                    .font(.system(size: FlareSizes.fontSize3xl, weight: .bold))
                    .foregroundColor(colors.mediaOnStage)
                    .shadow(color: colors.scrim, radius: FlareSizes.spacing2xs)
                    .lineLimit(1)
                if let signature {
                    Text(signature)
                        .font(.system(size: FlareSizes.fontSizeSm))
                        .foregroundColor(colors.mediaOnStage)
                        .shadow(color: colors.scrim, radius: FlareSizes.spacingXs)
                        .lineLimit(1)
                }
            }
            .padding(.bottom, FlareSizes.spacingXl)
            .offset(y: -FlareSizes.spacing2xl)
            avatar(size: FlareSizes.componentMeIdentityAvatarSize)
                .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusXl))
                .shadow(color: colors.scrim, radius: FlareSizes.spacingSm, y: FlareSizes.spacing2xs)
        }
    }

    @ViewBuilder private func avatar(size: CGFloat) -> some View {
        let picture = AvatarView(userId: userId, displayName: name, avatarURL: avatarURL, localPath: avatarLocalPath, size: size)
        if let onAvatar {
            Button(action: onAvatar) { picture }.buttonStyle(.plain)
        } else {
            picture
        }
    }
}
