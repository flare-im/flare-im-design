import SwiftUI

// MARK: - Stage

/// The call stage (docs/plugin-experience.md §3.0): one dark ground in both themes, the stage tint fading out over
/// the top 40%. Every call surface draws on it.
struct CallStageBackground: View {
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let c = FlareColors.of(.dark, brand: flareBrandTheme)
        LinearGradient(stops: [.init(color: c.callStageTint, location: 0),
                               .init(color: c.callStageTint.opacity(0), location: 0.4)],
                       startPoint: .top, endPoint: .bottom)
            .background(c.callStage)
    }
}

/// The call's breathing motion (§7): 1.6 s in and out; still under reduced motion.
private struct CallBreathing: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var inhaled = false

    func body(content: Content) -> some View {
        content
            .opacity(inhaled ? 0.35 : 1)
            .scaleEffect(inhaled ? 1.08 : 1)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: inhaled)
            .onAppear { inhaled = !reduceMotion }
            .onChange(of: reduceMotion) { inhaled = !$0 }
    }
}

extension View {
    /// Breathes as the call's rings and the reconnecting dot do (§7); still under reduced motion.
    func flareCallBreathing() -> some View { modifier(CallBreathing()) }

    /// A device key is a switch to VoiceOver ("麦克风，已关闭"): the toggle trait where the OS has it.
    @ViewBuilder func flareCallToggle(_ isToggle: Bool) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            accessibilityAddTraits(isToggle ? .isToggle : [])
        } else {
            self
        }
    }

    /// The focus ring follows `shape`, never a square round a round key (§3.2). The Mac draws it from the focus-effect
    /// shape; iOS from the hit shape, which the round keys set themselves.
    func flareCallFocusShape<S: Shape>(_ shape: S) -> some View {
        #if os(macOS)
        return contentShape(.focusEffect, shape)
        #else
        return self
        #endif
    }
}

private struct FlareCallInWindowKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The call sits in ``CallSurfaceView``'s floating window (iPad, Mac) rather than on the full screen: the avatar
    /// is `componentCallAvatarSizeWindow` and the name 20/600 (§3.3).
    var flareCallInWindow: Bool {
        get { self[FlareCallInWindowKey.self] }
        set { self[FlareCallInWindowKey.self] = newValue }
    }

    /// The surface's keys for the call view's top row (``CallWindowChrome``).
    var flareCallWindow: CallWindowChrome {
        get { self[CallWindowChromeKey.self] }
        set { self[CallWindowChromeKey.self] = newValue }
    }
}

/// A key's ground (§7, §12.10): `fill` at rest, `hover` under a pointer (else `pressed`), `pressed` while held at 0.98
/// (the colour only under reduced motion), changing in `motion.fast`; the whole key at `FlareOpacity.disabled` while
/// disabled. `size` is the ground's side, centred in a label that may be the larger touch target; nil fills the label.
struct FlarePressStyle: ButtonStyle {
    let fill: Color
    let pressed: Color
    var size: CGFloat?
    var hover: Color?
    var shape = AnyShape(Circle())

    func makeBody(configuration: Configuration) -> some View {
        Key(configuration: configuration, style: self)
    }

    private struct Key: View {
        let configuration: ButtonStyleConfiguration
        let style: FlarePressStyle
        @State private var hovering = false
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let ground = configuration.isPressed ? style.pressed
                : hovering && isEnabled ? style.hover ?? style.pressed : style.fill
            configuration.label
                .background(style.shape.fill(ground).frame(width: style.size, height: style.size))
                .scaleEffect(configuration.isPressed && !reduceMotion ? FlareSizes.componentPressScale : 1)
                .opacity(isEnabled ? 1 : FlareOpacity.disabled)
                .animation(FlareMotion.fastAnimation, value: configuration.isPressed)
                .animation(FlareMotion.fastAnimation, value: hovering)
                .onHover { hovering = $0 }
        }
    }
}

/// A 36 disc on the stage's top row — minimize, the window's expand key (§3.1): `callControl`, its hover and pressed
/// colour, a 44 target.
struct CallTopKey: View {
    let icon: String
    let label: String
    let action: () -> Void
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    /// 36, as the dock's keys.
    static let side = FlareSizes.componentCallDockKeySize

    var body: some View {
        let c = FlareColors.of(.dark, brand: flareBrandTheme)
        Button(action: action) {
            Image(systemName: flareIconSymbol(icon)).font(.system(size: FlareSizes.iconSizeMd)).foregroundColor(c.callOnStage)
                .frame(width: Self.side, height: Self.side)
                .flareTouchTarget()
                .flareCallFocusShape(Circle())
        }
        .buttonStyle(FlarePressStyle(fill: c.callControl, pressed: c.callControlHover, size: Self.side))
        .flareCompactLayout(width: Self.side, height: Self.side)
        .accessibilityLabel(label)
    }
}

/// What ``CallSurfaceView`` gives the call view inside it (§3.1): its expand key, drawn at the end of the call view's
/// top row beside minimize and the encrypted note, and the surface's own minimize.
struct CallWindowChrome {
    var expandKey: AnyView?
    var onMinimize: (() -> Void)?
}

private struct CallWindowChromeKey: EnvironmentKey {
    static let defaultValue = CallWindowChrome()
}

/// End-to-end encrypted: lock 16 and `callEncrypted` as a caption on the stage (§3.1).
struct CallEncryptedBadge: View {
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ScaledMetric(relativeTo: .caption) private var textSize = FlareSizes.fontSizeSm

    var body: some View {
        let c = FlareColors.of(.dark, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacingXs) {
            IconView("lock", size: FlareSizes.iconSizeSm, color: c.callOnStageSecondary)
            Text(strings.callEncrypted).font(.system(size: textSize)).foregroundColor(c.callOnStageSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The failed state's keys in place of the control bar (§3.3): close (hangs up, secondary) and redial (primary,
/// drawn when the host can redial). Equal halves of the width on a phone, `componentCallFailedActionWidth` each
/// elsewhere.
struct CallFailedActions: View {
    let redialText: String
    let redialIcon: String
    let onClose: (() -> Void)?
    let onRedial: (() -> Void)?
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ScaledMetric(relativeTo: .body) private var textSize = FlareSizes.fontSizeXl
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    private var compact: Bool {
        #if os(iOS)
        return sizeClass == .compact
        #else
        return false
        #endif
    }

    var body: some View {
        let c = FlareColors.of(.dark, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacingLg) {
            key(strings.close, icon: nil, fg: c.callOnStage, bg: c.callControl, hover: c.callControlHover,
                pressed: c.callControlHover, action: onClose)
            if onRedial != nil {
                key(redialText, icon: redialIcon, fg: c.callOnStage, bg: c.primary, hover: c.primaryHover,
                    pressed: c.primaryActive, action: onRedial)
            }
        }
        .padding(.horizontal, FlareSizes.spacingLg)
    }

    private func key(_ text: String, icon: String?, fg: Color, bg: Color, hover: Color, pressed: Color,
                     action: (() -> Void)?) -> some View {
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
        return Button { action?() } label: {
            HStack(spacing: FlareSizes.spacingXs) {
                if let icon { IconView(icon, size: FlareSizes.iconSizeMd, color: fg) }
                // The 44pt target belongs to the label: a borderless button is hit by its label only.
                Text(text).font(.system(size: textSize, weight: .semibold)).foregroundColor(fg).flareTouchTarget()
            }
            .frame(minWidth: compact ? nil : FlareSizes.componentCallFailedActionWidth,
                   maxWidth: compact ? .infinity : FlareSizes.componentCallFailedActionWidth, minHeight: FlareSizes.controlHeightLg)
            .contentShape(shape)
            .flareCallFocusShape(shape)
        }
        .buttonStyle(FlarePressStyle(fill: bg, pressed: pressed, hover: hover, shape: AnyShape(shape)))
        .disabled(action == nil)
    }
}
