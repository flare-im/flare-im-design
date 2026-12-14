import SwiftUI

/// A full-height panel from the inline end (default) or start edge over the scrim, for long-lived secondary
/// content beside the main view — conversation, group and contact details, settings stacks, the profile editor.
/// The whole layer: scrim, docked panel, header, content and footer. Spec: Overlay/Drawer (`DrawerView`).
///
/// Present it with ``SwiftUI/View/flareDrawer(isPresented:title:titleHidden:label:placement:width:dismissible:showClose:showBack:navigable:compactFallback:actions:footer:onBack:onDismiss:content:)``
/// over its kit scrim. On the phone form factor hosts can show the content as a
/// page instead (`compactFallback: .push`).
///
/// - The panel is ``FlareSizes/componentSheetWidth`` wide by default (`width` overrides), clamped so a
///   touch-target-wide strip of scrim always remains; in a window up to 640pt wide it covers it, square-cornered
///   (Vue's phone form). `end` / `start` follow the layout direction.
/// - Header: [back] title … [actions] [close]; none when there is no visible title, no actions, no back and
///   `showClose` is false (page content that brings its own header). `footer` sits under the content.
/// - `navigable` wraps the content in a `NavigationStack`. The kit draws the root's title and close action.
///   A pushed page owns its own header and returns to the root before the drawer closes.
/// - Escape and the VoiceOver escape gesture first use a visible `FlareScreen`'s back action; otherwise they step
///   back (`onBack`) while `showBack`, else close. A screen with back owns the header; the scrim and the
///   close button close — all only while `dismissible` and no content raised
///   ``SwiftUI/View/flareLayerDismissDisabled(_:)``. There is no drag to dismiss (it would fight the navigation
///   stack's own swipe back).
/// - VoiceOver: a modal container named by the title, else `label`, else ``FlareStrings/drawerLabel``.
public struct DrawerView<Content: View>: View {
    private let title: String?
    private let titleHidden: Bool
    private let label: String?
    private let placement: FlareDrawerPlacement
    private let width: CGFloat?
    private let dismissible: Bool
    private let showClose: Bool
    private let showBack: Bool
    private let navigable: Bool
    private let actions: AnyView?
    private let footer: AnyView?
    private let onBack: (() -> Void)?
    private let onClose: () -> Void
    private let content: Content
    @State private var locked = false
    @State private var pageHeader: FlareSurfaceHeaderClaim?
    @Environment(\.flareLayerVisible) private var visible
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(title: String? = nil, titleHidden: Bool = false, label: String? = nil,
                placement: FlareDrawerPlacement = .end, width: CGFloat? = nil, dismissible: Bool = true,
                showClose: Bool = true, showBack: Bool = false, navigable: Bool = false,
                actions: AnyView? = nil, footer: AnyView? = nil, onBack: (() -> Void)? = nil,
                onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title; self.titleHidden = titleHidden; self.label = label; self.placement = placement
        self.width = width; self.dismissible = dismissible; self.showClose = showClose; self.showBack = showBack
        self.navigable = navigable; self.actions = actions; self.footer = footer; self.onBack = onBack
        self.onClose = onClose; self.content = content()
    }

    public var body: some View {
        GeometryReader { proxy in
            let colors = FlareColors.of(scheme, brand: flareBrandTheme)
            let window = proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing
            ZStack(alignment: FlareOverlayRules.alignment(placement)) {
                FlareOverlayScrim(color: colors.scrim, visible: visible, onTap: dismissAllowed ? onClose : nil)
                if visible {
                    panel(width: FlareOverlayRules.drawerWidth(requested: width, window: window),
                          rounded: !FlareOverlayRules.drawerFillsWindow(window))
                        .transition(.move(edge: FlareOverlayRules.edge(placement)))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .onPreferenceChange(FlareLayerDismissDisabledKey.self) { locked = $0 }
        .onPreferenceChange(FlareSurfaceHeaderKey.self) { pageHeader = $0 }
    }

    private var dismissAllowed: Bool {
        FlareOverlayRules.dismissAllowed(dismissible: dismissible, busy: false, locked: locked)
    }

    private var backOffered: Bool { pageHeader != nil || (showBack && onBack != nil) }

    private var escape: FlareLayerEscape {
        FlareOverlayRules.escape(showBack: backOffered, dismissAllowed: dismissAllowed)
    }

    private var visibleTitle: String? {
        guard let title, !title.isEmpty, !titleHidden else { return nil }
        return title
    }

    private func performEscape() {
        switch escape {
        case .back: (pageHeader?.back ?? onBack)?()
        case .close: onClose()
        case .none: break
        }
    }

    @ViewBuilder private var rootHeader: some View {
        if pageHeader == nil && FlareOverlayRules.showsHeader(visibleTitle: visibleTitle != nil, hasActions: actions != nil,
                                                             showBack: backOffered, showClose: showClose) {
            if navigable, let visibleTitle {
                FlarePageHeader(title: visibleTitle, back: backOffered ? onBack : nil,
                                backDisabled: !dismissAllowed, actions: rootActions)
            } else {
                FlareOverlayHeader(title: visibleTitle, showBack: backOffered, showClose: showClose,
                                   actions: actions, enabled: dismissAllowed, onBack: onBack, onClose: onClose)
            }
        }
    }

    @ViewBuilder private var rootActions: some View {
        if let actions { actions }
        if showClose {
            IconButtonView(icon: "close", accessibilityLabel: strings.close,
                           disabled: !dismissAllowed, action: onClose)
        }
    }

    private func panel(width: CGFloat, rounded: Bool) -> some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let roundsLeft = FlareOverlayRules.roundsLeftCorners(placement, layoutDirection: layoutDirection)
        let ground = FlareSideRoundedRectangle(radius: rounded ? FlareSizes.radiusXl : 0, roundsLeft: roundsLeft)
        return VStack(spacing: 0) {
            if navigable {
                NavigationStack {
                    content
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .safeAreaInset(edge: .top, spacing: .zero) { rootHeader }
                        .flareStackChromeHidden()
                }
            } else {
                rootHeader
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            if let footer {
                footer
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, FlareSizes.spacingLg)
                    .padding(.vertical, FlareSizes.spacingMd)
            }
        }
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .foregroundColor(colors.textPrimary)
        // The ground runs on under the status bar and home indicator; the content keeps the safe area.
        .background(ground.fill(colors.bgPrimary).ignoresSafeArea(.container))
        .flareShadow(rounded ? FlareShadows.of(scheme).xl : [])
        .background(FlareOverlayEscapeKey(escape: escape, perform: performEscape))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FlareOverlayRules.accessibleName(title: title, label: label, fallback: strings.drawerLabel))
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { performEscape() }
    }
}

public extension View {
    /// Presents a ``DrawerView`` over a kit scrim while `isPresented`. The scrim, Escape, the close
    /// button, `flareLayerDismiss` or setting `isPresented` to false close it. `onDismiss` runs once it is gone.
    ///
    /// With `compactFallback: .push`, on the phone form factor (``SwiftUI/EnvironmentValues/flareCompactOverlays``,
    /// resolved when it opens) the content is pushed as a page onto the enclosing `NavigationStack` instead — one
    /// binding drives both forms. ``FlareFeedback`` toasts show above an open drawer, and confirmations and
    /// prompts asked while it is the topmost layer show from it. Works without a feedback host.
    func flareDrawer<Content: View>(
        isPresented: Binding<Bool>,
        title: String? = nil,
        titleHidden: Bool = false,
        label: String? = nil,
        placement: FlareDrawerPlacement = .end,
        width: CGFloat? = nil,
        dismissible: Bool = true,
        showClose: Bool = true,
        showBack: Bool = false,
        navigable: Bool = false,
        compactFallback: FlareDrawerCompactFallback = .none,
        actions: AnyView? = nil,
        footer: AnyView? = nil,
        onBack: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(FlareDrawerPresenter(
            isPresented: isPresented, title: title, titleHidden: titleHidden, label: label, placement: placement,
            width: width, dismissible: dismissible, showClose: showClose, showBack: showBack, navigable: navigable,
            compactFallback: compactFallback, actions: actions, footer: footer, onBack: onBack,
            onDismiss: onDismiss, drawerContent: content
        ))
    }

    /// The `item` form of
    /// ``SwiftUI/View/flareDrawer(isPresented:title:titleHidden:label:placement:width:dismissible:showClose:showBack:navigable:compactFallback:actions:footer:onBack:onDismiss:content:)``:
    /// open while `item` is non-nil; closing sets it to nil.
    func flareDrawer<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        title: String? = nil,
        titleHidden: Bool = false,
        label: String? = nil,
        placement: FlareDrawerPlacement = .end,
        width: CGFloat? = nil,
        dismissible: Bool = true,
        showClose: Bool = true,
        showBack: Bool = false,
        navigable: Bool = false,
        compactFallback: FlareDrawerCompactFallback = .none,
        actions: AnyView? = nil,
        footer: AnyView? = nil,
        onBack: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(FlareItemLayer(item: item) { presented, shown in
            FlareDrawerPresenter(
                isPresented: presented, title: title, titleHidden: titleHidden, label: label, placement: placement,
                width: width, dismissible: dismissible, showClose: showClose, showBack: showBack,
                navigable: navigable, compactFallback: compactFallback, actions: actions, footer: footer,
                onBack: onBack, onDismiss: onDismiss
            ) {
                if let value = shown() { content(value).id(value.id) }
            }
        })
    }
}

struct FlareDrawerPresenter<DrawerContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let title: String?
    let titleHidden: Bool
    let label: String?
    let placement: FlareDrawerPlacement
    let width: CGFloat?
    let dismissible: Bool
    let showClose: Bool
    let showBack: Bool
    let navigable: Bool
    let compactFallback: FlareDrawerCompactFallback
    let actions: AnyView?
    let footer: AnyView?
    let onBack: (() -> Void)?
    let onDismiss: (() -> Void)?
    let drawerContent: () -> DrawerContent
    @State private var presence = UUID()

    init(isPresented: Binding<Bool>, title: String?, titleHidden: Bool, label: String?,
         placement: FlareDrawerPlacement, width: CGFloat?, dismissible: Bool, showClose: Bool, showBack: Bool,
         navigable: Bool, compactFallback: FlareDrawerCompactFallback, actions: AnyView?, footer: AnyView?,
         onBack: (() -> Void)?, onDismiss: (() -> Void)?,
         @ViewBuilder drawerContent: @escaping () -> DrawerContent) {
        _isPresented = isPresented
        self.title = title; self.titleHidden = titleHidden; self.label = label; self.placement = placement
        self.width = width; self.dismissible = dismissible; self.showClose = showClose; self.showBack = showBack
        self.navigable = navigable; self.compactFallback = compactFallback; self.actions = actions
        self.footer = footer; self.onBack = onBack; self.onDismiss = onDismiss; self.drawerContent = drawerContent
    }

    func body(content: Content) -> some View {
        let fallback = compactFallback
        content.modifier(FlareLayerPresenter(
            isPresented: $isPresented, presence: presence, coverKind: .drawer, registers: true,
            compact: nil, allowsPush: fallback == .push,
            resolve: { compact in FlareOverlayRules.drawerForm(fallback, compact: compact) },
            onDismiss: onDismiss,
            sheetLayer: { EmptyView() },
            coverLayer: {
                DrawerView(title: title, titleHidden: titleHidden, label: label, placement: placement, width: width,
                           dismissible: dismissible, showClose: showClose, showBack: showBack, navigable: navigable,
                           actions: actions, footer: footer, onBack: onBack,
                           onClose: { isPresented = false }) { drawerContent() }
            },
            pushLayer: { pushedPage }
        ))
    }

    /// The page form: the content in the enclosing stack, titled with the drawer's title when it has one.
    @ViewBuilder
    private var pushedPage: some View {
        if let title, !title.isEmpty, !navigable {
            drawerContent().flareScreenHeader(title)
        } else {
            drawerContent().modifier(FlarePushedDrawerPage(dismissible: dismissible))
        }
    }
}

extension FlareOverlayRules {
    /// The drawer panel's width: the whole window up to ``drawerFullWidthMax`` (Vue `@media (max-width: 640px)`),
    /// else the requested width (default ``FlareSizes/componentSheetWidth``), clamped so a touch-target-wide strip
    /// of scrim always remains beside it.
    static func drawerWidth(requested: CGFloat?, window: CGFloat) -> CGFloat {
        if drawerFillsWindow(window) { return max(.zero, window) }
        let preferred = requested ?? FlareSizes.componentSheetWidth
        return max(.zero, min(preferred, window - FlareSizes.touchTarget))
    }
}
