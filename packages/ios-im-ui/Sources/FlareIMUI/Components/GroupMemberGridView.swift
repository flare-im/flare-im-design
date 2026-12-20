import SwiftUI

// MARK: - GroupMemberGrid

/// Group members: a section heading (the title, the count and, with `onViewAll`, a chevron that opens the roster)
/// over one line of member keys, the add-member key last. A key is 55 × 61: the list avatar over the name.
/// `members` may be longer than one line holds; the keys that fit are drawn. `total` is the count when `members` is
/// a preview. Spec: Group/GroupMemberGrid (Flutter `FlareGroupMemberGrid`).
public struct GroupMemberGridView: View {
    private let members: [Contact]
    private let showAdd: Bool
    private let onSelect: ((String) -> Void)?
    private let onAddMember: (() -> Void)?
    private let titleValue: String?
    private let addLabelValue: String?
    private let memberCountTextValue: ((Int) -> String)?
    private let total: Int?
    private let onViewAll: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    /// One member key (prototype 55 × 61).
    static let keyWidth: CGFloat = 55
    static let keyHeight: CGFloat = 61

    public init(members: [Contact], showAdd: Bool = true, onSelect: ((String) -> Void)? = nil,
                onAddMember: (() -> Void)? = nil, title: String? = nil, addLabel: String? = nil,
                memberCountText: ((Int) -> String)? = nil,
                /// The group's member count when `members` is a preview of it; nil counts `members`.
                total: Int? = nil, onViewAll: (() -> Void)? = nil) {
        self.members = members; self.showAdd = showAdd
        self.onSelect = onSelect; self.onAddMember = onAddMember
        self.titleValue = title; self.addLabelValue = addLabel; self.memberCountTextValue = memberCountText
        self.total = total
        self.onViewAll = onViewAll
    }

    private var title: String { titleValue ?? strings.groupMembers }
    private var addLabel: String { addLabelValue ?? strings.addMember }
    private var countText: String { (memberCountTextValue ?? strings.memberCount)(total ?? members.count) }

    /// The members a line `width` wide shows: the keys that fit, less one for the add key.
    static func shownCount(width: CGFloat, members: Int, showAdd: Bool) -> Int {
        let fit = max(1, Int(width / keyWidth))
        return min(members, max(0, showAdd ? fit - 1 : fit))
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(spacing: 0) {
            if let onViewAll {
                Button(action: onViewAll) { header(colors).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
            } else {
                header(colors)
            }
            if !members.isEmpty || showAdd {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        ForEach(members.prefix(Self.shownCount(width: geo.size.width, members: members.count,
                                                               showAdd: showAdd))) { m in
                            key(m.name, colors, action: { onSelect?(m.id) }) {
                                AvatarView(userId: m.id, displayName: m.name, avatarURL: m.avatarURL,
                                           localPath: m.avatarLocalPath, size: FlareSizes.componentListAvatarSize)
                            }
                        }
                        if showAdd {
                            key(addLabel, colors, action: { onAddMember?() }) {
                                FlareIconImage(name: "add", size: FlareSizes.iconSizeMd)
                                    .foregroundColor(colors.textTertiary)
                                    .frame(width: FlareSizes.componentListAvatarSize,
                                           height: FlareSizes.componentListAvatarSize)
                                    .overlay(Circle().inset(by: 0.5)
                                        .stroke(colors.borderHover, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
                            }
                        }
                    }
                }
                .frame(height: Self.keyHeight)
                .padding(.horizontal, FlareSizes.controlPadXMd)
                .padding(.bottom, FlareSizes.spacingSm)
            }
        }
    }

    private func header(_ colors: FlareColors) -> some View {
        HStack(spacing: 0) {
            Text.flareTitle(title).font(FlareTextRoles.section.font).foregroundColor(colors.textSecondary).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: FlareSizes.spacingSm)
            if !countText.isEmpty {
                Text(countText).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textSecondary)
                if onViewAll != nil {
                    FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm).foregroundColor(colors.textSecondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, FlareSizes.controlPadXMd)
        .padding(.top, FlareSizes.spacingSm)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
    }

    private func key<Face: View>(_ label: String, _ colors: FlareColors, action: @escaping () -> Void,
                                 @ViewBuilder face: () -> Face) -> some View {
        Button(action: action) {
            VStack(spacing: FlareSizes.spacingXs) {
                face()
                Text(label).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textSecondary)
                    .lineLimit(1)
            }
            .frame(width: Self.keyWidth, height: Self.keyHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
