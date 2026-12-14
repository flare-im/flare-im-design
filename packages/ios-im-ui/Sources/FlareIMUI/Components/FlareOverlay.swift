import SwiftUI

// The overlay family shared by BottomSheet, Drawer and Modal: the public choices, the pure rules every
// presenter resolves with, the dismiss lock content raises, and the one presentation engine.

// MARK: - Public choices

/// How ``SwiftUI/View/flareBottomSheet(isPresented:title:titleHidden:presentation:dismissible:size:maxHeight:onDismiss:content:)``
/// appears. Spec: BottomSheet.presentation.
public enum FlareSheetPresentation: Sendable {
    /// A bottom sheet on the phone form factor (``SwiftUI/EnvironmentValues/flareCompactOverlays``), otherwise the
    /// same content in a ``ModalView``. Resolved once when the sheet opens and kept until it closes.
    case auto
    /// Always a bottom sheet.
    case sheet
}

/// How tall a kit bottom sheet is.
public enum FlareSheetSize: Sendable {
    /// Fits the content (measured), up to the height cap; taller content scrolls.
    case fitted
    /// The full capped height, with no measuring scroll view: the content fills it and owns its scrolling — search,
    /// pickers, flows with their own `NavigationStack`. As a Modal it takes the fixed-height (`fill`) form.
    case large
}

/// The inline edge a ``DrawerView`` docks to; `end` and `start` follow the layout direction (RTL mirrors them).
public enum FlareDrawerPlacement: Sendable {
    case end, start
}

/// What ``SwiftUI/View/flareDrawer(isPresented:title:titleHidden:label:placement:width:dismissible:showClose:showBack:navigable:compactFallback:actions:footer:onBack:onDismiss:content:)``
/// does on the phone form factor.
public enum FlareDrawerCompactFallback: Sendable {
    /// A drawer anyway (clamped so a strip of scrim remains).
    case none
    /// Push the content as a page onto the enclosing `NavigationStack` instead.
    case push
}

// MARK: - Rules

/// How a layer is on screen once its presenter resolved it.
enum FlareLayerForm: Equatable {
    /// A kit bottom sheet.
    case sheet
    /// A kit drawer, modal or full-screen layer.
    case cover
    /// A page pushed onto the enclosing navigation stack.
    case push
}

/// What Escape, the accessibility escape gesture or platform back does in a layer.
enum FlareLayerEscape: Equatable {
    case close, back, none
}

/// The pure rules of the overlay family, shared by every presenter and tested on their own.
enum FlareOverlayRules {
    /// The share of the available height a Modal or sheet takes at most when the host gives no `maxHeight`.
    static let maxHeightFraction = FlareSizes.componentMessageSheetMaxHeightRatio

    /// Whether overlays take their phone form (a bottom sheet, a page): the nearest shell's responsive mode when
    /// inside one, else the width the feedback host measured (below ``FlareSizes/navigationRailMinWidth``), else
    /// true — with nothing measured the kit keeps today's sheet. A zero or infinite width counts as unknown.
    static func compact(shellMode: FlareApplicationResponsiveMode?, hostWidth: CGFloat?) -> Bool {
        if let shellMode { return shellMode == .mobile }
        guard let hostWidth, hostWidth.isFinite, hostWidth > 0 else { return true }
        return hostWidth < FlareSizes.navigationRailMinWidth
    }

    /// A bottom sheet's form: `sheet` always a sheet; `auto` a sheet when compact, else a Modal (the cover form).
    static func sheetForm(_ presentation: FlareSheetPresentation, compact: Bool) -> FlareLayerForm {
        presentation == .sheet || compact ? .sheet : .cover
    }

    /// A drawer's form: pushed as a page when compact and the host asked for that, else the drawer layer.
    static func drawerForm(_ fallback: FlareDrawerCompactFallback, compact: Bool) -> FlareLayerForm {
        fallback == .push && compact ? .push : .cover
    }

    /// The widest window a drawer covers edge to edge, square-cornered (Vue's 640px breakpoint).
    static let drawerFullWidthMax: CGFloat = 640

    static func drawerFillsWindow(_ window: CGFloat) -> Bool { window <= drawerFullWidthMax }

    /// The Modal box's width: the requested width (default ``FlareSizes/componentSheetDialogWidth``), clamped to
    /// the window less an extra-large gutter on each side.
    static func modalWidth(requested: CGFloat?, window: CGFloat) -> CGFloat {
        let preferred = requested ?? FlareSizes.componentSheetDialogWidth
        return max(0, min(preferred, window - 2 * FlareSizes.spacingXl))
    }

    /// A ratio and an absolute cap apply together. A standalone modal height can use the whole window.
    static func maxHeight(requested: CGFloat?, available: CGFloat, ratio: CGFloat? = nil) -> CGFloat {
        let fraction = ratio ?? (requested == nil ? maxHeightFraction : 1)
        let cap = max(.zero, available) * min(1, max(.zero, fraction))
        return max(.zero, min(requested ?? cap, cap))
    }

    /// The edge the drawer's panel docks to and slides from (leading / trailing follow the layout direction).
    static func edge(_ placement: FlareDrawerPlacement) -> Edge {
        placement == .end ? .trailing : .leading
    }

    static func alignment(_ placement: FlareDrawerPlacement) -> Alignment {
        placement == .end ? .trailing : .leading
    }

    /// Whether the panel's rounded corners are on its physical left: the corners that face the page, on the side
    /// opposite the docked edge. A shape path is not mirrored for RTL, so the side is resolved here.
    static func roundsLeftCorners(_ placement: FlareDrawerPlacement, layoutDirection: LayoutDirection) -> Bool {
        let dockedOnRight = (placement == .end) == (layoutDirection == .leftToRight)
        return dockedOnRight
    }

    /// Whether anything may close the layer now: allowed by the host, nothing running, no content lock.
    static func dismissAllowed(dismissible: Bool, busy: Bool, locked: Bool) -> Bool {
        dismissible && !busy && !locked
    }

    /// Escape and the escape gesture: back while a back step is offered, otherwise close; nothing while locked.
    static func escape(showBack: Bool, dismissAllowed: Bool) -> FlareLayerEscape {
        guard dismissAllowed else { return .none }
        return showBack ? .back : .close
    }

    /// The layer's accessible name: the title (shown or hidden), else the label, else the kit fallback.
    static func accessibleName(title: String?, label: String?, fallback: String) -> String {
        if let title, !title.isEmpty { return title }
        if let label, !label.isEmpty { return label }
        return fallback
    }

    /// The header row is drawn when it has something: a visible title, actions, a back or a close button.
    static func showsHeader(visibleTitle: Bool, hasActions: Bool, showBack: Bool, showClose: Bool) -> Bool {
        visibleTitle || hasActions || showBack || showClose
    }
}

// MARK: - Dismiss lock

/// Raised by content inside a kit layer while it must not be dismissed (a form saving, a confirmation running its
/// action). ``ModalView`` and ``DrawerView`` read it to disable the scrim tap, Escape, the escape gesture and the
/// close button. The sheet also disables handle taps and drags.
public struct FlareLayerDismissDisabledKey: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

public extension View {
    /// Blocks dismissing the kit layer (sheet, Modal, Drawer) around this view while `disabled` is true.
    func flareLayerDismissDisabled(_ disabled: Bool) -> some View {
        preference(key: FlareLayerDismissDisabledKey.self, value: disabled)
    }
}

// MARK: - Environment

/// The size of the feedback host's box, measured live (nil without a host).
private struct FlareOverlayHostSizeKey: EnvironmentKey {
    static let defaultValue: CGSize? = nil
}

/// Whether the layer around this view is on screen (false while it enters and leaves). True outside a presenter.
private struct FlareLayerVisibleKey: EnvironmentKey {
    static let defaultValue = true
}

/// A Modal standing in for a bottom sheet keeps the sheet's slim body padding.
private struct FlareModalSheetBodyKey: EnvironmentKey {
    static let defaultValue = false
}

public extension EnvironmentValues {
    /// Whether overlays take their phone form here: a bottom sheet rather than a Modal, a page rather than a
    /// Drawer. Inside an ``IMAppKitView`` shell it follows the shell's responsive mode; below
    /// ``SwiftUI/View/flareFeedbackHost(_:)`` it follows the host's live width (below
    /// ``FlareSizes/navigationRailMinWidth``); with neither it is true. Hosts deciding between a page and a
    /// Drawer or Modal read this rather than a size class.
    var flareCompactOverlays: Bool {
        FlareOverlayRules.compact(shellMode: flareShellResponsiveMode, hostWidth: flareOverlayHostSize?.width)
    }
}

extension EnvironmentValues {
    var flareOverlayHostSize: CGSize? {
        get { self[FlareOverlayHostSizeKey.self] }
        set { self[FlareOverlayHostSizeKey.self] = newValue }
    }

    var flareLayerVisible: Bool {
        get { self[FlareLayerVisibleKey.self] }
        set { self[FlareLayerVisibleKey.self] = newValue }
    }

    var flareModalSheetBody: Bool {
        get { self[FlareModalSheetBodyKey.self] }
        set { self[FlareModalSheetBodyKey.self] = newValue }
    }
}

private struct FlareOverlaySurfaceKey: EnvironmentKey {
    static let defaultValue = false
}

public extension EnvironmentValues {
    /// True inside the content of a kit overlay surface (``BottomSheetView``, ``ModalView``, and so every kit bottom
    /// sheet in either form). A component that draws its own card shell elsewhere (``ReadReceiptSheetView``) draws
    /// none here and fills the surface: the surface is the shell.
    var flareInOverlaySurface: Bool {
        get { self[FlareOverlaySurfaceKey.self] }
        set { self[FlareOverlaySurfaceKey.self] = newValue }
    }
}

// MARK: - Host content inside layers

/// What a host adds inside every kit layer: see ``SwiftUI/View/flareLayerContent(_:)``.
public struct FlareLayerContent {
    let wrap: (AnyView) -> AnyView
}

private struct FlareLayerContentKey: EnvironmentKey {
    static let defaultValue: FlareLayerContent? = nil
}

extension EnvironmentValues {
    var flareLayerContent: FlareLayerContent? {
        get { self[FlareLayerContentKey.self] }
        set { self[FlareLayerContentKey.self] = newValue }
    }
}

public extension View {
    /// Wraps the content of every kit layer opened below this view (bottom sheet, Modal, Drawer, full screen) with
    /// `transform`. Each nested layer gets the same host hooks, e.g. a document capture
    /// requested from inside a form.
    func flareLayerContent<Wrapped: View>(@ViewBuilder _ transform: @escaping (AnyView) -> Wrapped) -> some View {
        environment(\.flareLayerContent, FlareLayerContent { AnyView(transform($0)) })
    }
}

/// A layer's content with the host's ``FlareLayerContent``, when one is set.
struct FlareLayerHostContent<Content: View>: View {
    let content: Content
    @Environment(\.flareLayerContent) private var host

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        if let host { host.wrap(AnyView(content)) } else { content }
    }
}

// MARK: - Presentation engine

/// Resolves the form once per presentation. The page form uses the existing path.
/// Sheets and covers feed the nearest kit host and keep the source alive during dismissal.
struct FlareLayerPresenter<SheetLayer: View, CoverLayer: View, PushLayer: View>: ViewModifier {
    @Binding var isPresented: Bool
    let presence: UUID
    let coverKind: FlareLayerKind
    let registers: Bool
    let compact: Bool?
    let allowsPush: Bool
    let resolve: (Bool) -> FlareLayerForm
    let onDismiss: (() -> Void)?
    let sheetLayer: () -> SheetLayer
    let coverLayer: () -> CoverLayer
    let pushLayer: () -> PushLayer

    @State private var form: FlareLayerForm?
    @State private var shown = false
    @State private var pushShown = false
    @State private var closing = false
    @State private var generation = 0
    @State private var restoreFocus: (() -> Void)?
    @Environment(\.flareFeedback) private var feedback
    @Environment(\.flareLayerWindow) private var window
    @Environment(\.flareDestinationActive) private var active
    @Environment(\.flareCompactOverlays) private var compactOverlays
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        pushable(content)
            .overlay {
                if shown {
                    if window != nil {
                        FlareLayerOutlet(id: presence, layer: stage)
                    } else {
                        stage
                    }
                }
            }
            .onAppear { if isPresented { open() } }
            .onChange(of: isPresented) { presented in presented ? open() : close() }
            .onChange(of: active, perform: destinationChanged)
            .onChange(of: pushShown) { pushed in if !pushed && form == .push { finish() } }
            .onDisappear {
                guard form != nil, form != .push else { return }
                generation += 1
                shown = false
                form = nil
                restoreFocus = nil
                unregister()
            }
    }

    private var stage: some View {
        FlareLayerStage(closing: closing, feedback: registers ? feedback : nil,
                        presence: presence, presentsRequests: coverKind == .drawer) {
            FlareLayerHostContent {
                if form == .sheet { sheetLayer() } else { coverLayer() }
            }
        }
        .environment(\.flareLayerDismiss, { isPresented = false })
    }

    @ViewBuilder
    private func pushable<V: View>(_ view: V) -> some View {
        if allowsPush {
            view.navigationDestination(isPresented: $pushShown) {
                FlarePushedLayer(value: $isPresented, presented: { $0 }) { _ in pushLayer() }
            }
        } else {
            view
        }
    }

    /// The shell retains visited tabs. A background tab keeps its draft mounted
    /// but relinquishes focus and keyboard shortcuts to the new destination.
    private func destinationChanged(_ active: Bool) {
        guard form != .push, !closing else { return }
        if !active {
            guard form != nil else { return }
            restoreFocus = nil
            unregister()
            if !shown {
                generation += 1
                form = nil
            }
        } else if shown, isPresented {
            if registers { feedback?.layerPresented(presence, kind: form == .sheet ? .sheet : coverKind) }
            feedback?.presentationShown(presence)
        } else if isPresented {
            open()
        }
    }

    private func open() {
        guard active, form == nil || closing else { return }
        generation += 1
        closing = false
        let resolved = form ?? resolve(compact ?? compactOverlays)
        form = resolved
        if resolved == .push {
            pushShown = true
            return
        }
        if registers { feedback?.layerPresented(presence, kind: resolved == .sheet ? .sheet : coverKind) }
        if shown {
            feedback?.presentationShown(presence)
            return
        }
        let pending = generation
        let present = {
            guard pending == generation, !closing, isPresented else { return }
            restoreFocus = window?.captureFocus()
            FlareLayerPlatform.endEditing()
            shown = true
        }
        if let feedback {
            feedback.presentWhenClear(presence, present)
        } else {
            present()
        }
    }

    private func close() {
        guard let form, !closing else { return }
        if form == .push {
            pushShown = false
            return
        }
        if registers { feedback?.layerClosing(presence) }
        guard shown else { finish(); return }
        feedback?.presentationClosing(presence)
        closing = true
        let pending = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : FlareMotion.normal)) {
            guard pending == generation, closing else { return }
            finish()
        }
    }

    private func unregister() {
        if registers { feedback?.layerDismissed(presence) }
        feedback?.presentationGone(presence)
    }

    private func finish() {
        guard form != nil else { return }
        let restore = restoreFocus
        restoreFocus = nil
        form = nil
        shown = false
        closing = false
        // Queue restoration before unregistering. Removing a closing layer can
        // immediately schedule the next layer to capture focus on the same queue.
        if let restore {
            let pending = generation
            DispatchQueue.main.async {
                guard pending == generation, !isPresented else { return }
                restore()
            }
        }
        unregister()
        if isPresented { isPresented = false }
        onDismiss?()
    }
}

public extension View {
    /// A single optional selection drives the push, the visible page and the system pop.
    /// Replacing a non-nil item updates this page in place, including on iOS 16.
    func flareNavigationDestination<Item, Destination: View>(
        item: Binding<Item?>, @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View {
        navigationDestination(isPresented: item.flarePresented) {
            FlarePushedLayer(value: item, presented: { $0 != nil }) { current in
                if let current { destination(current) }
            }
        }
    }
}

private extension Optional {
    var flarePresented: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}

private struct FlarePushedLayer<Value, Content: View>: View {
    @Binding var value: Value
    let presented: (Value) -> Bool
    @ViewBuilder let content: (Value) -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content(value)
            // The presenting view may be off screen while this destination owns navigation.
            .onChange(of: presented(value)) { shown in
                if !shown { dismiss() }
            }
    }
}

/// A sheet or cover has its own overlay and menu hosts above any clipping content.
struct FlareLayerStage<Content: View>: View {
    let closing: Bool
    let feedback: FlareFeedback?
    let presence: UUID
    let presentsRequests: Bool
    @ViewBuilder let content: Content
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let visible = appeared && !closing
        layered
            .environment(\.flareLayerVisible, visible)
            .animation(reduceMotion ? nil : FlareMotion.normalAnimation, value: visible)
            .onAppear { appeared = true }
            .flareImagePreviewHost()
            .flareAnchoredMenuHost()
            .modifier(FlareLayerHost())
    }

    @ViewBuilder
    private var layered: some View {
        if let feedback {
            if presentsRequests {
                content
                    .modifier(FlareToastLayer(feedback: feedback, presenter: .layer(presence)))
                    .modifier(FlareFeedbackRequests(feedback: feedback, presenter: .layer(presence), compact: nil))
            } else {
                content.modifier(FlareToastLayer(feedback: feedback, presenter: .layer(presence)))
            }
        } else {
            content
        }
    }
}

// MARK: - Shared chrome

/// The scrim behind a Drawer or Modal: `color` (the layer passes the `colors.scrim` token), full bleed, a tap
/// closes when allowed. VoiceOver skips it (the layer is modal; its escape gesture closes).
struct FlareOverlayScrim: View {
    let color: Color
    let visible: Bool
    let onTap: (() -> Void)?

    var body: some View {
        color
            .opacity(visible ? 1 : 0)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { onTap?() }
            .accessibilityHidden(true)
    }
}

/// The header row of a Drawer or Modal: [back?] title … [actions] [close?].
struct FlareOverlayHeader: View {
    let title: String?
    let showBack: Bool
    let showClose: Bool
    let actions: AnyView?
    let enabled: Bool
    let onBack: (() -> Void)?
    let onClose: () -> Void
    @AccessibilityFocusState private var headingFocused: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacingXs) {
            if showBack {
                IconButtonView(icon: "back", accessibilityLabel: strings.back, disabled: !enabled,
                               action: { onBack?() })
                    .flipsForRightToLeftLayoutDirection(true)
            }
            if let title {
                Text(title)
                    .font(.system(size: FlareSizes.fontSizeXl, weight: .semibold))
                    .foregroundColor(colors.textPrimary)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($headingFocused)
                    .padding(.leading, showBack ? 0 : FlareSizes.spacingSm)
            }
            Spacer(minLength: FlareSizes.spacingSm)
            if let actions { actions }
            if showClose {
                IconButtonView(icon: "close", accessibilityLabel: strings.close, disabled: !enabled, action: onClose)
            }
        }
        .padding(.horizontal, FlareSizes.spacingSm)
        .padding(.vertical, FlareSizes.spacingXs)
        .onAppear { if title != nil { headingFocused = true } }
    }
}

/// Escape on a hardware keyboard: a zero-size button carrying the cancel shortcut, so the shortcut works with or
/// without a visible close button. The host enables only the topmost layer.
struct FlareOverlayEscapeKey: View {
    let escape: FlareLayerEscape
    let perform: () -> Void

    var body: some View {
        Button(action: perform) { EmptyView() }
            .keyboardShortcut(.cancelAction)
            .disabled(escape == .none)
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
    }
}

/// A rectangle whose corners on one physical side are rounded (iOS 16 has no uneven rounded rectangle).
struct FlareSideRoundedRectangle: Shape {
    let radius: CGFloat
    let roundsLeft: Bool

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.width / 2, rect.height / 2)
        var path = Path()
        if roundsLeft {
            path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
            path.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), radius: r,
                        startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
            path.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r,
                        startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
            path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r,
                        startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
            path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r,
                        startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

extension View {
    /// Applies every layer of a shadow token.
    func flareShadow(_ layers: [FlareShadowLayer]) -> some View {
        layers.reduce(AnyView(self)) { view, layer in
            AnyView(view.shadow(color: layer.color, radius: layer.blur / 2, x: layer.x, y: layer.y))
        }
    }
}
