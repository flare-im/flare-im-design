import SwiftUI

/// Select, date and time share one field. The sheet commits through its own binding,
/// and every way of closing it returns focus to the field that opened it.
struct FlarePickerTrigger<Panel: View>: View {
    @Binding var open: Bool
    let title: String
    let value: String?
    let placeholder: String?
    let icon: String?
    let minWidth: CGFloat
    let size: FlareControlSize
    let disabled: Bool
    @ViewBuilder var panel: () -> Panel
    @FocusState private var focused: Bool
    @AccessibilityFocusState private var reading: Bool
    @Environment(\.flareFieldError) private var fieldError
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    /// A delayed dismissal must not steal focus from a reopened panel.
    var shouldRestoreFocus: Bool { !open && !disabled }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
        Button { open = true } label: {
            HStack(spacing: FlareSizes.spacingSm) {
                if let icon {
                    FlareIconImage(name: icon, size: FlareSizes.iconSizeSm)
                        .foregroundColor(colors.textTertiary)
                }
                Text(value ?? placeholder ?? "")
                    .font(.system(size: size.font * textScale))
                    .monospacedDigit()
                    .foregroundColor(value == nil ? colors.textTertiary : colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if icon == nil {
                    FlareIconImage(name: "chevron-down", size: FlareSizes.iconSizeSm)
                        .foregroundColor(colors.textTertiary)
                        .rotationEffect(.radians(open ? .pi : .zero))
                }
            }
            .padding(.horizontal, size.fieldPadding)
            .padding(.vertical, FlareSizes.spacingXs)
            .frame(minWidth: minWidth, minHeight: size.height)
            .background(shape.fill(colors.bgSecondary))
            .overlay(shape.stroke(fieldError != nil ? colors.error : open ? colors.borderSelected : colors.borderPrimary, lineWidth: 1))
            .flareFocusHalo(open || focused, cornerRadius: FlareSizes.radiusLg, color: colors.focusRing)
            .frame(minHeight: FlareSizes.touchTargetMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlareButtonFeedbackStyle())
        .disabled(disabled)
        .focused($focused)
        .accessibilityFocused($reading)
        .accessibilityLabel(title)
        .accessibilityValue(value ?? "")
        .accessibilityHint(fieldError ?? "")
        .animation(reduceMotion ? nil : FlareMotion.fastAnimation, value: open)
        .flareBottomSheet(isPresented: $open, title: title, presentation: .sheet, onDismiss: {
            guard shouldRestoreFocus else { return }
            focused = true
            reading = true
        }, content: panel)
    }
}

/// Both pickers use the same cancel-first footer. A date also commits directly on day selection.
struct FlarePickerFooter: View {
    let cancelLabel: String
    let actionLabel: String
    let onCancel: () -> Void
    let onAction: () -> Void
    var actionDisabled = false

    var body: some View {
        HStack(spacing: FlareSizes.spacingSm) {
            ButtonView(label: cancelLabel, variant: .secondary, block: true, maintainTouchTarget: true, action: onCancel)
            ButtonView(label: actionLabel, disabled: actionDisabled, block: true, maintainTouchTarget: true, action: onAction)
        }
    }
}
