import SwiftUI

/// Gregorian wire dates and the local day boundaries shared by search and the pickers.
struct FlarePickerDates {
    static var calendar: Calendar { Calendar(identifier: .gregorian) }
    let selected: Date?
    let lower: Date?
    let upper: Date?
    let today: Date

    init(value: String, min: String?, max: String?, today: Date = Date()) {
        selected = Self.parse(value)
        lower = min.flatMap(Self.parse)
        upper = max.flatMap(Self.parse)
        self.today = Self.calendar.startOfDay(for: today)
    }

    static func parse(_ value: String) -> Date? {
        dayStartMs(value).map { Date(timeIntervalSince1970: Double($0) / 1000) }
    }

    static func format(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return "" }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    func enabled(_ date: Date) -> Bool {
        if let lower, date < lower { return false }
        if let upper, date > upper { return false }
        return true
    }

    func clamped(_ date: Date) -> Date {
        if let lower, date < lower { return lower }
        if let upper, date > upper { return upper }
        return date
    }

    static func monthStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }

    /// Flutter's calendar starts on Sunday, even where the locale starts a week on Monday.
    static func cells(in month: Date) -> [Date?] {
        let calendar = Self.calendar
        let first = monthStart(month)
        let leading = calendar.component(.weekday, from: first) - 1
        guard let days = calendar.range(of: .day, in: .month, for: first) else { return [] }
        var cells = [Date?](repeating: nil, count: leading)
        for day in days {
            cells.append(calendar.date(byAdding: .day, value: day - 1, to: first).map { calendar.startOfDay(for: $0) })
        }
        return cells
    }
}

/// One tap chooses a day. Month navigation and cancellation never change the binding.
struct DatePickerSheet: View {
    @Binding var value: String
    let dates: FlarePickerDates
    let cancelLabel: String
    let todayLabel: String
    let onClose: () -> Void
    @State private var month: Date
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var fontSize = FlareSizes.fontSizeLg

    init(value: Binding<String>, min: String?, max: String?,
         cancelLabel: String, todayLabel: String, onClose: @escaping () -> Void) {
        let dates = FlarePickerDates(value: value.wrappedValue, min: min, max: max)
        self.dates = dates
        _value = value
        _month = State(initialValue: FlarePickerDates.monthStart(dates.clamped(dates.selected ?? dates.today)))
        self.cancelLabel = cancelLabel
        self.todayLabel = todayLabel
        self.onClose = onClose
    }

    private var calendar: Calendar {
        var result = FlarePickerDates.calendar
        result.locale = locale
        return result
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let weekdays = calendar.veryShortStandaloneWeekdaySymbols
        let columns = Array(repeating: GridItem(.flexible(), spacing: FlareSizes.spacing3xs), count: weekdays.count)
        let today = dates.clamped(dates.today)
        VStack(spacing: FlareSizes.spacingXs) {
            HStack(spacing: FlareSizes.spacingSm) {
                IconButtonView(icon: "chevron-left", accessibilityLabel: strings.previousMonth) { navigate(-1) }
                Text(month, format: .dateTime.year().month(.wide).locale(locale))
                    .font(.system(size: fontSize, weight: .semibold))
                    .foregroundColor(colors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                IconButtonView(icon: "chevron-right", accessibilityLabel: strings.nextMonth) { navigate(1) }
            }
            LazyVGrid(columns: columns, spacing: FlareSizes.spacing3xs) {
                ForEach(weekdays.indices, id: \.self) { index in
                    Text(weekdays[index])
                        .font(.system(size: FlareSizes.fontSizeSm, weight: .medium))
                        .foregroundColor(colors.textTertiary)
                        .accessibilityHidden(true)
                }
                ForEach(Array(FlarePickerDates.cells(in: month).enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayButton(date, colors)
                    } else {
                        Color.clear.accessibilityHidden(true)
                    }
                }
            }
            FlarePickerFooter(cancelLabel: cancelLabel, actionLabel: todayLabel, onCancel: onClose,
                              onAction: { pick(today) }, actionDisabled: !dates.enabled(today))
                .padding(.top, FlareSizes.spacingSm)
        }
        .padding(.horizontal, FlareSizes.spacingMd)
        .padding(.bottom, FlareSizes.spacing2sm)
    }

    private func dayButton(_ date: Date, _ colors: FlareColors) -> some View {
        let selected = date == dates.selected
        let today = date == dates.today
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
        return Button { pick(date) } label: {
            Text(String(calendar.component(.day, from: date)))
                .font(.system(size: fontSize, weight: selected || today ? .semibold : .regular))
                .monospacedDigit()
                .foregroundColor(selected ? .white : today ? colors.primaryText : colors.textPrimary)
                .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTargetMin)
                .background {
                    if selected { shape.fill(colors.primary.gradient) }
                    else if today { shape.stroke(colors.primary, lineWidth: 1) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(FlareButtonFeedbackStyle())
        .disabled(!dates.enabled(date))
        .accessibilityLabel(Text(date, format: .dateTime.year().month().day().weekday().locale(locale)))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func navigate(_ step: Int) {
        if let next = calendar.date(byAdding: .month, value: step, to: month) {
            month = FlarePickerDates.monthStart(next)
        }
    }

    private func pick(_ date: Date) {
        guard dates.enabled(date) else { return }
        value = FlarePickerDates.format(date)
        onClose()
    }
}
