import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Rules

extension FlareGroupDetail {
    /// Cells in the member preview, the add tile included: four rows of five (Vue `MEMBER_PREVIEW_CELLS`).
    static let memberPreviewCells = 20

    /// The members the grid previews: the first 19 with the add tile when the viewer may invite,
    /// else the first 20. The grid heading opens the authorized roster.
    static func previewMembers(_ members: [Contact], addTile: Bool) -> [Contact] {
        Array(members.prefix(addTile ? memberPreviewCells - 1 : memberPreviewCells))
    }

    /// The members whose name contains `query` (trimmed, any case); everyone for an empty query.
    static func matchingMembers(_ members: [Contact], query: String) -> [Contact] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return members }
        return members.filter { $0.name.lowercased().contains(needle) }
    }

    /// Chooses sheet members while preserving the old local path when no host-backed search is supplied.
    static func visibleMembers(_ members: [Contact], query: String, searched: [Contact]?, remoteEnabled: Bool) -> [Contact] {
        remoteEnabled ? (searched ?? matchingMembers(members, query: query)) : matchingMembers(members, query: query)
    }

    /// A friend action needs both the host's answer and an owner for the intent.
    static func memberCanRequestFriend(_ memberId: String, in model: FlareGroupDetailModel?, hasHandler: Bool) -> Bool {
        hasHandler && model?.memberActions[memberId]?.canRequestFriend == true
    }

    /// The states a member's admin and mute buttons offer, read from the model at tap time: the
    /// opposite of what the member has now (the button reads "unset admin" for an admin).
    static func memberIntentTargets(_ memberId: String, in model: FlareGroupDetailModel) -> (admin: Bool, muted: Bool) {
        (admin: !model.adminIds.contains(memberId), muted: !model.mutedIds.contains(memberId))
    }

    /// The join policy's name; an unknown policy reads "not set" — the kit never guesses one.
    static func joinPolicyLabel(_ policy: FlareGroupJoinPolicy?, copy: FlareGroupDetailLabels.Resolved) -> String {
        switch policy {
        case .open: return copy.joinOpen
        case .approval: return copy.joinApproval
        case .invite: return copy.joinInvite
        case nil: return copy.notSet
        }
    }

    /// The picker's choices in display order (open, approval, invite).
    static func joinPolicyOptions(_ copy: FlareGroupDetailLabels.Resolved) -> [FlareSelectOption] {
        FlareGroupJoinPolicy.allCases.map { FlareSelectOption(value: $0.rawValue, label: joinPolicyLabel($0, copy: copy)) }
    }

    /// Asks through the app's feedback host when one is installed — the step runs once confirmed —
    /// and returns true; false leaves the confirmation to the view's own kit confirmation sheet.
    @MainActor
    static func confirm(_ options: FlareConfirmOptions, through feedback: FlareFeedback?) -> Bool {
        guard let feedback else { return false }
        Task { _ = await feedback.confirm(options) }
        return true
    }

    static func transferOptions(_ member: Contact, copy: FlareGroupDetailLabels.Resolved, confirmTransferText: String? = nil,
                                onTransferOwner: ((String) -> Void)?) -> FlareConfirmOptions {
        FlareConfirmOptions(title: copy.transferOwner, description: copy.transferDescription(for: member.name),
                            confirmText: confirmTransferText ?? copy.transferOwner, cancelText: copy.cancel,
                            action: { onTransferOwner?(member.id) })
    }
}

// MARK: - Supporting views

/// A member-sheet action as a full-width row: the kit touch target, the danger colour for destructive actions,
/// the secondary text colour for cancel.
struct FlareGroupSheetRowStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let tint: Color = configuration.role == .destructive ? colors.errorText
            : configuration.role == .cancel ? colors.textSecondary : colors.textPrimary
        return configuration.label
            .font(.system(size: FlareSizes.fontSizeLg))
            .foregroundColor(tint)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTarget)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
                .fill(configuration.isPressed ? colors.bgSecondary : Color.clear))
            .opacity(isEnabled ? 1 : FlareOpacity.disabled)
    }
}

/// The join-policy sheet's body: the choices as a kit radio group starting at the current policy — none when it is
/// unknown, and then save waits for a pick — over [cancel · save] (Vue); saving reports the pick.
struct FlareGroupJoinPolicyPicker: View {
    let policy: FlareGroupJoinPolicy?
    let options: [FlareSelectOption]
    var cancelLabel = ""
    var saveLabel = ""
    var onCancel: () -> Void = {}
    let onPick: (FlareGroupJoinPolicy) -> Void
    @State private var draft: String?

    var body: some View {
        let picked = FlareGroupJoinPolicy(rawValue: draft ?? policy?.rawValue ?? "")
        VStack(spacing: FlareSizes.spacingLg) {
            RadioGroupView(options: options, selection: Binding(
                get: { draft ?? policy?.rawValue ?? "" },
                set: { draft = $0 }
            ), vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: FlareSizes.spacingMd) {
                ButtonView(label: cancelLabel, variant: .secondary, size: .sm, block: true, action: onCancel)
                ButtonView(label: saveLabel, size: .sm, disabled: picked == nil, block: true) {
                    if let picked { onPick(picked) }
                }
            }
        }
        .padding(.horizontal, FlareSizes.spacingLg)
        .padding(.bottom, FlareSizes.spacingLg)
    }
}

/// Invite-code display + copy button (used by ``FlareGroupDetail``'s invite-link sheet).
struct InviteCodeCopyView: View {
    let code: String
    let copyLabel: String
    let copiedLabel: String
    var showsCode = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @State private var copied = false

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(spacing: FlareSizes.spacingLg) {
            if showsCode {
            Text(code)
                .font(.system(size: FlareSizes.fontSize2xl, weight: .semibold, design: .monospaced))
                .foregroundColor(colors.textPrimary)
                .textSelection(.enabled)
                .padding(FlareSizes.spacingLg)
                .frame(maxWidth: .infinity)
                .background(colors.bgSecondary)
                .cornerRadius(FlareSizes.radiusMd)
            }
            ButtonView(label: copied ? copiedLabel : copyLabel, variant: copied ? .secondary : .primary,
                       block: true, icon: copied ? "check" : "copy") {
                #if canImport(UIKit)
                UIPasteboard.general.string = code
                #endif
                copied = true
            }
        }
        // "Copied" for 1.6 s, then the key offers copying again (Vue).
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            copied = false
        }
    }
}

/// Multi-select contact picker for group invites — checkbox rows + a confirm button.
struct InviteMemberPicker: View {
    let contacts: [Contact]
    let emptyText: String
    let inviteLabel: String
    let cancelLabel: String
    let onCancel: () -> Void
    let onConfirm: ([String]) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @State private var picked: Set<String> = []

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(spacing: 0) {
            if contacts.isEmpty {
                EmptyStateView(title: emptyText, icon: "people")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(contacts) { c in
                    Button {
                        if picked.contains(c.id) { picked.remove(c.id) } else { picked.insert(c.id) }
                    } label: {
                        HStack(spacing: FlareSizes.spacingMd) {
                            AvatarView(userId: c.id, displayName: c.name, avatarURL: c.avatarURL, size: FlareSizes.avatarSize)
                            Text(c.name).foregroundColor(colors.textPrimary)
                            Spacer()
                            CheckboxView(isOn: .constant(picked.contains(c.id)))
                                .allowsHitTesting(false)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }
            HStack(spacing: FlareSizes.spacingMd) {
                ButtonView(label: cancelLabel, variant: .secondary, block: true) { onCancel() }
                ButtonView(label: inviteLabel, variant: .primary, block: true,
                           action: picked.isEmpty ? nil : { onConfirm(Array(picked)) })
            }
            .padding(FlareSizes.spacingLg)
        }
    }
}
