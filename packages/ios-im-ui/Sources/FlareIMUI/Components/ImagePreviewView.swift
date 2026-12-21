import SwiftUI

/// Full-screen image viewer — zoom/pan, download with progress. Spec:
/// Media/ImagePreviewModal (`ImagePreviewView`). Renders nothing when `show`
/// is false, so it can sit in a `ZStack`.
///
/// Closing: Escape, the close button, a tap on the image, a downward swipe while the image is not
/// zoomed, or VoiceOver's escape gesture. An image that cannot load shows that it failed instead of
/// a spinner that never ends. The download key appears only with `onDownload`; while `downloading` it
/// shows the progress (`progressPct`) in its place, and once the image is `saved` it is a folder that
/// calls `onReveal` (a saved image without `onReveal` keeps the download key).
///
/// In a gallery the preview says where it is (`galleryIndex` of `galleryCount`) and pages with `onPrevious` and
/// `onNext`: their keys at the sides, or a sideways swipe while the image is not zoomed. A key with no action (the
/// first or the last image) is disabled. A timeline supplies the sender, time and thumbnail strip.
///
/// `imageSrc` may be a file on this device (a `file:` URL or an absolute path) only with `allowLocalFile`: the
/// picture's local copy, which the host resolved through the SDK media cache (``FlareImageContent/localPath``).
public struct ImagePreviewView: View {
    private let show: Bool
    private let imageSrc: String
    private let allowLocalFile: Bool
    private let loading: Bool
    private let alt: String?
    private let author: String?
    private let timeLabel: String?
    private var downloadState: FlareMediaDownloadState
    private var thumbnails: ImagePreviewThumbnails?
    private let zoomMin: CGFloat
    private let zoomMax: CGFloat
    private let onClose: (() -> Void)?
    private let onDownload: (() -> Void)?
    private let onReveal: (() -> Void)?
    private let galleryIndex: Int?
    private let galleryCount: Int?
    private let onPrevious: (() -> Void)?
    private let onNext: (() -> Void)?
    private let providedImageContent: AnyView?

    @State private var transform = ImagePreviewTransform()
    private var scale: CGFloat { transform.scale }
    @State private var dragOffset: CGFloat = 0
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.mediaLocateTitle) private var locateTitle
    @Environment(\.flareControlMetrics) private var controls
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var colors: FlareColors { FlareColors.of(scheme, brand: brand) }

    public init(
        show: Bool,
        imageSrc: String,
        loading: Bool = false,
        alt: String? = nil,
        downloading: Bool = false,
        progressPct: Int = 0,
        zoomMin: CGFloat = 1,
        zoomMax: CGFloat = 4,
        onClose: (() -> Void)? = nil,
        onDownload: (() -> Void)? = nil,
        saved: Bool = false,
        onReveal: (() -> Void)? = nil,
        galleryIndex: Int? = nil,
        galleryCount: Int? = nil,
        onPrevious: (() -> Void)? = nil,
        onNext: (() -> Void)? = nil,
        allowLocalFile: Bool = false,
        imageContent: AnyView? = nil,
        author: String? = nil,
        timeLabel: String? = nil
    ) {
        self.show = show
        self.imageSrc = imageSrc
        self.allowLocalFile = allowLocalFile
        self.loading = loading
        self.alt = alt
        self.author = author
        self.timeLabel = timeLabel
        self.downloadState = .init(status: saved ? .done : downloading ? .downloading : .idle,
                                   progressPct: progressPct)
        _transform = State(initialValue: ImagePreviewTransform(scale: zoomMin))
        self.zoomMin = zoomMin
        self.zoomMax = zoomMax
        self.onClose = onClose
        self.onDownload = onDownload
        self.onReveal = onReveal
        self.galleryIndex = galleryIndex
        self.galleryCount = galleryCount
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.providedImageContent = imageContent
    }

    func mediaDownloadState(_ state: FlareMediaDownloadState?) -> Self {
        var copy = self
        if let state { copy.downloadState = state }
        return copy
    }

    func galleryThumbnails(_ images: [FlareGalleryImage], selection: Binding<Int>) -> Self {
        var copy = self
        copy.thumbnails = ImagePreviewThumbnails(images: images, selection: selection)
        return copy
    }

    /// Whether the preview pages a gallery.
    var pages: Bool { galleryIndex != nil && (galleryCount ?? 0) > 1 }

    /// Where a sideways drag that moved `translation` pages: the next image for a swipe to the left, the previous one
    /// for a swipe to the right, nothing for a drag that is not sideways or not far enough.
    enum Page: Equatable { case previous, next }
    static func page(horizontal: CGFloat, vertical: CGFloat) -> Page? {
        guard abs(horizontal) > abs(vertical), abs(horizontal) >= dismissDistance / 2 else { return nil }
        return horizontal < 0 ? .next : .previous
    }

    /// A downward swipe closes the preview once it has travelled this far (or is flung past twice that).
    static let dismissDistance: CGFloat = 120

    /// Whether a downward drag that moved `translation` and would carry on to `predicted` closes.
    static func closesOnDrag(translation: CGFloat, predicted: CGFloat) -> Bool {
        translation >= dismissDistance || predicted >= dismissDistance * 2
    }

    public var body: some View {
        if !show {
            EmptyView()
        } else {
            ZStack {
                colors.mediaStage.ignoresSafeArea()

                #if os(iOS)
                phoneBackdrop
                ZStack {
                    imageContent.id(galleryIndex).offset(y: dragOffset)
                    if pages {
                        HStack(spacing: 0) {
                            accessiblePageButton("chevron-left", label: strings.imagePreviewPrevious, onPrevious)
                                .keyboardShortcut(.leftArrow, modifiers: [])
                            accessiblePageButton("chevron-right", label: strings.imagePreviewNext, onNext)
                                .keyboardShortcut(.rightArrow, modifiers: [])
                        }
                        .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
                .clipped()
                .contentShape(Rectangle())
                .simultaneousGesture(dismissDrag)
                .overlay(alignment: .top) {
                    VStack(spacing: FlareSizes.spacingXs) {
                        if hasPhoneTopOverlay {
                            phoneToolbar
                        }
                        MediaDownloadIssueView(state: downloadState, retry: onDownload)
                            .environment(\.flareMessageBodyForeground, colors.mediaOnStage)
                    }
                }
                .overlay(alignment: .bottom) {
                    phoneBottomOverlay
                }
                #else
                VStack(spacing: 0) {
                    toolbar
                    MediaDownloadIssueView(state: downloadState, retry: onDownload)
                        .environment(\.flareMessageBodyForeground, colors.mediaOnStage)
                    ZStack {
                        imageContent.id(galleryIndex).offset(y: dragOffset)
                        if pages {
                            HStack(spacing: FlareSizes.spacingSm) {
                                circleButton("chevron-left", label: strings.imagePreviewPrevious, onPrevious)
                                    .keyboardShortcut(.leftArrow, modifiers: [])
                                Spacer()
                                circleButton("chevron-right", label: strings.imagePreviewNext, onNext)
                                    .keyboardShortcut(.rightArrow, modifiers: [])
                            }
                            .padding(.horizontal, FlareSizes.spacingLg)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .contentShape(Rectangle())
                    .simultaneousGesture(dismissDrag)
                    if let thumbnails { thumbnails }
                }
                #endif
            }
            .onChange(of: galleryIndex) { _ in
                transform = ImagePreviewTransform(scale: zoomMin)
                dragOffset = 0
            }
            .accessibilityElement(children: .contain)
            .accessibilityAction(.escape) { onClose?() }
        }
    }

    static func fileName(_ saved: String?, source: String, local: Bool) -> String? {
        if let saved, !saved.isEmpty { return saved }
        guard local, let url = flarePictureURL(source, local: true), url.isFileURL else { return nil }
        return url.lastPathComponent.isEmpty ? nil : url.lastPathComponent
    }

    private var galleryImage: FlareGalleryImage? {
        guard let galleryIndex, let items = thumbnails?.images, items.indices.contains(galleryIndex) else { return nil }
        return items[galleryIndex]
    }

    private var canTransformControls: Bool {
        providedImageContent == nil && !imageSrc.isEmpty
    }

    private var hasSaveAction: Bool {
        !downloadState.hasIssue && FlareMediaKey.resolve(
            canDownload: onDownload != nil,
            downloading: downloadState.isDownloading,
            saved: downloadState.isSaved,
            canReveal: onReveal != nil
        ) != nil
    }

    private var hasPhoneTopOverlay: Bool {
        ((author?.isEmpty == false) || pages) && (canTransformControls || hasSaveAction)
    }

    private var hasPhoneBottomActions: Bool {
        canTransformControls || hasSaveAction
    }

    @ViewBuilder
    private var phoneBackdrop: some View {
        ZStack {
            RadialGradient(
                colors: [colors.mediaOnStage.opacity(0.14), colors.mediaStage],
                center: .init(x: 0.5, y: 0.42),
                startRadius: 20,
                endRadius: 520
            )
            if canTransformControls,
               let thumb = galleryImage?.previewThumbnail,
               let url = flarePictureURL(thumb.src, local: thumb.local) {
                FlarePicture(url: url, size: .galleryThumbnail) { phase in
                    if case let .success(image) = phase {
                        return AnyView(
                            Image(decorative: image, scale: 1)
                                .resizable()
                                .scaledToFill()
                                .scaleEffect(1.16)
                                .blur(radius: 24)
                                .opacity(0.55)
                        )
                    }
                    return AnyView(EmptyView())
                }
            }
            LinearGradient(
                colors: [
                    Color.black.opacity(0.24),
                    Color.black.opacity(0.06),
                    Color.black.opacity(0.06),
                    Color.black.opacity(0.32),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var phoneToolbar: some View {
        HStack(spacing: FlareSizes.spacingSm) {
            if let author, !author.isEmpty {
                Text(verbatim: author)
                    .font(.system(size: FlareSizes.fontSizeMd, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.44)))
            }
            Spacer(minLength: 0)
            if pages, let galleryIndex, let galleryCount {
                Text(verbatim: "\(galleryIndex + 1) / \(galleryCount)")
                    .font(.system(size: FlareSizes.fontSizeLg))
                    .fixedSize()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.44)))
                    .accessibilityLabel(strings.imagePreviewPosition(galleryIndex + 1, galleryCount))
            }
        }
        .foregroundColor(colors.mediaOnStage)
        .padding(.horizontal, FlareSizes.spacingMd)
        .padding(.vertical, FlareSizes.spacingSm)
    }

    private var phoneBottomOverlay: some View {
        HStack(spacing: FlareSizes.spacingSm) {
            if hasPhoneBottomActions {
                HStack(spacing: FlareSizes.spacingXs) {
                    if canTransformControls {
                        circleButton("rotate", label: strings.imagePreviewRotate) {
                            transform.rotate(minimum: zoomMin)
                            dragOffset = 0
                        }
                        if zoomMax > zoomMin {
                            circleButton(scale > zoomMin ? "zoom-out" : "zoom-in",
                                         label: scale > zoomMin ? strings.imageZoomReset : strings.imageZoomIn, toggleZoom)
                        }
                    }
                    saveKey
                }
            }
            Spacer(minLength: FlareSizes.spacingSm)
            circleButton("close", label: strings.imagePreviewClose, onClose)
                .keyboardShortcut(.cancelAction)
        }
        .foregroundColor(colors.mediaOnStage)
        .padding(.horizontal, FlareSizes.spacingMd)
        .padding(.vertical, FlareSizes.spacingSm)
    }

    /// Screen-reader and hardware-keyboard paging control kept out of the visual image viewport on phones.
    private func accessiblePageButton(_ icon: String, label: String, _ action: (() -> Void)?) -> some View {
        Button { action?() } label: {
            Image(systemName: flareIconSymbol(icon))
                .frame(width: 1, height: 1)
                .opacity(0.01)
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .accessibilityLabel(label)
    }

    private var toolbar: some View {
        HStack(spacing: FlareSizes.spacingSm) {
            circleButton("close", label: strings.imagePreviewClose, onClose)
                .keyboardShortcut(.cancelAction)
            VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                if let author, !author.isEmpty {
                    Text(verbatim: author).font(.system(size: FlareSizes.fontSizeLg, weight: .semibold))
                }
                if let timeLabel, !timeLabel.isEmpty {
                    Text(verbatim: timeLabel).font(.system(size: FlareSizes.fontSizeSm))
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            if pages, let galleryIndex, let galleryCount {
                Text(verbatim: "\(galleryIndex + 1) / \(galleryCount)")
                    .font(.system(size: FlareSizes.fontSizeLg))
                    .fixedSize()
                    .accessibilityLabel(strings.imagePreviewPosition(galleryIndex + 1, galleryCount))
            }
            if canTransformControls {
                circleButton("rotate", label: strings.imagePreviewRotate) {
                    transform.rotate(minimum: zoomMin)
                    dragOffset = 0
                }
                if zoomMax > zoomMin {
                    circleButton(scale > zoomMin ? "zoom-out" : "zoom-in",
                                 label: scale > zoomMin ? strings.imageZoomReset : strings.imageZoomIn, toggleZoom)
                }
            }
            saveKey
        }
        .foregroundColor(colors.mediaOnStage)
        .padding(FlareSizes.spacingSm)
    }

    @ViewBuilder private var saveKey: some View {
        if !downloadState.hasIssue {
            switch FlareMediaKey.resolve(canDownload: onDownload != nil, downloading: downloadState.isDownloading,
                                         saved: downloadState.isSaved, canReveal: onReveal != nil) {
            case .folder?:
                circleButton("folder", label: locateTitle, onReveal)
            case .progress?:
                if let cancel = downloadState.onCancel {
                    circleButton("close", label: strings.mediaCancelSave) { cancel() }
                } else { progressRing }
            case .download?: circleButton("download", label: strings.download, onDownload)
            case nil: EmptyView()
            }
        }
    }

    @ViewBuilder
    private var imageContent: some View {
        if loading {
            ProgressView().tint(colors.mediaOnStage)
        } else if let providedImageContent {
            interactiveImage(providedImageContent)
        } else {
            let original = galleryImage?.thumbnailOnly == true ? "" : imageSrc
            PreviewOriginalImage(source: .init(src: original, local: allowLocalFile),
                                 thumbnail: galleryImage?.previewThumbnail, placeholderDataUrl: galleryImage?.placeholderDataUrl,
                                 aspect: galleryImage?.aspect, animated: galleryImage?.animated == true,
                                 retry: galleryImage?.retry) { image in
                interactiveImage(image.resizable().scaledToFit())
            }
        }
    }

    private func toggleZoom() {
        transform.toggle(minimum: zoomMin, maximum: zoomMax)
        dragOffset = 0
    }

    private func interactiveImage<Content: View>(_ image: Content) -> some View {
        GeometryReader { reader in
            #if os(iOS)
            let aspect = galleryImage?.aspect
            let isLong = aspect.map { $0 > 0 && $0 < 1 && (reader.size.width / $0) > reader.size.height * 1.12 } ?? false
            if isLong, let aspect, transform.turns % 2 == 0, scale <= zoomMin {
                let targetHeight = reader.size.width / aspect
                let bottomClearance = FlareSizes.touchTarget + FlareSizes.spacingLg * 3 + reader.safeAreaInsets.bottom
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        image
                            .frame(width: reader.size.width, height: targetHeight)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2, perform: toggleZoom)
                            .onTapGesture { onClose?() }
                            .accessibilityLabel(alt.flatMap { $0.isEmpty ? nil : $0 } ?? strings.messageImage)
                        Color.clear.frame(height: bottomClearance)
                    }
                }
            } else {
                let frame = transform.frame(reader.size)
                image.frame(width: frame.width, height: frame.height)
                    .rotationEffect(.degrees(Double(transform.turns) * 90))
                    .scaleEffect(scale)
                    .offset(transform.pan)
                    .position(x: reader.size.width / 2, y: reader.size.height / 2)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2, perform: toggleZoom)
                    .onTapGesture { onClose?() }
                    .simultaneousGesture(MagnificationGesture().onChanged { value in
                        transform.zoom(value, minimum: zoomMin, maximum: zoomMax, size: reader.size)
                    }.onEnded { _ in transform.endZoom() })
                    .simultaneousGesture(DragGesture().onChanged { value in
                        if scale > zoomMin { transform.drag(value.translation, size: reader.size) }
                    }.onEnded { _ in transform.endDrag() })
                    .accessibilityLabel(alt.flatMap { $0.isEmpty ? nil : $0 } ?? strings.messageImage)
            }
            #else
            let frame = transform.frame(reader.size)
            image.frame(width: frame.width, height: frame.height)
                .rotationEffect(.degrees(Double(transform.turns) * 90))
                .scaleEffect(scale)
                .offset(transform.pan)
                .position(x: reader.size.width / 2, y: reader.size.height / 2)
                .contentShape(Rectangle())
                .onTapGesture(count: 2, perform: toggleZoom)
                .onTapGesture { onClose?() }
                .simultaneousGesture(MagnificationGesture().onChanged { value in
                    transform.zoom(value, minimum: zoomMin, maximum: zoomMax, size: reader.size)
                }.onEnded { _ in transform.endZoom() })
                .simultaneousGesture(DragGesture().onChanged { value in
                    if scale > zoomMin { transform.drag(value.translation, size: reader.size) }
                }.onEnded { _ in transform.endDrag() })
                .accessibilityLabel(alt.flatMap { $0.isEmpty ? nil : $0 } ?? strings.messageImage)
            #endif
        }
    }

    /// Swipe down to close, while the image is at its resting zoom.
    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: FlareSizes.spacingLg)
            .onChanged { value in
                guard onClose != nil, scale <= zoomMin, abs(value.translation.width) <= abs(value.translation.height) else { return }
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if pages, scale <= zoomMin,
                   let page = Self.page(horizontal: value.translation.width, vertical: value.translation.height) {
                    dragOffset = 0
                    (page == .next ? onNext : onPrevious)?()
                    return
                }
                guard onClose != nil, dragOffset > 0 else { return }
                if Self.closesOnDrag(translation: value.translation.height, predicted: value.predictedEndTranslation.height) {
                    onClose?()
                }
                if reduceMotion { dragOffset = 0 } else { withAnimation(FlareMotion.normalAnimation) { dragOffset = 0 } }
            }
    }

    /// Keep the full touch target around the icon disc.
    private func circleButton(_ icon: String, label: String, _ action: (() -> Void)?) -> some View {
        let side = FlareSizes.componentIconButtonSideMd
        return Button { action?() } label: {
            Image(systemName: flareIconSymbol(icon))
                .font(.system(size: controls.glyph))
                .foregroundColor(action == nil ? colors.textDisabled : colors.mediaOnStage)
                .frame(width: side, height: side).background(Circle().fill(colors.mediaStageShade))
                .flareTouchTarget()
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .flareCompactLayout(width: side, height: side)
        .accessibilityLabel(label)
    }

    private var progressRing: some View {
        FlareMediaDownloadRing(progressPct: downloadState.progressPct)
            .frame(width: FlareSizes.componentIconButtonSideMd, height: FlareSizes.componentIconButtonSideMd)
    }
}

/// Keep horizontal scrolling in the strip separate from the full-size picture's swipe gesture. Tiles are built as they
/// scroll into view and draw thumbnails decoded at the tile's size.
private struct ImagePreviewThumbnails: View {
    let images: [FlareGalleryImage]
    @Binding var selection: Int
    @Environment(\.flareStrings) private var strings
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        GeometryReader { bounds in
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: FlareSizes.spacingSm) {
                        ForEach(images.indices, id: \.self) { index in
                            thumbnail(index).id(index)
                        }
                    }
                    .padding(.horizontal, FlareSizes.spacingSm)
                    .frame(minWidth: bounds.size.width)
                }
                .onAppear { reader.scrollTo(selection, anchor: .center) }
                .onChange(of: selection) { reader.scrollTo($0, anchor: .center) }
            }
        }
        .frame(height: FlareSizes.touchTarget)
        .padding(.vertical, FlareSizes.spacingSm)
    }

    private func thumbnail(_ index: Int) -> some View {
        let source = images[index].thumbnail
        let colors = FlareColors.of(scheme, brand: brand)
        let tile = RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
        return Button { selection = index } label: {
            FlarePicture(url: flarePictureURL(source.src, local: source.local),
                         size: .cover(CGSize(width: FlareSizes.touchTarget, height: FlareSizes.touchTarget), scale: displayScale)) { phase in
                if case let .success(image) = phase {
                    return AnyView(Image(decorative: image, scale: 1).resizable().scaledToFill())
                }
                return AnyView(FlarePicturePlaceholder(dataUrl: images[index].placeholderDataUrl) {
                    colors.mediaStageShade.overlay(IconView("image", size: FlareSizes.iconSizeMd, color: colors.mediaOnStage))
                })
            }
            .frame(width: FlareSizes.touchTarget, height: FlareSizes.touchTarget)
            .clipShape(tile)
            .overlay {
                if selection == index {
                    tile.strokeBorder(colors.mediaOnStage, lineWidth: 1)
                } else {
                    tile.fill(colors.mediaStageShade)
                }
            }
            .contentShape(tile)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(strings.imagePreviewPosition(index + 1, images.count))
        .accessibilityAddTraits(selection == index ? .isSelected : [])
    }
}

/// The key at the top right of the image preview and the video player: the folder once the media is saved and the host
/// can show it, the progress while it is being saved, else the download; none without a download handler.
enum FlareMediaKey: Equatable {
    case download, progress, folder

    static func resolve(canDownload: Bool, downloading: Bool, saved: Bool, canReveal: Bool) -> FlareMediaKey? {
        guard canDownload else { return nil }
        if saved && canReveal { return .folder }
        return downloading ? .progress : .download
    }
}

/// A download under way over the dark media chrome, in place of the download key: a ring filling with `progressPct`
/// (0–100) and the number inside it, read as the download key's name with the percent. The image preview and the
/// video player share it.
struct FlareMediaDownloadRing: View {
    let progressPct: Int
    @Environment(\.flareStrings) private var strings

    var body: some View {
        let pct = min(max(progressPct, 0), 100)
        ZStack {
            Circle().stroke(.white.opacity(0.3), lineWidth: 2)
            Circle().trim(from: 0, to: CGFloat(pct) / 100)
                .stroke(.white, lineWidth: 2).rotationEffect(.degrees(-90))
            Text("\(pct)").font(.system(size: FlareSizes.fontSize2xs)).foregroundColor(.white)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(strings.download)
        .accessibilityValue("\(pct)%")
    }
}
