import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class AuthShellTests: XCTestCase {
    @MainActor
    func testOptionalTaskCopyAndBackActionShareTheForm() throws {
        var backs = 0
        let shell = FlareAuthShell(product: "Flare IM", title: "Create account", subtitle: "Keep in touch",
                                   eyebrow: "YOUR CONVERSATION SPACE", footer: "Your messages live here.",
                                   backLabel: "Back to sign in", onBack: { backs += 1 }) {
            Text("Account fields")
        }
        let view = try shell.inspect()
        XCTAssertNoThrow(try view.find(text: "Create account"))
        XCTAssertNoThrow(try view.find(text: "YOUR CONVERSATION SPACE"))
        XCTAssertNoThrow(try view.find(text: "Your messages live here."))
        XCTAssertNoThrow(try view.find(text: "Account fields"))
        try view.find(ViewType.Button.self).tap()
        XCTAssertEqual(backs, 1)
    }

    func testAuthLayoutRespondsToSizeAndScale() {
        func layout(_ width: CGFloat, _ height: CGFloat, scale: CGFloat = 1, registering: Bool = false) -> FlareAuthLayout {
            FlareAuthLayout(size: CGSize(width: width, height: height), scale: scale, registering: registering)
        }
        XCTAssertTrue(layout(900, 740).wide)
        XCTAssertFalse(layout(899, 740).wide)
        XCTAssertFalse(layout(1440, 900, scale: 2).wide)
        XCTAssertTrue(layout(390, 844, scale: 2).stackAction)
        XCTAssertTrue(layout(320, 568).stackAction)
        XCTAssertFalse(layout(390, 844).stackAction)
        XCTAssertEqual(layout(390, 844).logoGap, 58)
        XCTAssertEqual(layout(390, 844).fieldGap, 20)
        XCTAssertEqual(layout(390, 844, registering: true).fieldGap, 14)
        XCTAssertEqual(layout(1440, 680, registering: true).fieldGap, 11)
        XCTAssertEqual(layout(390, 360).logoGap, 18)
        XCTAssertEqual(layout(390, 360).submitGap, 16)
    }

    @MainActor
    func testTheCodeActionIsPartOfTheInputAndOnlyTheButtonInvokesIt() throws {
        var sent = 0
        let copy = FlareAppStrings.zhCN
        let field = InputView(text: .constant(""), placeholder: copy.authCodePlaceholder,
                              suffix: ButtonView(label: copy.authCodeGet, variant: .text,
                                                 appearance: .text) { sent += 1 })
        let button = try field.inspect().find(ViewType.Button.self)
        XCTAssertNoThrow(try button.find(text: copy.authCodeGet))
        XCTAssertEqual(sent, 0)
        try button.tap()
        XCTAssertEqual(sent, 1)
    }

    #if os(macOS)
    private final class Measurement: ObservableObject {
        @Published var focusRequest = 0
        var frame: CGRect = .zero
        var account: CGRect = .zero
        var button: CGRect = .zero
        var code: CGRect = .zero
    }

    private enum Scene: String, CaseIterable {
        case login, register, invite, code, error, success
        var registering: Bool { self == .register || self == .invite || self == .code }
        var focus: Bool { self == .error || self == .success }
    }

    private struct Form: View {
        let scene: Scene
        let copy: FlareAppStrings
        @ObservedObject var measurement: Measurement
        @Environment(\.flareAuthLayout) private var layout

        private func measure(_ property: ReferenceWritableKeyPath<Measurement, CGRect>) -> some View {
            GeometryReader { proxy in
                let rect = proxy.frame(in: .named("auth-test"))
                Color.clear
                    .task(id: rect) { measurement[keyPath: property] = rect }
            }
        }

        var body: some View {
            VStack(spacing: 0) {
                VStack(spacing: layout.fieldGap) {
                    FormFieldView(label: copy.authAccountLabel, required: true) {
                        InputView(text: .constant(scene.focus ? "linxia07" : ""), placeholder: copy.authAccountPlaceholder)
                            .background(measure(\.account))
                    }
                    if scene.registering { registrationFields }
                    passwordFields
                    if scene == .error { StatusBannerView(text: copy.authInvalidCredentials, tone: .danger) }
                }
                ButtonView(label: scene.registering ? copy.authSubmitRegister : copy.authSubmitLogin,
                           size: .lg, disabled: true, block: true) {}
                    .background(measure(\.button))
                    .padding(.top, layout.submitGap)
                layout.footer(prompt: scene.registering ? copy.authHaveAccountPrompt : copy.authCreateAccountPrompt,
                              actionLabel: scene.registering ? copy.authSignInNow : copy.authCreateAccount,
                              disabled: false) {}
            }
            .background(measure(\.frame))
        }

        @ViewBuilder private var registrationFields: some View {
            FormFieldView(label: copy.authNicknameLabel) {
                InputView(text: .constant(""), placeholder: copy.authNicknamePlaceholder)
            }
            if scene == .invite {
                InviteCodeFieldView(text: .constant("F8X2M9"), mode: .required,
                                    checkResult: FlareInviteCodeCheckResult(valid: true, inviterDisplayName: "唐*"),
                                    onScan: {})
            }
            if scene == .code {
                FormFieldView(label: copy.authCodeLabel, required: true) {
                    InputView(text: .constant(""), placeholder: copy.authCodePlaceholder,
                              suffix: ButtonView(label: copy.authCodeGet, variant: .text, disabled: true, appearance: .text) {})
                        .background(measure(\.code))
                }
            }
        }

        @ViewBuilder private var passwordFields: some View {
            FormFieldView(label: scene.registering ? copy.authPasswordNewLabel : copy.authPasswordLabel, required: true) {
                InputView(text: .constant(""),
                          placeholder: scene.registering ? copy.authPasswordRange(min: 6, max: 128) : copy.authPasswordPlaceholder,
                          secure: true, revealable: true, focusRequest: measurement.focusRequest)
            }
            if scene.registering {
                FormFieldView(label: copy.authPasswordConfirmLabel, required: true) {
                    InputView(text: .constant(""), placeholder: copy.authPasswordConfirmPlaceholder,
                              secure: true, revealable: true)
                }
            }
        }
    }

    private final class AuthWindow: NSWindow {
        override var backingScaleFactor: CGFloat { 1 }
        override var canBecomeKey: Bool { true }
    }

    @MainActor
    private func render(width: CGFloat, height: CGFloat, scene: Scene = .login, dark: Bool = false,
                        largeText: Bool = false, copy: FlareAppStrings = .zhCN) throws -> Measurement {
        _ = NSApplication.shared
        let measurement = Measurement()
        let shell = FlareAuthShell(
            product: copy.authBrandProduct, title: scene.registering ? copy.authTitleRegister : copy.authTitleLogin,
            subtitle: scene.registering ? copy.authSubtitleRegister : copy.authSubtitleLogin,
            registering: scene.registering, headline: copy.authBrandHeadline, description: copy.authBrandDescription,
            notice: scene == .success ? { AnyView(StatusBannerView(text: copy.authRegisterSuccess, tone: .success)) } : nil
        ) { Form(scene: scene, copy: copy, measurement: measurement) }
            .environment(\.colorScheme, dark ? .dark : .light)
            .environment(\.dynamicTypeSize, largeText ? .accessibility3 : .large)
            .environment(\.displayScale, 1)
            .flareStrings(copy.localeTag == "en-US" ? .english : FlareStrings())
            .coordinateSpace(name: "auth-test")
        let size = CGSize(width: width, height: height)
        let host = NSHostingView(rootView: shell.frame(width: width, height: height))
        let window = AuthWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                                backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.colorSpace = .sRGB
        window.contentView = host
        host.setFrameSize(size)
        defer { window.close() }
        if scene.focus { window.makeKeyAndOrderFront(nil) } else { window.orderBack(nil) }
        host.layoutSubtreeIfNeeded()
        let deadline = Date().addingTimeInterval(1)
        repeat {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            host.layoutSubtreeIfNeeded()
        } while (measurement.frame.isEmpty || measurement.button.isEmpty) && Date() < deadline
        if scene.focus {
            // Trigger the host request after presentation, like an async result.
            // Allow SwiftUI to commit first responder and animate the field stroke.
            measurement.focusRequest += 1
            RunLoop.main.run(until: Date().addingTimeInterval(0.35))
            host.layoutSubtreeIfNeeded()
        }
        if let destination = ProcessInfo.processInfo.environment["FLARE_AUTH_SNAPSHOT_DIR"] {
            let name = "ios-\(Int(width))x\(Int(height))-\(dark ? "dark" : "light")-\(scene.rawValue).png"
            try save(host, to: URL(fileURLWithPath: destination).appendingPathComponent(name))
        }
        return measurement
    }

    @MainActor
    private func save(_ host: NSView, to destination: URL) throws {
        let display = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width), pixelsHigh: Int(host.bounds.height),
            bitsPerSample: display.bitsPerSample, samplesPerPixel: display.samplesPerPixel,
            hasAlpha: display.hasAlpha, isPlanar: false, colorSpaceName: display.colorSpaceName,
            bytesPerRow: 0, bitsPerPixel: 0)?.retagging(with: display.colorSpace))
        bitmap.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try png.write(to: destination)
    }

    @MainActor
    func testDesktopFormKeepsAReadableWidthBesideTheBrandPanel() throws {
        let measurement = try render(width: 1440, height: 900)
        XCTAssertEqual(measurement.frame.width, FlareSizes.authFormMaxWidth, accuracy: 0.5)
        XCTAssertEqual(measurement.frame.midX, 1440 * 0.72, accuracy: 1)
        XCTAssertGreaterThan(measurement.frame.minY, 100)
        XCTAssertLessThan(measurement.frame.maxY, 900)
    }

    @MainActor
    func testPhoneStartsNearTheSafeTopAndDoesNotOverflowHorizontally() throws {
        let measurement = try render(width: 320, height: 640)
        XCTAssertEqual(measurement.frame.width, 288, accuracy: 1)
        XCTAssertLessThanOrEqual(measurement.frame.maxX, 320)
        XCTAssertEqual(measurement.frame.minX, FlareSizes.spacingLg, accuracy: 1)
        XCTAssertLessThan(measurement.frame.minY, 360)
    }

    @MainActor
    func testDarkShortPhoneWithAccessibleTextKeepsTheFormInsideItsWidth() throws {
        let measurement = try render(width: 390, height: 360, scene: .code, dark: true, largeText: true, copy: .enUS)
        XCTAssertGreaterThan(measurement.frame.width, 200)
        XCTAssertGreaterThanOrEqual(measurement.frame.minX, 0)
        XCTAssertLessThanOrEqual(measurement.frame.maxX, 390)
        XCTAssertGreaterThan(measurement.frame.height, 360)
        let narrow = try render(width: 320, height: 568, scene: .code, largeText: true)
        XCTAssertLessThanOrEqual(narrow.frame.maxX, 320)
        XCTAssertGreaterThanOrEqual(narrow.code.height, FlareAuthLayout.controlHeight + FlareSizes.touchTarget)
    }

    @MainActor
    func testDoubleSizeCodeFormStacksTheActionAndKeepsItsWidth() {
        // macOS does not apply the iOS Dynamic Type multipliers. Exercise the
        // exact 200% scale independently of the system typography settings.
        let layout = FlareAuthLayout(size: CGSize(width: 320, height: 568), scale: 2, registering: true)
        let content = Form(scene: .code, copy: .enUS, measurement: Measurement())
            .environment(\.flareAuthLayout, layout)
            .flareStrings(.english)
            .frame(width: 288)
        let host = NSHostingView(rootView: content)
        XCTAssertEqual(host.fittingSize.width, 288, accuracy: 1)
        XCTAssertGreaterThan(host.fittingSize.height, 750)
    }

    @MainActor
    func testAuthScenesShareFieldAndActionGeometry() throws {
        for (width, height) in [(390.0, 844.0), (1440.0, 900.0)] {
            for dark in [false, true] {
                for scene in Scene.allCases {
                    let m = try render(width: width, height: height, scene: scene, dark: dark)
                    XCTAssertEqual(m.account.width, width == 390 ? 342 : 420, accuracy: 1)
                    XCTAssertEqual(m.account.height, 50, accuracy: 1)
                    XCTAssertEqual(m.button.height, 50, accuracy: 1)
                    XCTAssertEqual(m.button.width, m.account.width, accuracy: 1)
                    XCTAssertLessThanOrEqual(m.frame.maxY, height)
                    if scene == .code { XCTAssertEqual(m.code.height, 50, accuracy: 1) }
                    if width == 390 && scene == .login { XCTAssertEqual(m.account.minY, 244, accuracy: 3) }
                }
            }
        }
    }
    #endif
}
