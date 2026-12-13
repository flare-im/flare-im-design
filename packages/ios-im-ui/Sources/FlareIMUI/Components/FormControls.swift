import SwiftUI

private extension FlareControlSize {
    /// Glyph size for the stepper +/- icons.
    var stepperGlyph: CGFloat { self == .sm ? 15 : self == .md ? 18 : 20 }
    /// Field content padding (horizontal, vertical) for the textarea.
    var pad: (h: CGFloat, v: CGFloat) {
        switch self {
        case .sm: return (fieldPadding, FlareSizes.spacingSm)
        case .md: return (fieldPadding, FlareSizes.spacing2sm)
        case .lg: return (fieldPadding, FlareSizes.spacingMd)
        }
    }
}

// MARK: - Textarea

/// Multi-line text input with a token-styled container, focus ring, auto-grow feel and
/// an optional character counter. Spec: Form/Textarea (`TextareaView`).
/// Ref: packages/vue-im-ui `FlareTextarea.vue`.
public struct TextareaView: View {
    @Binding private var text: String
    private let placeholder: String
    private let size: FlareControlSize
    private let rows: Int
    private let maxRows: Int
    private let showCount: Bool
    private let maxlength: Int?
    private let disabled: Bool
    /// A change takes the keyboard to this field (a form moving to its first wrong field).
    private let focusRequest: Int
    @FocusState private var focused: Bool
    /// R6: the error of the ``FormFieldView`` around it: the error outline, read as the field's hint.
    @Environment(\.flareFieldError) private var fieldError
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(text: Binding<String>, placeholder: String = "", size: FlareControlSize = .md,
                rows: Int = 3, maxRows: Int = 0, showCount: Bool = false, maxlength: Int? = nil,
                disabled: Bool = false, focusRequest: Int = 0) {
        self._text = text; self.placeholder = placeholder; self.size = size; self.rows = rows
        self.maxRows = maxRows; self.showCount = showCount; self.maxlength = maxlength
        self.disabled = disabled; self.focusRequest = focusRequest
    }

    private var lineHeight: CGFloat { size.font * FlareSizes.lineHeightNormal }
    private var minHeight: CGFloat { CGFloat(rows) * lineHeight + size.pad.v * 2 }
    private var maxHeight: CGFloat? { maxRows > 0 ? CGFloat(maxRows) * lineHeight + size.pad.v * 2 : nil }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        ZStack(alignment: .topLeading) {
            // Invisible mirror drives the auto-grow height between min and max.
            Text(text.isEmpty ? " " : text + " ")
                .font(.system(size: size.font))
                .lineSpacing(lineHeight - size.font)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, size.pad.h)
                .padding(.vertical, size.pad.v)
                .frame(minHeight: minHeight, alignment: .topLeading)
                .frame(maxHeight: maxHeight, alignment: .topLeading)
                .opacity(0)
                .accessibilityHidden(true)

            TextEditor(text: $text)
                .font(.system(size: size.font))
                .foregroundColor(colors.textPrimary)
                .tint(colors.primaryText)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, size.pad.h - 5) // TextEditor has ~5pt inset of its own
                .padding(.vertical, size.pad.v - 8)
                .frame(minHeight: minHeight, alignment: .topLeading)
                .frame(maxHeight: maxHeight, alignment: .topLeading)
                .focused($focused)
                .disabled(disabled)
                .accessibilityHint(fieldError ?? "")
                .onChange(of: focusRequest) { if $0 > 0 { focused = true } }
                .onChange(of: text) { newValue in
                    if let maxlength, newValue.count > maxlength {
                        text = String(newValue.prefix(maxlength))
                    }
                }

            if text.isEmpty {
                Text(placeholder)
                    .font(.system(size: size.font))
                    .foregroundColor(colors.textTertiary)
                    .padding(.horizontal, size.pad.h)
                    .padding(.vertical, size.pad.v)
                    .allowsHitTesting(false)
            }

            if showCount {
                VStack {
                    Spacer(minLength: 0)
                    HStack {
                        Spacer(minLength: 0)
                        Text(maxlength != nil ? "\(text.count) / \(maxlength!)" : "\(text.count)")
                            .font(.system(size: FlareSizes.fontSizeSm))
                            .foregroundColor(colors.textTertiary)
                    }
                }
                .padding(.horizontal, size.pad.h)
                .padding(.bottom, FlareSizes.spacing2xs)
                .allowsHitTesting(false)
            }
        }
        .background(RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
            .fill(focused ? colors.bgPrimary : colors.bgSecondary))
        .overlay(
            RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
                .stroke(fieldError != nil ? colors.error : focused ? colors.borderSelected : colors.borderPrimary, lineWidth: 1)
        )
        .flareFocusHalo(focused, cornerRadius: FlareSizes.radiusLg, color: colors.focusRing)
        .opacity(disabled ? FlareOpacity.disabled : 1)
        .animation(FlareMotion.fastAnimation, value: focused)
    }
}

// MARK: - Stepper

/// Custom −/+ stepper matching the kit look (not SwiftUI's `Stepper`).
/// Spec: Form/Stepper (`StepperView`). Ref: packages/vue-im-ui `FlareStepper.vue`.
public struct StepperView: View {
    @Binding private var value: Double
    private let min: Double
    private let max: Double
    private let step: Double
    private let size: FlareControlSize
    private let readonly: Bool
    private let disabled: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(value: Binding<Double>, min: Double = 0, max: Double = .infinity, step: Double = 1,
                size: FlareControlSize = .md, readonly: Bool = false, disabled: Bool = false) {
        self._value = value; self.min = min; self.max = max; self.step = step
        self.size = size; self.readonly = readonly; self.disabled = disabled
    }

    private var canDec: Bool { !disabled && value > min }
    private var canInc: Bool { !disabled && value < max }
    private var fieldWidth: CGFloat { size == .lg ? 52 : 44 }

    private func clamp(_ n: Double) -> Double { Swift.min(max, Swift.max(min, n)) }
    private func set(_ n: Double) {
        let next = clamp(n)
        if next != value { value = next }
    }

    /// Trim a trailing ".0" so integer-valued steppers read cleanly.
    private var display: String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: 0) {
            button(colors, icon: "remove", label: strings.decrease, enabled: canDec) { set(value - step) }
            Text(display)
                .font(.system(size: size.font))
                .monospacedDigit()
                .foregroundColor(colors.textPrimary)
                .frame(width: fieldWidth, height: size.height)
            button(colors, icon: "add", label: strings.increase, enabled: canInc) { set(value + step) }
        }
        .background(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).fill(colors.bgSecondary))
        .overlay(
            RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
                .stroke(colors.borderPrimary, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusLg))
        .opacity(disabled ? FlareOpacity.disabled : 1)
    }

    /// A −/+ key: the kit icon `icon`, named `label`. The key keeps the stepper box's size; its 44pt
    /// target reaches past the box, away from the other key.
    @ViewBuilder
    private func button(_ colors: FlareColors, icon: String, label: String, enabled: Bool,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: flareIconSymbol(icon))
                .font(.system(size: size.stepperGlyph, weight: .medium))
                .foregroundColor(enabled ? colors.textSecondary : colors.textTertiary)
                .frame(width: size.square, height: size.height)
                .flareTouchTarget()
        }
        .buttonStyle(.plain)
        .flareCompactLayout(width: size.square, height: size.height)
        .disabled(!enabled)
        .opacity(!disabled && !enabled ? FlareOpacity.disabled : 1)
        .accessibilityLabel(label)
    }
}

// MARK: - Slider

/// Range slider with a brand-gradient active track and an optional value bubble.
/// Spec: Form/Slider (`SliderView`). Ref: packages/vue-im-ui `FlareSlider.vue`.
public struct SliderView: View {
    @Binding private var value: Double
    private let min: Double
    private let max: Double
    private let step: Double
    private let showValue: Bool
    private let disabled: Bool
    @State private var dragging = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    private let thumb: CGFloat = 18
    private let trackH: CGFloat = 6

    public init(value: Binding<Double>, min: Double = 0, max: Double = 100, step: Double = 1,
                showValue: Bool = false, disabled: Bool = false) {
        self._value = value; self.min = min; self.max = max; self.step = step
        self.showValue = showValue; self.disabled = disabled
    }

    private var pct: Double {
        let span = max - min
        guard span > 0 else { return 0 }
        return Swift.min(1, Swift.max(0, (value - min) / span))
    }

    private func snap(_ raw: Double) -> Double {
        guard step > 0 else { return Swift.min(max, Swift.max(min, raw)) }
        let stepped = (raw / step).rounded() * step
        return Swift.min(max, Swift.max(min, stepped))
    }

    private var display: String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        GeometryReader { geo in
            let w = geo.size.width
            let travel = Swift.max(0, w - thumb)
            let thumbX = travel * CGFloat(pct)
            ZStack(alignment: .leading) {
                // Base track
                Capsule().fill(colors.borderHover)
                    .frame(height: trackH)
                // Active (brand-gradient) fill
                Capsule()
                    .fill(LinearGradient(colors: [colors.primary, colors.primary.opacity(0.82)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: thumbX + thumb / 2, height: trackH)
                // Thumb
                Circle()
                    .fill(Color.white)
                    .frame(width: thumb, height: thumb)
                    .overlay(Circle().stroke(colors.primary, lineWidth: 2))
                    .shadow(color: Color.black.opacity(0.24), radius: 2, y: 1)
                    .scaleEffect(dragging ? 1.14 : 1)
                    .offset(x: thumbX)
                    .overlay(alignment: .top) {
                        if showValue && dragging {
                            Text(display)
                                .font(.system(size: FlareSizes.fontSizeSm))
                                .monospacedDigit()
                                .foregroundColor(.white)
                                .padding(.horizontal, FlareSizes.spacingSm)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusSm).fill(colors.primary))
                                .fixedSize()
                                .offset(x: thumbX, y: -(thumb + 6))
                                .allowsHitTesting(false)
                        }
                    }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        guard !disabled, travel > 0 else { return }
                        dragging = true
                        let ratio = Swift.min(1, Swift.max(0, (g.location.x - thumb / 2) / travel))
                        value = snap(min + Double(ratio) * (max - min))
                    }
                    .onEnded { _ in dragging = false }
            )
            .animation(.easeOut(duration: 0.12), value: dragging)
        }
        .frame(height: 28)
        .opacity(disabled ? FlareOpacity.disabled : 1)
    }
}

// MARK: - Rating

/// Star rating row. Spec: Form/Rating (`RatingView`). Ref: packages/vue-im-ui `FlareRating.vue`.
/// Uses SF Symbols `star.fill` / `star`; gold = `colors.warning`.
///
/// While it can be changed, every star is a button with a 44pt target, named by its value, and the
/// star equal to the rating is selected. Read-only or disabled, the row is one element whose value is
/// the rating out of `count`.
public struct RatingView: View {
    @Binding private var value: Int
    private let count: Int
    private let size: CGFloat
    private let readonly: Bool
    private let clearable: Bool
    private let disabled: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(value: Binding<Int>, count: Int = 5, size: CGFloat = 24, readonly: Bool = false,
                clearable: Bool = false, disabled: Bool = false) {
        self._value = value; self.count = count; self.size = size; self.readonly = readonly
        self.clearable = clearable; self.disabled = disabled
    }

    private var interactive: Bool { !disabled && !readonly }

    private func pick(_ n: Int) {
        guard interactive else { return }
        value = (clearable && value == n) ? 0 : n
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let stars = Swift.max(1, count)
        // Interactive stars are 44pt targets side by side; read-only stars keep the compact row.
        let row = HStack(spacing: interactive ? 0 : FlareSizes.spacingXs) {
            ForEach(1...stars, id: \.self) { n in
                if interactive {
                    Button { pick(n) } label: { star(n, colors).flareTouchTarget() }
                        .buttonStyle(.plain)
                        .accessibilityLabel(strings.ratingStar(n))
                        .accessibilityAddTraits(n == value ? .isSelected : [])
                } else {
                    star(n, colors)
                }
            }
        }
        .opacity(disabled ? FlareOpacity.disabled : 1)
        .animation(.easeOut(duration: 0.12), value: value)
        if interactive {
            row.accessibilityElement(children: .contain).accessibilityLabel(strings.rating)
        } else {
            row.accessibilityElement(children: .ignore)
                .accessibilityLabel(strings.rating)
                .accessibilityValue("\(value)/\(stars)")
        }
    }

    private func star(_ n: Int, _ colors: FlareColors) -> some View {
        Image(systemName: n <= value ? "star.fill" : flareIconSymbol("star"))
            .font(.system(size: size))
            .foregroundColor(n <= value ? colors.warningText : colors.borderHover)
    }
}

/// A 24-hour HH:mm field. The two scrolling columns keep a draft until confirmation.
public struct TimePickerView: View {
    @Binding private var value: String
    private let placeholder: String?
    private let size: FlareControlSize
    private let minuteStep: Int
    private let title: String?
    private let disabled: Bool
    private let cancelLabel: String?
    private let confirmLabel: String?
    @State private var open = false
    @Environment(\.flareStrings) private var strings

    public init(value: Binding<String>, placeholder: String? = nil, size: FlareControlSize = .md,
                minuteStep: Int = 5, title: String? = nil, disabled: Bool = false,
                cancelLabel: String? = nil, confirmLabel: String? = nil) {
        self._value = value; self.placeholder = placeholder; self.size = size
        self.minuteStep = minuteStep; self.title = title; self.disabled = disabled
        self.cancelLabel = cancelLabel; self.confirmLabel = confirmLabel
    }

    public var body: some View {
        FlarePickerTrigger(open: $open, title: title ?? placeholder ?? strings.selectTime,
                           value: value.isEmpty ? nil : value, placeholder: placeholder,
                           icon: "clock", minWidth: FlareSizes.componentTimeFieldMinWidth, size: size, disabled: disabled) {
            TimePickerSheet(value: $value, minuteStep: minuteStep, cancelLabel: cancelLabel ?? strings.cancel,
                            confirmLabel: confirmLabel ?? strings.confirm, onClose: { open = false })
        }
    }
}

/// A YYYY-MM-DD field with inclusive optional bounds. Choosing a day commits immediately.
public struct DatePickerView: View {
    @Binding private var value: String
    private let placeholder: String?
    private let size: FlareControlSize
    private let min: String?
    private let max: String?
    private let title: String?
    private let disabled: Bool
    private let cancelLabel: String?
    private let todayLabel: String?
    @State private var open = false
    @Environment(\.flareStrings) private var strings

    public init(value: Binding<String>, placeholder: String? = nil, size: FlareControlSize = .md,
                min: String? = nil, max: String? = nil, title: String? = nil, disabled: Bool = false,
                cancelLabel: String? = nil, todayLabel: String? = nil) {
        self._value = value; self.placeholder = placeholder; self.size = size
        self.min = min; self.max = max; self.title = title; self.disabled = disabled
        self.cancelLabel = cancelLabel; self.todayLabel = todayLabel
    }

    public var body: some View {
        FlarePickerTrigger(open: $open, title: title ?? placeholder ?? strings.selectDate,
                           value: value.isEmpty ? nil : value, placeholder: placeholder,
                           icon: "calendar", minWidth: FlareSizes.componentDateFieldMinWidth, size: size, disabled: disabled) {
            DatePickerSheet(value: $value, min: min, max: max, cancelLabel: cancelLabel ?? strings.cancel,
                            todayLabel: todayLabel ?? strings.today, onClose: { open = false })
        }
    }
}
