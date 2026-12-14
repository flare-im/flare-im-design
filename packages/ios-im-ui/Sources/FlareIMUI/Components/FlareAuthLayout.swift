import SwiftUI

/// The form inherits available space from its own shell. Window and keyboard
/// changes update the gaps without re-creating the fields or losing focus.
public struct FlareAuthLayout: Equatable {
    let size: CGSize
    let scale: CGFloat
    let registering: Bool

    static let controlHeight: CGFloat = 50
    static let inputSize: CGFloat = 17
    static let inactive = Self(size: .zero, scale: 1, registering: false)

    var active: Bool { size != .zero }
    var wide: Bool { size.width >= FlareSizes.appShellCompactMinWidth * scale }
    var centered: Bool { size.width >= 520 }
    var short: Bool { size.height <= 576 * scale }
    var stackAction: Bool { size.width <= 320 * scale || scale > 1.4 }
    private var smallForm: Bool { registering && size.width <= 520 * scale && size.height <= 800 * scale }
    private var wideForm: Bool { registering && wide && size.height <= 736 * scale }

    var insets: EdgeInsets {
        if wide {
            let vertical: CGFloat = size.height <= 736 * scale ? FlareSizes.spacingXl : 32
            return EdgeInsets(top: vertical, leading: 36, bottom: vertical, trailing: 36)
        }
        let side = size.width <= 320 * scale ? FlareSizes.spacingLg : min(36, max(20, size.width * 0.062))
        let top = short ? FlareSizes.spacing2md : min(36, max(18, size.width * 0.05))
        return EdgeInsets(top: top, leading: side, bottom: short ? FlareSizes.spacing2md : FlareSizes.spacingXl,
                          trailing: side)
    }

    var logoGap: CGFloat {
        if short || smallForm { return 18 }
        if registering { return min(30, max(16, size.height * 0.032)) }
        return centered ? 34 : min(58, max(28, size.height * 0.07))
    }

    var labelGap: CGFloat { smallForm || wideForm ? 5 : 7 }
    var formGap: CGFloat {
        if wideForm { return 17 }
        if short || smallForm { return 18 }
        return registering ? 22 : 30
    }

    public var fieldGap: CGFloat {
        if wideForm { return 11 }
        if short || smallForm { return FlareSizes.spacingMd }
        return registering ? FlareSizes.spacing2md : FlareSizes.spacingXl
    }

    public var submitGap: CGFloat {
        if wideForm || (smallForm && !short) { return 18 }
        if short { return FlareSizes.spacingLg }
        return registering ? 22 : 26
    }

    var footerGap: CGFloat { short || smallForm || wideForm ? FlareSizes.spacing2xs : 13 }

    /// A task switch wraps onto two lines when the labels no longer fit.
    public func footer(prompt: String, actionLabel: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        FlareAuthFooter(prompt: prompt, actionLabel: actionLabel, disabled: disabled, action: action)
            .padding(.top, footerGap)
    }
}

private struct FlareAuthFooter: View {
    let prompt: String
    let actionLabel: String
    let disabled: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareAuthLayout) private var layout

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 9) { elements }.fixedSize()
            VStack(spacing: 0) { elements }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private var elements: some View {
        Text(prompt)
            .font(.system(size: FlareSizes.fontSizeXl * layout.scale))
            .foregroundStyle(FlareColors.of(scheme, brand: brand).textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        ButtonView(label: actionLabel, variant: .text, disabled: disabled, appearance: .text, action: action)
            .keyboardShortcut(layout.registering ? .cancelAction : nil)
    }
}

struct FlareAuthField {
    let id: UUID
    let label: String
    let hint: String?
}

private struct FlareAuthLayoutKey: EnvironmentKey { static let defaultValue = FlareAuthLayout.inactive }
private struct FlareAuthFieldKey: EnvironmentKey { static let defaultValue: FlareAuthField? = nil }
private struct FlareAuthInputActionKey: EnvironmentKey { static let defaultValue = false }
private struct FlareAuthScrollKey: EnvironmentKey { static let defaultValue: ScrollViewProxy? = nil }

extension EnvironmentValues {
    public internal(set) var flareAuthLayout: FlareAuthLayout {
        get { self[FlareAuthLayoutKey.self] }
        set { self[FlareAuthLayoutKey.self] = newValue }
    }

    var flareAuthField: FlareAuthField? {
        get { self[FlareAuthFieldKey.self] }
        set { self[FlareAuthFieldKey.self] = newValue }
    }

    var flareAuthInputAction: Bool {
        get { self[FlareAuthInputActionKey.self] }
        set { self[FlareAuthInputActionKey.self] = newValue }
    }

    var flareAuthScroll: ScrollViewProxy? {
        get { self[FlareAuthScrollKey.self] }
        set { self[FlareAuthScrollKey.self] = newValue }
    }
}
