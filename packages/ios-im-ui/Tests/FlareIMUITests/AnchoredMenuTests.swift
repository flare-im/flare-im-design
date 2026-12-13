import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class AnchoredMenuTests: XCTestCase {
    private let trigger = CGRect(x: 218, y: 16, width: 48, height: 48)
    private let size = CGSize(width: 360, height: 480)

    func testTrailingAlignmentFlipsVerticallyAndRespectsLayoutDirection() {
        let ideal = CGSize(width: 160, height: 144)
        func place(_ anchor: CGRect, _ direction: LayoutDirection = .leftToRight) -> CGRect {
            AnchoredMenuPlacement(target: .actions, trigger: anchor, size: size, ideal: ideal, direction: direction).frame
        }
        XCTAssertEqual(place(trigger).maxX, trigger.maxX)
        XCTAssertEqual(place(trigger).minY, trigger.maxY + FlareSizes.spacingXs)
        let bottom = trigger.offsetBy(dx: -120, dy: 360)
        XCTAssertEqual(place(bottom).maxY, bottom.minY - FlareSizes.spacingXs)
        XCTAssertEqual(place(bottom, .rightToLeft).minX, bottom.minX)
        XCTAssertEqual(place(trigger, .rightToLeft).maxX, size.width - FlareSizes.spacingSm)
    }

    func testCallDevicePanelStaysOverItsKeyAndInsideTheWindow() {
        let device = AnchoredMenuTarget.devices(.speaker)
        let ideal = CGSize(width: FlareSizes.componentCallDevicePanelWidth, height: 800)
        let button = trigger.offsetBy(dx: -62, dy: 320)
        let centered = AnchoredMenuPlacement(target: device, trigger: button, size: size,
                                             ideal: ideal, direction: .leftToRight).frame
        XCTAssertEqual(centered.midX, button.midX)
        XCTAssertEqual(centered.maxY, button.minY - FlareSizes.spacingSm)
        XCTAssertEqual(centered.minY, FlareSizes.spacingMd)
        let compact = AnchoredMenuPlacement(target: device, trigger: button, size: CGSize(width: 250, height: 400),
                                            ideal: ideal, direction: .leftToRight).frame
        XCTAssertEqual(compact.minX, FlareSizes.spacingMd)
        XCTAssertEqual(compact.maxX, 250 - FlareSizes.spacingMd)
    }

    @MainActor
    func testActionTriggerOpensKitRowsEscapeAndSelectionRestoreTheTriggerOnce() throws {
        var shown: AnchoredMenuTarget?
        var focus: [AnchoredMenuTarget] = []
        let control = AnchoredMenuControl(selected: Binding(get: { shown }, set: { shown = $0 }),
                                          restoreFocus: { focus.append($0) })
        var selected: [String] = []
        let menu = ActionMenuView(items: [.init(id: "hidden", label: "Hidden", visible: false),
                                          .init(id: "off", label: "Off", enabled: false),
                                          .init(id: "open", label: "Open")],
                                  accessibilityLabel: "Actions", onSelect: { id in
            XCTAssertNil(shown)
            selected.append(id)
        }) { Text("More") }
        try menu.trigger(control).inspect().find(button: "More").tap()
        XCTAssertEqual(shown, .actions)
        let panel = menu.panel(control)
        let layer = AnchoredMenuLayer(menu: .actions(panel), trigger: trigger, size: size)
        XCTAssertNoThrow(try layer.inspect().find(NavigationRailMenu.self))
        XCTAssertThrowsError(try panel.rows.inspect().find(button: "Off").tap())
        XCTAssertEqual(shown, .actions)
        panel.handle(.escape)
        XCTAssertNil(shown)
        XCTAssertEqual(focus, [.actions])
        XCTAssertTrue(selected.isEmpty)
        try menu.trigger(control).inspect().find(button: "More").tap()
        panel.handle(.enter)
        panel.handle(.enter)
        XCTAssertEqual(selected, ["open"])
        XCTAssertEqual(focus, [.actions, .actions])
    }

    @MainActor
    func testDeviceTriggerOpensOnlyItsOwnKitListAndReturnsFocusOnDismissAndSelect() throws {
        var shown: AnchoredMenuTarget?
        var focus: [AnchoredMenuTarget] = []
        let control = AnchoredMenuControl(selected: Binding(get: { shown }, set: { shown = $0 }),
                                          restoreFocus: { focus.append($0) })
        var selected: [String] = []
        let copy = FlareStrings()
        let bar = CallControlsView(speakerPicker: true, mode: .audio, onToggleMute: {}, devices: { kind, close in
            let group = FlareCallDeviceGroup(kind: kind, label: copy.speaker, selectedId: "one",
                                              devices: [.init(id: "one", label: "First"),
                                                        .init(id: "one", label: "Duplicate"),
                                                        .init(id: "two", label: "Second", disabled: true)])
            return AnyView(CallDevicePickerView(groups: [group], permission: .available, permissionText: "Ready",
                                                onSelect: { _, id in selected.append(id); close() }))
        })
        let buttons = try bar.controls(control).inspect()
        try buttons.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == copy.speaker }).tap()
        XCTAssertEqual(shown, .devices(.speaker))
        XCTAssertNil(bar.deviceMenu(.microphone, control))
        let list = try XCTUnwrap(bar.deviceMenu(.speaker, control))
        let layer = AnchoredMenuLayer(menu: list, trigger: trigger, size: size)
        let picker = try layer.inspect().find(CallDevicePickerView.self)
        XCTAssertThrowsError(try picker.find(ViewType.Picker.self))
        XCTAssertThrowsError(try picker.find(text: "Duplicate"))
        XCTAssertThrowsError(try picker.find(text: "Ready"))
        XCTAssertThrowsError(try picker.find(button: "Second").tap())
        try picker.find(button: "First").tap()
        XCTAssertEqual(selected, ["one"])
        XCTAssertEqual(focus, [.devices(.speaker)])
        XCTAssertNil(shown)
        let microphone = try buttons.find(ViewType.VStack.self, where: {
            _ = try $0.simultaneousGesture(LongPressGesture.self)
            _ = try $0.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == copy.microphone })
            return true
        })
        try microphone.simultaneousGesture(LongPressGesture.self).callOnEnded(value: true)
        XCTAssertEqual(shown, .devices(.microphone))
        list.dismiss()
        XCTAssertEqual(shown, .devices(.microphone))
        try XCTUnwrap(bar.deviceMenu(.microphone, control)).dismiss()
        XCTAssertNil(shown)
        XCTAssertEqual(focus, [.devices(.speaker), .devices(.microphone)])
    }

    @MainActor
    func testBusyAndUnavailableDevicesDoNotDispatch() throws {
        for permission in [FlareCapabilityState.available, .denied] {
            let group = FlareCallDeviceGroup(kind: .speaker, label: "Audio", devices: [.init(id: "a", label: "A")],
                                              busy: permission == .available)
            let picker = CallDevicePickerView(groups: [group], permission: permission, permissionText: "Permission",
                                              placeholder: "Choose", onSelect: { _, _ in XCTFail() })
            XCTAssertNoThrow(try picker.inspect().find(text: "Choose"))
            XCTAssertTrue(try picker.inspect().find(button: "A").isDisabled())
        }
    }
}
