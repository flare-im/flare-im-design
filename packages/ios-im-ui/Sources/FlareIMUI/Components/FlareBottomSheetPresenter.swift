import SwiftUI

public extension View {
    /// Presents `content` while `isPresented` as a kit bottom sheet. Spec: Overlay/BottomSheet.
    ///
    /// - `presentation`: `.auto` (default) is a bottom sheet on the phone form factor
    ///   (``SwiftUI/EnvironmentValues/flareCompactOverlays``) and otherwise the same content in a ``ModalView`` —
    ///   resolved once when it opens and kept until it closes; `.sheet` is always a bottom sheet.
    /// - The sheet is ``BottomSheetView`` with `title` (a quiet centered caption; `titleHidden` keeps it as the
    ///   accessible name only), a pinned kit handle and rounded top corners.
    /// - `size`: fitted content scrolls above the cap, large content owns its scrolling. Both respect
    ///   `maxHeightRatio` of the available height (defaulting to the message panel ratio)
    ///   and any smaller explicit `maxHeight` in both forms.
    /// - `fill`: the content fills the space below the handle and title. Pickers with
    ///   their own header (``LocationPickerView``, ``ContactPickerView``), so hosts write no fixed-height wrapper.
    ///   Content that declares ``SwiftUI/View/flareSheetOwnHeader(_:)`` then gets no visible title (`title` stays
    ///   the accessible name). Handed to ``ModalView``, it is the modal's `fill`.
    /// - `dismissible` false blocks the swipe, the scrim, Escape and the close button; content can also block
    ///   them live with ``SwiftUI/View/flareLayerDismissDisabled(_:)``.
    ///
    /// Setting `isPresented` to false closes it; a handle drag or kit dismissal sets it false; `onDismiss` runs once it is
    /// gone. ``FlareFeedback`` toasts raised while it is open show above it; a confirmation waits until it is
    /// gone — so a sheet action can close the sheet and `await feedback.confirm(…)` right away.
    func flareBottomSheet<Content: View>(
        isPresented: Binding<Bool>,
        title: String? = nil,
        titleHidden: Bool = false,
        presentation: FlareSheetPresentation = .auto,
        dismissible: Bool = true,
        size: FlareSheetSize = .fitted,
        fill: Bool = false,
        maxHeight: CGFloat? = nil,
        maxHeightRatio: CGFloat = FlareSizes.componentMessageSheetMaxHeightRatio,
        /// The dialog's width in a regular size class (default `component.sheetDialogWidth`).
        width: CGFloat? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(FlareSheetLayerPresenter(
            isPresented: isPresented, title: title, titleHidden: titleHidden, presentation: presentation,
            dismissible: dismissible, size: size, fill: fill, maxHeight: maxHeight, maxHeightRatio: maxHeightRatio,
            width: width, registers: true,
            compact: nil, onDismiss: onDismiss, sheetContent: content
        ))
    }

    /// Presents `content` for `item` as a kit bottom sheet — the `item` form of
    /// ``SwiftUI/View/flareBottomSheet(isPresented:title:titleHidden:presentation:dismissible:size:maxHeight:onDismiss:content:)``.
    /// Setting `item` to nil closes it; a different item replaces the content in place (its state starts over).
    func flareBottomSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        title: String? = nil,
        titleHidden: Bool = false,
        presentation: FlareSheetPresentation = .auto,
        dismissible: Bool = true,
        size: FlareSheetSize = .fitted,
        fill: Bool = false,
        maxHeight: CGFloat? = nil,
        maxHeightRatio: CGFloat = FlareSizes.componentMessageSheetMaxHeightRatio,
        /// The dialog's width in a regular size class (default `component.sheetDialogWidth`).
        width: CGFloat? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(FlareItemLayer(item: item) { presented, shown in
            FlareSheetLayerPresenter(
                isPresented: presented, title: title, titleHidden: titleHidden, presentation: presentation,
                dismissible: dismissible, size: size, fill: fill, maxHeight: maxHeight, maxHeightRatio: maxHeightRatio,
                width: width, registers: true,
                compact: nil, onDismiss: onDismiss
            ) {
                if let value = shown() { content(value).id(value.id) }
            }
        })
    }
}

/// Drives an `isPresented` presenter from an optional item, keeping the last item while the layer leaves so its
/// content does not empty on the way out.
struct FlareItemLayer<Item: Identifiable, Presenter: ViewModifier>: ViewModifier {
    @Binding var item: Item?
    let presenter: (Binding<Bool>, @escaping () -> Item?) -> Presenter
    @State private var last: Item?

    func body(content: Content) -> some View {
        let presented = Binding(get: { item != nil }, set: { if !$0 { item = nil } })
        let current = item
        let kept = last
        content
            .modifier(presenter(presented) { current ?? kept })
            .onAppear { if let item { last = item } }
            .onChange(of: item?.id) { _ in if let item { last = item } }
    }
}

/// A bottom sheet in the form its presentation resolves to: the kit sheet (``FlareBottomSheetFrame``), or the
/// same content in a ``ModalView`` (the cover form). `registers` false keeps it out of the feedback's layer stack
/// (the feedback's own confirmations).
struct FlareSheetLayerPresenter<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let title: String?
    let titleHidden: Bool
    let presentation: FlareSheetPresentation
    let dismissible: Bool
    let size: FlareSheetSize
    let fill: Bool
    let maxHeight: CGFloat?
    let maxHeightRatio: CGFloat
    let width: CGFloat?
    let registers: Bool
    let compact: Bool?
    let onDismiss: (() -> Void)?
    let sheetContent: () -> SheetContent
    @State private var presence = UUID()

    init(isPresented: Binding<Bool>, title: String?, titleHidden: Bool, presentation: FlareSheetPresentation,
         dismissible: Bool, size: FlareSheetSize, fill: Bool = false, maxHeight: CGFloat?,
         maxHeightRatio: CGFloat = FlareSizes.componentMessageSheetMaxHeightRatio, width: CGFloat? = nil,
         registers: Bool, compact: Bool?, onDismiss: (() -> Void)?,
         @ViewBuilder sheetContent: @escaping () -> SheetContent) {
        _isPresented = isPresented
        self.title = title; self.titleHidden = titleHidden; self.presentation = presentation
        self.dismissible = dismissible; self.size = size; self.fill = fill; self.maxHeight = maxHeight
        self.width = width
        self.maxHeightRatio = maxHeightRatio
        self.registers = registers; self.compact = compact; self.onDismiss = onDismiss
        self.sheetContent = sheetContent
    }

    func body(content: Content) -> some View {
        let presentation = presentation
        content.modifier(FlareLayerPresenter(
            isPresented: $isPresented, presence: presence, coverKind: .modalFromBottomSheet, registers: registers,
            compact: compact, allowsPush: false,
            resolve: { compact in FlareOverlayRules.sheetForm(presentation, compact: compact) },
            onDismiss: onDismiss,
            sheetLayer: {
                FlareBottomSheetFrame(title: title, titleHidden: titleHidden, size: size, fill: fill,
                                      maxHeight: maxHeight, maxHeightRatio: maxHeightRatio, dismissible: dismissible,
                                      onDismiss: { isPresented = false }) { sheetContent() }
            },
            coverLayer: {
                // The sheet's own chrome: no close button (the scrim and Escape close it), the slim body padding.
                FlareSheetModalCover(title: title, titleHidden: titleHidden, maxHeight: maxHeight,
                                     maxHeightRatio: maxHeightRatio, width: width,
                                     fill: size == .large || fill, ownHeaderHidesTitle: fill,
                                     dismissible: dismissible, scrollable: size == .fitted && !fill,
                                     onClose: { isPresented = false }) {
                    sheetContent().environment(\.flareBottomSheetHosted, true)
                }
                .environment(\.flareModalSheetBody, true)
            },
            pushLayer: { EmptyView() }
        ))
    }
}

/// The sheet's content in ``ModalView`` (the cover form): a filled sheet whose content declares its own header
/// (``SwiftUI/View/flareSheetOwnHeader(_:)``) keeps the title as the modal's accessible name only.
struct FlareSheetModalCover<Content: View>: View {
    let title: String?
    let titleHidden: Bool
    let maxHeight: CGFloat?
    let maxHeightRatio: CGFloat
    let fill: Bool
    /// Whether the content's own header hides the title (the sheet's `fill`).
    let ownHeaderHidesTitle: Bool
    let dismissible: Bool
    let scrollable: Bool
    let onClose: () -> Void
    let content: Content
    @State private var ownHeader = false

    let width: CGFloat?

    init(title: String?, titleHidden: Bool, maxHeight: CGFloat?, maxHeightRatio: CGFloat,
         width: CGFloat? = nil, fill: Bool,
         ownHeaderHidesTitle: Bool, dismissible: Bool, scrollable: Bool, onClose: @escaping () -> Void,
         @ViewBuilder content: () -> Content) {
        self.width = width
        self.maxHeightRatio = maxHeightRatio
        self.title = title; self.titleHidden = titleHidden; self.maxHeight = maxHeight; self.fill = fill
        self.ownHeaderHidesTitle = ownHeaderHidesTitle; self.dismissible = dismissible; self.scrollable = scrollable
        self.onClose = onClose; self.content = content()
    }

    var body: some View {
        ModalView(title: title, titleHidden: titleHidden || (ownHeaderHidesTitle && ownHeader), width: width,
                  maxHeight: maxHeight, maxHeightRatio: maxHeightRatio,
                  fill: fill, dismissible: dismissible, showClose: false, scrollable: scrollable, onClose: onClose) {
            content
        }
        .onPreferenceChange(FlareSheetOwnHeaderKey.self) { ownHeader = $0 }
        .transformPreference(FlareSheetOwnHeaderKey.self) { $0 = false }
    }
}

/// The same handle, hit target, corners, scroll policy and size cap as the message panel.
struct FlareBottomSheetFrame<Content: View>: View {
    let title: String?
    let titleHidden: Bool
    let size: FlareSheetSize
    let fill: Bool
    let maxHeight: CGFloat?
    var maxHeightRatio: CGFloat = FlareSizes.componentMessageSheetMaxHeightRatio
    let dismissible: Bool
    let onDismiss: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        MessageSheetOverlay(fill: fill || size == .large, maxHeight: maxHeight, maxHeightRatio: maxHeightRatio,
                            dismissible: dismissible, onDismiss: onDismiss) {
            BottomSheetView(title: title, titleHidden: titleHidden, fill: fill) {
                content.frame(maxHeight: size == .large ? .infinity : nil, alignment: .top)
            }
            .environment(\.flareBottomSheetHosted, true)
        }
    }
}

private struct FlareBottomSheetHostedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside kit bottom sheet content (either form): the sheet already sizes itself to the content, so a
    /// sheet body (``FormSheetView``) does not nest another scroll view.
    var flareBottomSheetHosted: Bool {
        get { self[FlareBottomSheetHostedKey.self] }
        set { self[FlareBottomSheetHostedKey.self] = newValue }
    }
}
