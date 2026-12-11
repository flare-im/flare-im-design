import SwiftUI

// MARK: - GroupMemberGrid

/// Shows visible member avatars. A supplied display count can differ from the preview size.
/// Provide `onViewAll` to make the header open the roster, including for an empty preview.
public struct GroupMemberGridView: View {
    private let members: [Contact]
    private let ownerId: String?
    private let adminIds: [String]
    private let showAdd: Bool
    private let columns: Int
    private let onSelect: ((String) -> Void)?
    private let onAddMember: (() -> Void)?
    private let titleValue: String?
    private let ownerLabelValue: String?
    private let adminLabelValue: String?
    private let addLabelValue: String?
    private let memberCountTextValue: ((Int) -> String)?
    private let total: Int?
    private let onViewAll: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(members: [Contact], ownerId: String? = nil, adminIds: [String] = [], showAdd: Bool = true,
                columns: Int = 5, onSelect: ((String) -> Void)? = nil, onAddMember: (() -> Void)? = nil,
                title: String? = nil, ownerLabel: String? = nil, adminLabel: String? = nil,
                addLabel: String? = nil, memberCountText: ((Int) -> String)? = nil,
                /// The group's member count when `members` is a preview of it; nil counts `members`.
                total: Int? = nil, onViewAll: (() -> Void)? = nil) {
        self.members = members; self.ownerId = ownerId; self.adminIds = adminIds; self.showAdd = showAdd
        self.columns = columns; self.onSelect = onSelect; self.onAddMember = onAddMember
        self.titleValue = title; self.ownerLabelValue = ownerLabel; self.adminLabelValue = adminLabel
        self.addLabelValue = addLabel; self.memberCountTextValue = memberCountText
        self.total = total
        self.onViewAll = onViewAll
    }

    private var title: String { titleValue ?? strings.groupMembers }
    private var ownerLabel: String { ownerLabelValue ?? strings.groupOwner }
    private var adminLabel: String { adminLabelValue ?? strings.groupAdmin }
    private var addLabel: String { addLabelValue ?? strings.addMember }
    private var memberCountText: (Int) -> String { memberCountTextValue ?? strings.memberCount }

    private func role(_ m: Contact) -> String? {
        if m.id == ownerId { return ownerLabel }
        if adminIds.contains(m.id) { return adminLabel }
        return nil
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let cols = Array(repeating: GridItem(.flexible(), spacing: FlareSizes.spacing2sm), count: columns)
        VStack(alignment: .leading, spacing: FlareSizes.spacing2md) {
            if let onViewAll {
                Button(action: onViewAll) {
                    header(colors)
                        .frame(minHeight: FlareSizes.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                header(colors)
            }
            LazyVGrid(columns: cols, spacing: FlareSizes.spacing2md) {
                ForEach(members) { m in cell(colors, m) }
                if showAdd { addCell(colors) }
            }
        }
        .padding(FlareSizes.spacingLg)
    }

    private func header(_ colors: FlareColors) -> some View {
        HStack {
            // Same voice as the page's section titles (SettingsListView): a label, not a heading.
            Text(title).font(.system(size: FlareSizes.fontSizeSm, weight: .medium)).foregroundColor(colors.textSecondary)
            Spacer()
            Text(memberCountText(total ?? members.count)).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textTertiary)
            if onViewAll != nil {
                Image(systemName: "chevron.forward").font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textTertiary)
                    .accessibilityHidden(true)
            }
        }
    }

    private func cell(_ colors: FlareColors, _ m: Contact) -> some View {
        Button { onSelect?(m.id) } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .bottom) {
                    AvatarView(userId: m.id, displayName: m.name, avatarURL: m.avatarURL, size: 48)
                    if let r = role(m) {
                        Text(r).font(.system(size: FlareSizes.fontSize2xs)).foregroundColor(.white)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Capsule().fill(m.id == ownerId ? colors.warning : colors.textTertiary))
                            .offset(y: 6)
                    }
                }
                Text(m.name).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textSecondary).lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }

    private func addCell(_ colors: FlareColors) -> some View {
        Button { onAddMember?() } label: {
            VStack(spacing: 8) {
                Image(systemName: "plus").font(.system(size: 22)).foregroundColor(colors.textTertiary)
                    .frame(width: 48, height: 48)
                    .overlay(Circle().stroke(colors.borderHover, style: StrokeStyle(lineWidth: 1, dash: [4])))
                Text(addLabel).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }
}
