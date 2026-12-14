import SwiftUI

/// §7 button feedback: pressed scales to 0.98 and takes the pressed fill, a pointer over it the hover fill, both over
/// `FlareMotion.fast`; Reduce Motion keeps the colour and drops the scale; a disabled button gives none and is dimmed
/// by half. Sizes and hit areas are the label's own.
struct FlareButtonFeedbackStyle: ButtonStyle {
    var preserveDisabledColors = false

    func makeBody(configuration: Configuration) -> some View {
        Feedback(configuration: configuration, preserveDisabledColors: preserveDisabledColors)
    }

    /// The scale of a press (§7).
    static func scale(pressed: Bool, enabled: Bool, reduceMotion: Bool) -> CGFloat {
        enabled && pressed && !reduceMotion ? FlareSizes.componentPressScale : 1
    }

    private struct Feedback: View {
        let configuration: Configuration
        let preserveDisabledColors: Bool
        @State private var hovering = false
        @Environment(\.isEnabled) private var enabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let pressed = enabled && configuration.isPressed
            configuration.label
                .environment(\.flareButtonFeedback, FlareButtonFeedback(pressed: pressed, hovering: enabled && hovering))
                .scaleEffect(FlareButtonFeedbackStyle.scale(pressed: configuration.isPressed, enabled: enabled,
                                                            reduceMotion: reduceMotion))
                .animation(FlareMotion.fastAnimation, value: pressed)
                .animation(FlareMotion.fastAnimation, value: hovering)
                .opacity(enabled || preserveDisabledColors ? 1 : FlareOpacity.disabled)
                .onHover { hovering = $0 }
        }
    }
}

/// What a kit button's fill shows now.
struct FlareButtonFeedback: Equatable {
    var pressed = false
    var hovering = false
}

private struct FlareButtonFeedbackKey: EnvironmentKey { static let defaultValue = FlareButtonFeedback() }

extension EnvironmentValues {
    var flareButtonFeedback: FlareButtonFeedback {
        get { self[FlareButtonFeedbackKey.self] }
        set { self[FlareButtonFeedbackKey.self] = newValue }
    }
}

/// A kit button's ground: its base fill, the hover fill under a pointer and the pressed fill while pressed.
struct FlareButtonFill: View {
    let shape: RoundedRectangle
    let base: Color
    let hover: Color
    let pressed: Color
    @Environment(\.flareButtonFeedback) private var feedback

    var body: some View {
        shape.fill(feedback.pressed ? pressed : feedback.hovering ? hover : base)
    }
}

// MARK: - Touch target

extension View {
    /// Applied to a button's label: the label grows to the 44pt minimum touch target
    /// (`FlareSizes.touchTargetMin`) on each axis, what it draws keeps its size and sits at `alignment`,
    /// and the whole frame takes the tap.
    ///
    /// SwiftUI hit-tests a button by the frame of its label, so this is the only way to a larger target:
    /// a background, overlay, inset content shape or negative padding reaching past the label is not
    /// hit, and neither is a frame set on the button from outside.
    func flareTouchTarget(alignment: Alignment = .center) -> some View {
        frame(minWidth: FlareSizes.touchTargetMin, minHeight: FlareSizes.touchTargetMin, alignment: alignment)
            .contentShape(Rectangle())
    }

    /// Applied to a button whose label is a ``flareTouchTarget(alignment:)``, where the design draws the
    /// control smaller than 44pt (a dock key, a stepper key, a thumbnail's remove badge): the layout
    /// gives the button `width` x `height` (nil leaves that axis at the target's size), so nothing around
    /// it moves, and the part of the 44pt target outside that box still takes taps, because the label
    /// keeps its own frame. Mind the neighbours: where two targets overlap, the later one wins.
    func flareCompactLayout(width: CGFloat? = nil, height: CGFloat? = nil) -> some View {
        frame(width: width, height: height)
    }
}
