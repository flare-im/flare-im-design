import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class PickerPanelTests: XCTestCase {
    private let strings = FlareStrings()

    @MainActor
    func testFieldsAndSearchUseKitPanelTriggers() throws {
        let date = DatePickerView(value: .constant("2024-02-29"))
        let time = TimePickerView(value: .constant("23:58"))
        let select = SelectView(options: [], selection: .constant(""), disabled: true)
        let search = SearchDateRangeFilterView(value: FlareSearchTimeRange(), customActive: true, onChange: { _ in })
        XCTAssertNoThrow(try date.inspect().find(FlarePickerTrigger<DatePickerSheet>.self))
        XCTAssertNoThrow(try time.inspect().find(FlarePickerTrigger<TimePickerSheet>.self))
        XCTAssertEqual(try search.inspect().findAll(DatePickerView.self).count, 2)
        let disabled = try select.inspect().find(FlarePickerTrigger<SelectSheet>.self)
        XCTAssertThrowsError(try disabled.find(ViewType.Button.self).tap())
        XCTAssertFalse(try disabled.actualView().shouldRestoreFocus)
    }

    @MainActor
    func testEmptyPickerFieldsUseTheirOwnMinimumWidths() throws {
        let date = DatePickerView(value: .constant(""), placeholder: "")
        let time = TimePickerView(value: .constant(""), placeholder: "")
        let select = SelectView(options: [], selection: .constant(""), placeholder: "")
        let dateField = try date.inspect().find(FlarePickerTrigger<DatePickerSheet>.self).actualView()
        let timeField = try time.inspect().find(FlarePickerTrigger<TimePickerSheet>.self).actualView()
        let selectField = try select.inspect().find(FlarePickerTrigger<SelectSheet>.self).actualView()
        XCTAssertEqual(dateField.minWidth, FlareSizes.componentDateFieldMinWidth)
        XCTAssertEqual(timeField.minWidth, FlareSizes.componentTimeFieldMinWidth)
        XCTAssertEqual(selectField.minWidth, FlareSizes.componentSelectFieldMinWidth)
    }

    @MainActor
    func testPanelOpensSelectsOrDismissesBackToItsTrigger() throws {
        var open = false
        var value = "a"
        let trigger = FlarePickerTrigger(open: Binding(get: { open }, set: { open = $0 }), title: strings.select,
                                         value: value, placeholder: nil, icon: nil,
                                         minWidth: FlareSizes.componentSelectFieldMinWidth, size: .md, disabled: false) {
            SelectSheet(options: [
                FlareSelectOption(value: "a", label: "A"),
                FlareSelectOption(value: "b", label: "B"),
                FlareSelectOption(value: "c", label: "C", disabled: true),
            ], selection: Binding(get: { value }, set: { value = $0 }), onClose: { open = false })
        }
        let button = try trigger.inspect().find(ViewType.Button.self)
        try button.tap()
        XCTAssertTrue(open)
        XCTAssertFalse(trigger.shouldRestoreFocus)
        let presenter = try button.modifier(FlareSheetLayerPresenter<SelectSheet>.self).actualView()
        XCTAssertEqual(presenter.presentation, .sheet)
        XCTAssertNotNil(presenter.onDismiss)
        let list = try presenter.sheetContent().inspect()
        XCTAssertThrowsError(try list.find(button: "C").tap())
        XCTAssertTrue(open)
        XCTAssertEqual(value, "a")
        try list.find(button: "B").tap()
        XCTAssertFalse(open)
        XCTAssertTrue(trigger.shouldRestoreFocus)
        XCTAssertEqual(value, "b")
        try button.tap()
        XCTAssertTrue(open)
        presenter.isPresented = false
        XCTAssertTrue(trigger.shouldRestoreFocus)
        XCTAssertEqual(value, "b")
    }

    func testHourAndMinuteDraftSnapsToActualOptionsAndNeverWrapsToZero() {
        XCTAssertEqual(FlareTimeDraft(value: "23:59", minuteStep: 5).value, "23:55")
        XCTAssertEqual(FlareTimeDraft(value: "17:15", minuteStep: 10).value, "17:10")
        XCTAssertEqual(FlareTimeDraft(value: "03:59", minuteStep: 7).value, "03:56")
        XCTAssertEqual(FlareTimeDraft(value: "", minuteStep: 0).minutes, Array(0..<60))
        XCTAssertEqual(FlareTimeDraft(value: "", minuteStep: 90).minutes, [0, 30])
        XCTAssertEqual(FlareTimeDraft.hours, Array(0..<24))
    }

    @MainActor
    func testTimeColumnsStageChoicesUntilConfirmAndCancelDiscardsThem() throws {
        var value = "01:56"
        var closed = 0
        var draft = FlareTimeDraft(value: value, minuteStep: quietHoursMinuteStep)
        let column = FlareTimeColumn(items: draft.minutes,
                                     selection: Binding(get: { draft.minute }, set: { draft.minute = $0 }),
                                     unit: .minutes)
        let cell = try column.inspect().find(text: "35").flexFrame()
        XCTAssertEqual(cell.minWidth, FlareSizes.touchTarget * 2)
        XCTAssertEqual(cell.minHeight, FlareSizes.touchTargetMin)
        try column.inspect().find(button: "35").tap()
        XCTAssertEqual(draft.value, "01:35")
        XCTAssertEqual(value, "01:56")
        let time = TimePickerSheet(value: Binding(get: { value }, set: { value = $0 }), minuteStep: quietHoursMinuteStep,
                                   cancelLabel: strings.cancel, confirmLabel: strings.confirm, onClose: { closed += 1 })
        XCTAssertEqual(try time.inspect().findAll(FlareTimeColumn.self).count, 2)
        let footer = try time.inspect().find(FlarePickerFooter.self)
        let buttons = footer.findAll(ViewType.Button.self)
        XCTAssertEqual(try buttons.map { try $0.labelView().find(ViewType.Text.self).string() }, [strings.cancel, strings.confirm])
        try footer.find(button: strings.cancel).tap()
        XCTAssertEqual(value, "01:56")
        XCTAssertEqual(closed, 1)
        try footer.find(button: strings.confirm).tap()
        XCTAssertEqual(value, "01:55")
        XCTAssertEqual(closed, 2)
    }

    func testGregorianMonthLayoutAndInclusiveBounds() throws {
        let date = try XCTUnwrap(FlarePickerDates.parse("2024-02-29"))
        XCTAssertNil(FlarePickerDates.parse("2023-02-29"))
        let cells = FlarePickerDates.cells(in: date)
        XCTAssertEqual(cells.count, 4 + 29)
        XCTAssertTrue(cells.prefix(4).allSatisfy { $0 == nil })
        XCTAssertEqual(cells.compactMap { $0 }.last, date)
        let dates = FlarePickerDates(value: "", min: "2024-02-28", max: "2024-02-29", today: date)
        XCTAssertEqual(dates.today, date)
        XCTAssertTrue(dates.enabled(date))
        XCTAssertTrue(dates.enabled(try XCTUnwrap(FlarePickerDates.parse("2024-02-28"))))
        XCTAssertFalse(dates.enabled(try XCTUnwrap(FlarePickerDates.parse("2024-03-01"))))
        XCTAssertTrue(dates.enabled(dates.clamped(try XCTUnwrap(FlarePickerDates.parse("2024-01-01")))))
    }

    @MainActor
    func testDaySelectionCommitsOnceWhileDisabledDaysAndCancelLeaveValueAlone() throws {
        var value = "2024-02-28"
        var closed = 0
        let panel = DatePickerSheet(value: Binding(get: { value }, set: { value = $0 }),
                                    min: "2024-02-28", max: "2024-02-29",
                                    cancelLabel: strings.cancel, todayLabel: strings.today, onClose: { closed += 1 })
        let tree = try panel.inspect()
        XCTAssertEqual(tree.findAll(IconButtonView.self).count, 2)
        XCTAssertThrowsError(try tree.find(button: "27").tap())
        XCTAssertEqual(closed, 0)
        let footer = try tree.find(FlarePickerFooter.self)
        XCTAssertNoThrow(try footer.find(button: strings.today))
        try footer.find(button: strings.cancel).tap()
        XCTAssertEqual(closed, 1)
        XCTAssertEqual(value, "2024-02-28")
        try tree.find(button: "29").tap()
        XCTAssertEqual(closed, 2)
        XCTAssertEqual(value, "2024-02-29")
    }

    @MainActor
    func testPluginDateAndTimeChangesRoundTripLocalMinutesAndKeepClear() throws {
        let day = try XCTUnwrap(FlarePickerDates.parse("2024-02-28"))
        let initial = try XCTUnwrap(FlarePickerDates.calendar.date(bySettingHour: 11, minute: 17, second: 18, of: day))
        var changes: [Double?] = []
        let field = PluginDateTimeField(value: initial.timeIntervalSince1970 * 1000,
                                        title: strings.selectDate, size: .md, disabled: false) { changes.append($0) }
        let tree = try field.inspect()
        XCTAssertNoThrow(try tree.find(DatePickerView.self))
        XCTAssertNoThrow(try tree.find(TimePickerView.self))
        field.dayBinding(initial).wrappedValue = "2024-02-29"
        let updated = Date(timeIntervalSince1970: try XCTUnwrap(changes[0]) / 1000)
        XCTAssertEqual(field.dayBinding(updated).wrappedValue, "2024-02-29")
        XCTAssertEqual(field.timeBinding(updated).wrappedValue, "11:17")
        field.timeBinding(updated).wrappedValue = "13:49"
        let edited = Date(timeIntervalSince1970: try XCTUnwrap(changes[1]) / 1000)
        XCTAssertEqual(field.dayBinding(edited).wrappedValue, "2024-02-29")
        XCTAssertEqual(field.timeBinding(edited).wrappedValue, "13:49")
        XCTAssertEqual(FlarePickerDates.calendar.component(.second, from: edited), 0)
        try tree.find(IconButtonView.self).find(ViewType.Button.self).tap()
        XCTAssertEqual(changes.count, 3)
        XCTAssertNil(changes[2])
    }
}
