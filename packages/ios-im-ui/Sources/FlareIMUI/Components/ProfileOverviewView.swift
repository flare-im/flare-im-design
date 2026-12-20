import SwiftUI

/// The wide profile overview. Both editing controls enter the same host-owned editor.
public struct ProfileOverviewView: View {
    private let user: UserProfile
    private let onEdit: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareAppStrings) private var app
    @Environment(\.flareStrings) private var strings

    public init(user: UserProfile, onEdit: @escaping () -> Void) {
        self.user = user
        self.onEdit = onEdit
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        VStack(spacing: .zero) {
            HStack(spacing: FlareSizes.spacingXl) {
                AvatarView(userId: user.id, displayName: user.name, avatarURL: user.avatarURL, localPath: user.avatarLocalPath, size: 112)
                VStack(alignment: .leading, spacing: .zero) {
                    Text(user.name)
                        .font(.system(size: FlareSizes.fontSize5xl, weight: .bold))
                        .foregroundColor(colors.textPrimary).lineLimit(2)
                    if let id = user.flareId?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty {
                        Text("\(strings.contactDetailFlareId) · \(id)")
                            .font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textSecondary)
                            .lineLimit(1)
                    }
                    ButtonView(label: app.meEditProfile, icon: "pencil-line", maintainTouchTarget: true, action: onEdit)
                        .padding(.top, FlareSizes.spacingMd)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, FlareSizes.spacing2xl)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) { colors.borderPrimary.frame(height: 1) }
            .padding(.horizontal, FlareSizes.controlPadXMd)
            .padding(.bottom, FlareSizes.spacingXl)
            let bio = user.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            SettingsListView(sections: [.init(title: app.mePersonalInfo, items: [
                .init(key: "signature", label: app.profileBio, icon: "quote", detail: bio.isEmpty ? nil : bio)
            ])], onSelect: { _ in onEdit() }, scrollable: false)
        }
        .frame(maxWidth: FlareSizes.readableWidth)
    }
}
