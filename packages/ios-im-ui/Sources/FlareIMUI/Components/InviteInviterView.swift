import SwiftUI

/// The inviter can fail independently of the code, totals, and invitee tree.
struct InviteInviterView: View {
    let load: () async throws -> FlareInviteInviter
    let select: ((String) -> Void)?
    @Environment(\.flareStrings) private var strings
    @State private var inviter: FlareInviteInviter?
    @State private var retry = 0

    var body: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            FlareSectionTitle(title: strings.myInviteInviterTitle)
            switch inviter {
            case .person(let id, let name, let avatar)?:
                ContactItemView(item: .init(id: id, name: name, avatarURL: avatar),
                                onSelect: select.map { open in { open(id) } })
            case .none?:
                Text(strings.myInviteNoInviter).font(FlareTextRoles.body.font)
                    .padding(.horizontal, FlareSizes.controlPadXMd)
            case .unavailable?:
                StatusBannerView(text: strings.myInviteInviterUnavailable, tone: .warning,
                                 actionText: strings.retry, onAction: { retry += 1 })
            case nil:
                EmptyStateView(title: strings.myInviteLoading, loading: true, compact: true)
            }
        }
        .task(id: retry) {
            inviter = nil
            let result = (try? await load()) ?? .unavailable
            if !Task.isCancelled { inviter = result }
        }
    }
}
