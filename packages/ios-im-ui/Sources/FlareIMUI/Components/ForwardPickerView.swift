import SwiftUI

// MARK: - ForwardPicker

/// Forward picker — searchable chat list with single / multi-select + send.
/// Spec: Message/ForwardPicker (`ForwardPickerView`).
public struct ForwardPickerView: View {
    private let targets: [ForwardTarget]
    private let multiple: Bool
    private let dismissible: Bool
    private let onConfirm: (([String]) -> Void)?
    private let onClose: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @State private var query: String = ""
    @State private var localSelection: Set<String> = []
    private let selection: Binding<Set<String>>?
    private let busy: Bool
    private let title: String?
    private let sendLabel: String?
    private var selected: Set<String> {
        get { selection?.wrappedValue ?? localSelection }
        nonmutating set {
            if let selection { selection.wrappedValue = newValue } else { localSelection = newValue }
        }
    }

    /// The host can name a merged forward and reflect its current selection on the send key.
    public init(targets: [ForwardTarget], multiple: Bool = true, dismissible: Bool = true,
                title: String? = nil, sendLabel: String? = nil,
                selection: Binding<Set<String>>? = nil, busy: Bool = false,
                onConfirm: (([String]) -> Void)? = nil, onClose: (() -> Void)? = nil) {
        self.targets = targets; self.multiple = multiple; self.dismissible = dismissible
        self.selection = selection; self.busy = busy
        self.title = title; self.sendLabel = sendLabel
        self.onConfirm = onConfirm; self.onClose = onClose
    }

    private var filtered: [ForwardTarget] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if q.isEmpty { return targets }
        return targets.filter {
            $0.name.lowercased().contains(q) || ($0.subtitle?.lowercased().contains(q) ?? false)
        }
    }

    private func toggle(_ id: String) {
        if multiple {
            if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
        } else {
            selected = selected.contains(id) ? [] : [id]
        }
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: FlareSizes.spacingSm) {
                Text(title ?? strings.forwardTo).font(.system(size: FlareSizes.fontSize2xl, weight: .semibold))
                    .foregroundColor(colors.textPrimary)
                Spacer()
                if dismissible {
                    Button { onClose?() } label: {
                        IconView("close", size: 18, color: colors.textTertiary)
                            .flareTouchTarget()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(strings.close)
                }
            }
            .padding([.leading, .top], FlareSizes.spacingLg).padding(.trailing, FlareSizes.spacingSm)
            .padding(.bottom, FlareSizes.spacingMd)

            HStack(spacing: FlareSizes.spacing2xs) {
                IconView("search", size: 17, color: colors.textTertiary)
                TextField(strings.searchConversations, text: $query)
                    .textFieldStyle(.plain)
                    .accessibilityLabel(strings.searchConversations)
                    .font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textPrimary)
            }
            .padding(.horizontal, FlareSizes.spacing2sm).frame(height: 38)
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).fill(colors.bgSecondary))
            .padding(.horizontal, FlareSizes.spacingLg).padding(.bottom, FlareSizes.spacingSm)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(filtered) { t in row(colors, t) }
                }
            }
            .frame(height: min(300, CGFloat(filtered.count) * (38 + 2 * FlareSizes.spacingSm)))

            Divider().overlay(colors.borderPrimary)

            HStack(spacing: FlareSizes.spacingMd) {
                Text(strings.selectedCount(selected.count)).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textSecondary)
                Spacer()
                ButtonView(label: sendLabel ?? strings.send, loading: busy, disabled: selected.isEmpty || busy, icon: "send") {
                    let picked = targets.map(\.id).filter(selected.contains)
                    if !busy, !picked.isEmpty { onConfirm?(picked) }
                }
            }
            .padding(FlareSizes.spacingMd)
        }
        .disabled(busy)
        .flareLayerDismissDisabled(busy)
        .frame(maxWidth: 340)
        .background(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).fill(colors.bgPrimary)
            .overlay(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).stroke(colors.borderPrimary, lineWidth: 1)))
        .shadow(color: Color.black.opacity(0.16), radius: 28, y: 12)
    }

    private func row(_ colors: FlareColors, _ t: ForwardTarget) -> some View {
        let isSel = selected.contains(t.id)
        return Button { toggle(t.id) } label: {
            HStack(spacing: FlareSizes.spacingMd) {
                ZStack {
                    Circle().stroke(isSel ? colors.primary : colors.borderHover, lineWidth: 1.5).frame(width: 20, height: 20)
                    if isSel {
                        Circle().fill(colors.primary).frame(width: 20, height: 20)
                        Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                    }
                }
                AvatarView(userId: t.id, displayName: t.name, avatarURL: t.avatarURL, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.name).font(.system(size: FlareSizes.fontSizeLg, weight: .medium)).foregroundColor(colors.textPrimary).lineLimit(1)
                    if let sub = t.subtitle, !sub.isEmpty {
                        Text(sub).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textTertiary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FlareSizes.spacingLg).padding(.vertical, FlareSizes.spacingSm)
            .contentShape(Rectangle())
            .background(isSel ? colors.bgSelected : Color.clear)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSel ? .isSelected : [])
    }
}
