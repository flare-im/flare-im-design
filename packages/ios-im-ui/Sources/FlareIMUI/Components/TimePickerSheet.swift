import SwiftUI

/// A draft lives only as long as the panel. The closest real step wins, with ties
/// going to the earlier minute just as in FlareTimePicker.
struct FlareTimeDraft {
    static let hours = Array(0..<24)
    let minutes: [Int]
    var hour: Int
    var minute: Int

    init(value: String, minuteStep: Int) {
        let minuteOfDay = parseMinuteOfDay(value)
        let requested = minuteOfDay % 60
        hour = minuteOfDay / 60
        minutes = Array(stride(from: 0, to: 60, by: min(30, max(1, minuteStep))))
        minute = minutes.min { abs(requested - $0) < abs(requested - $1) } ?? .zero
    }

    var value: String { formatMinuteOfDay(hour * 60 + minute) }
}

/// The field and the quiet-hours rows both open these two columns.
struct TimePickerSheet: View {
    @Binding var value: String
    let cancelLabel: String
    let confirmLabel: String
    let onClose: () -> Void
    @State private var draft: FlareTimeDraft
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    init(value: Binding<String>, minuteStep: Int, cancelLabel: String, confirmLabel: String, onClose: @escaping () -> Void) {
        _value = value
        _draft = State(initialValue: FlareTimeDraft(value: value.wrappedValue, minuteStep: minuteStep))
        self.cancelLabel = cancelLabel
        self.confirmLabel = confirmLabel
        self.onClose = onClose
    }

    var body: some View {
        VStack(spacing: FlareSizes.spacing2sm) {
            HStack(spacing: FlareSizes.spacing2xs) {
                FlareTimeColumn(items: FlareTimeDraft.hours, selection: $draft.hour, unit: .hours)
                Text(":")
                    .font(.system(size: FlareSizes.fontSize3xl, weight: .semibold))
                    .foregroundColor(FlareColors.of(scheme, brand: brand).textTertiary)
                    .accessibilityHidden(true)
                FlareTimeColumn(items: draft.minutes, selection: $draft.minute, unit: .minutes)
            }
            FlarePickerFooter(cancelLabel: cancelLabel, actionLabel: confirmLabel, onCancel: onClose, onAction: {
                value = draft.value
                onClose()
            })
            .padding(.horizontal, FlareSizes.spacingXs)
        }
        .padding(.horizontal, FlareSizes.spacingSm)
        .padding(.bottom, FlareSizes.spacing2sm)
    }
}

struct FlareTimeColumn: View {
    let items: [Int]
    @Binding var selection: Int
    let unit: UnitDuration
    private static let visibleRows = 5
    @ScaledMetric(relativeTo: .body) private var fontSize = FlareSizes.fontSize2xl
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.locale) private var locale

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(items, id: \.self) { item in
                        let selected = item == selection
                        Button { selection = item } label: {
                            Text(String(format: "%02d", item))
                                .font(.system(size: fontSize, weight: selected ? .semibold : .regular))
                                .monospacedDigit()
                                .foregroundColor(selected ? colors.primaryText : colors.textSecondary)
                                .frame(minWidth: FlareSizes.touchTarget * 2, minHeight: FlareSizes.touchTargetMin)
                                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
                                    .fill(selected ? colors.bgSelected : .clear))
                                .padding(.vertical, FlareSizes.spacing3xs)
                                .contentShape(Rectangle())
                        }
                        .id(item)
                        .buttonStyle(.plain)
                        .accessibilityLabel(Measurement(value: Double(item), unit: unit)
                            .formatted(.measurement(width: .wide, usage: .asProvided).locale(locale)))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
        .frame(height: CGFloat(Self.visibleRows) * FlareSizes.touchTarget)
    }
}
