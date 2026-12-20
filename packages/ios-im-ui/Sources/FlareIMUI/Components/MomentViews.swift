import SwiftUI

// MARK: - TopicChip

/// A tappable topic tag rendered as "#topic" in the brand colour.
/// Spec: Moments/TopicChip (`TopicChipView`).
public struct TopicChipView: View {
    private let topic: String
    private let onTap: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(topic: String, onTap: (() -> Void)? = nil) {
        self.topic = topic; self.onTap = onTap
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        // Inherits the surrounding text size (no hard-coded 14) — Android / Flutter parity.
        Button { onTap?() } label: {
            Text("#\(topic)")
                .fontWeight(.medium)
                .foregroundColor(colors.primaryText)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - CommentThread

/// A vertical list of moment comments — each an inline "name[ replying to name]：text".
/// Spec: Moments/CommentThread (`CommentThreadView`).
///
/// A comment is a control only when the host handles it (G18): with `onSelect` each row is one button named
/// "回复 {name}：{text}". The author's name opens the author only with `onSelectAuthor`: inside a selectable
/// row it is a pointer shortcut (VoiceOver reaches the row, which names the author), in a plain row it is
/// the control. Names read in the accessible primary text colour.
///
/// A comment longer than `maxLines` lines (3 in the feed; a detail view passes 5) folds behind 展开 / 收起 (the Vue
/// `MomentCommentRow` rule; 0 never folds). The comment `focusCommentId` names is the located one: it starts open,
/// sits on the selected surface with a bar at its leading edge and `focusLabel` (已定位评论) over it, and the label
/// is announced. The row carries the comment's id, so a host's `ScrollViewReader` can scroll to it.
public struct CommentThreadView: View {
    private let comments: [MomentComment]
    private let onSelect: ((MomentComment) -> Void)?
    private let onSelectAuthor: ((String) -> Void)?
    private let maxLines: Int
    private let focusCommentId: String?
    private let focusLabel: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    /// Comments open past `maxLines`.
    @State private var expanded: Set<String>
    /// Comments measured to run past `maxLines` at the drawn width.
    @State private var overflowing: Set<String> = []

    public init(comments: [MomentComment],
                onSelect: ((MomentComment) -> Void)? = nil,
                onSelectAuthor: ((String) -> Void)? = nil,
                maxLines: Int = 3, focusCommentId: String? = nil, focusLabel: String? = nil) {
        self.comments = comments; self.onSelect = onSelect; self.onSelectAuthor = onSelectAuthor
        self.maxLines = maxLines; self.focusCommentId = focusCommentId; self.focusLabel = focusLabel
        _expanded = State(initialValue: focusCommentId.map { Set([$0]) } ?? [])
    }

    /// The vertical room around each comment line.
    static let rowInset: CGFloat = 3
    private static let nameFont = Font.system(size: FlareSizes.fontSizeMd, weight: .medium)
    private static let bodyFont = Font.system(size: FlareSizes.fontSizeMd)

    /// Whether a comment gets 展开 / 收起: it was measured past `maxLines`, or — before it is measured — its own line
    /// breaks already make more lines than that.
    static func folds(_ comment: MomentComment, maxLines: Int, measured: Bool) -> Bool {
        maxLines > 0 && (measured || comment.text.split(separator: "\n", omittingEmptySubsequences: false).count > maxLines)
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(comments) { comment in
                row(colors, comment)
            }
        }
    }

    private func row(_ colors: FlareColors, _ comment: MomentComment) -> some View {
        let focused = comment.id == focusCommentId
        let open = expanded.contains(comment.id)
        return VStack(alignment: .leading, spacing: 0) {
            if focused, let focusLabel {
                Text(focusLabel).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.primaryText)
                    .padding(.top, Self.rowInset)
            }
            commentLine(colors, comment, lines: maxLines > 0 && !open ? maxLines : nil)
            if Self.folds(comment, maxLines: maxLines, measured: overflowing.contains(comment.id)) {
                Button { expanded.formSymmetricDifference([comment.id]) } label: {
                    Text(open ? strings.collapse : strings.expand)
                        .font(.system(size: FlareSizes.fontSizeMd))
                        .foregroundColor(colors.primaryText)
                        .flareTouchTarget(alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, focused ? FlareSizes.spacingSm : 0)
        .background(focused ? colors.bgSelected : Color.clear)
        .overlay(alignment: .leading) {
            if focused { Rectangle().fill(colors.borderSelected).frame(width: 2) }
        }
        .id(comment.id)
        .onAppear { if focused, let focusLabel { flareAnnounce(focusLabel) } }
    }

    @ViewBuilder
    private func commentLine(_ colors: FlareColors, _ comment: MomentComment, lines: Int?) -> some View {
        let line = Self.line(colors, comment, strings: strings)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .topLeading) {
                if lines != nil { overflowProbe(colors, comment) }
            }
            .padding(.vertical, Self.rowInset)
            .contentShape(Rectangle())
        if let onSelect {
            Button { onSelect(comment) } label: { line }
                .buttonStyle(.plain)
                .accessibilityLabel(strings.momentReplyToComment(comment.author.name, comment.text))
                .overlay(alignment: .topLeading) { authorShortcut(comment, inControl: true) }
        } else {
            line.overlay(alignment: .topLeading) { authorShortcut(comment, inControl: false) }
        }
    }

    /// The author's name as its own hit area, laid exactly over the name that starts the line: an
    /// invisible copy of the name in the same font, so the line keeps drawing it.
    @ViewBuilder
    private func authorShortcut(_ comment: MomentComment, inControl: Bool) -> some View {
        if let onSelectAuthor {
            Button { onSelectAuthor(comment.author.id) } label: {
                Text(comment.author.name).font(Self.nameFont).foregroundColor(.clear)
                    .padding(.top, Self.rowInset)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(comment.author.name)
            .accessibilityHidden(inControl)
        }
    }

    /// The whole comment at the drawn width, never shown: taller than the clamped line means it runs past `maxLines`.
    private func overflowProbe(_ colors: FlareColors, _ comment: MomentComment) -> some View {
        GeometryReader { shown in
            Self.line(colors, comment, strings: strings)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: shown.size.width, alignment: .leading)
                .background(GeometryReader { full in
                    let runsOver = full.size.height > shown.size.height + 1
                    Color.clear
                        .onAppear { measured(comment.id, runsOver) }
                        .onChange(of: runsOver) { measured(comment.id, $0) }
                })
                .hidden()
        }
        .accessibilityHidden(true)
    }

    private func measured(_ id: String, _ runsOver: Bool) {
        guard runsOver != overflowing.contains(id) else { return }
        overflowing.formSymmetricDifference([id])
    }

    static func line(_ colors: FlareColors, _ comment: MomentComment, strings: FlareStrings) -> Text {
        var text = Text(comment.author.name).font(nameFont).foregroundColor(colors.primaryText)
        if let replyTo = comment.replyToName {
            text = text
                + Text(" \(strings.momentReplyTo) ").font(bodyFont).foregroundColor(colors.textTertiary)
                + Text(replyTo).font(nameFont).foregroundColor(colors.primaryText)
        }
        return text
            + Text("：").font(bodyFont).foregroundColor(colors.textTertiary)
            + Text(comment.text).font(bodyFont).foregroundColor(colors.textPrimary)
    }
}

// MARK: - MomentActionPopover

/// Share comes first. Owners can delete after the host confirms, other readers
/// can report. Reactions and comments stay directly accessible under the post.
public struct MomentActionPopoverView: View {
    private let onShare: (() -> Void)?
    private let onDelete: (() -> Void)?
    private let onReport: (() -> Void)?
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareCompactOverlays) private var compact

    public init(onShare: (() -> Void)? = nil, onDelete: (() -> Void)? = nil, onReport: (() -> Void)? = nil) {
        self.onShare = onShare
        self.onDelete = onDelete
        self.onReport = onReport
    }

    func items(_ strings: FlareStrings) -> [FlareActionItem] {
        var options: [FlareActionItem] = []
        if onShare != nil {
            options.append(.init(id: "share", label: strings.momentShare, icon: "share"))
        }
        if onDelete != nil {
            options.append(.init(id: "delete", label: strings.delete, icon: "delete", group: "danger", danger: true))
        } else if onReport != nil {
            options.append(.init(id: "report", label: strings.report, icon: "report"))
        }
        return options
    }

    public var body: some View {
        if let menu = menu(compact: compact, strings: strings) {
            menu.id(compact)
        }
    }

    func menu(compact: Bool, strings: FlareStrings) -> ActionMenuView<FlareHeaderIconLabel>? {
        let options = items(strings)
        guard !options.isEmpty else { return nil }
        return ActionMenuView(items: options, accessibilityLabel: strings.momentActions, title: strings.momentOptionsTitle,
                              presentation: compact ? .options : .anchored, onSelect: select) {
            FlareHeaderIconLabel(menuIcon: "more")
        }
    }

    private func select(_ id: String) {
        switch id {
        case "share": onShare?()
        case "delete": onDelete?()
        case "report" where onDelete == nil: onReport?()
        default: break
        }
    }
}

// MARK: - MomentsCoverHeader

/// A compact identity row or a header with an overlapping avatar and cover.
/// A host-provided local photo takes precedence over the remote address.
/// The change-cover and avatar controls appear only with their callbacks.
public struct MomentsCoverHeaderView: View {
    let userId: String
    let name: String
    let coverURL: String?
    let coverImage: Image?
    let avatarURL: String?
    let avatarLocalPath: String?
    let signature: String?
    let onEditCover: (() -> Void)?
    let onAvatar: (() -> Void)?
    @Environment(\.colorScheme) var scheme
    @Environment(\.flareBrandTheme) var flareBrandTheme
    @Environment(\.flareStrings) var strings

    public init(userId: String, name: String, coverURL: String? = nil, coverImage: Image? = nil,
                avatarURL: String? = nil, avatarLocalPath: String? = nil, signature: String? = nil,
                onEditCover: (() -> Void)? = nil, onAvatar: (() -> Void)? = nil) {
        self.userId = userId
        self.name = name
        self.coverURL = coverURL
        self.coverImage = coverImage
        self.avatarURL = avatarURL
        self.avatarLocalPath = avatarLocalPath
        self.signature = signature
        self.onEditCover = onEditCover
        self.onAvatar = onAvatar
    }

    static func coverHeight(hasImage: Bool) -> CGFloat {
        hasImage ? FlareSizes.componentRichCardCompactWidth : .zero
    }
}

// MARK: - MomentComposer

/// Moment composer card — text, an image grid with add / remove, and location /
/// visibility rows. Spec: Moments/MomentComposer (`MomentComposerView`). `imageUpload` (Vue's `images` slot) takes the
/// grid's place, typically a ``MediaUploadView`` with each picture's upload state; `images` still counts for 发表.
/// Where a ``MomentComposerView`` sits (Vue `layout`): `card` is a 360pt floating card; `page` fills the drawer or
/// page holding it, edge to edge, with no frame of its own.
public enum MomentComposerLayout: Sendable { case card, page }

public struct MomentComposerView: View {
    private let layout: MomentComposerLayout
    private let images: [String]
    private let maxImages: Int
    private let location: String?
    private let visibility: String?
    private let busy: Bool
    private let onSubmit: ((String) -> Void)?
    private let onCancel: (() -> Void)?
    private let onAddImage: (() -> Void)?
    private let onRemoveImage: ((Int) -> Void)?
    private let onPickLocation: (() -> Void)?
    private let onPickVisibility: (() -> Void)?
    private let imageUpload: AnyView?
    private let locationInput: Binding<String>?
    private let locationPlaceholder: String?
    private let submitError: String?
    private let submitDisabled: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    /// With a location binding, the row edits in place. A failed submit keeps
    /// the draft and offers a retry. Blocking just submission leaves Cancel available.
    public init(images: [String] = [], maxImages: Int = 9, location: String? = nil,
                visibility: String? = nil, busy: Bool = false,
                onSubmit: ((String) -> Void)? = nil, onCancel: (() -> Void)? = nil,
                onAddImage: (() -> Void)? = nil, onRemoveImage: ((Int) -> Void)? = nil,
                onPickLocation: (() -> Void)? = nil, onPickVisibility: (() -> Void)? = nil,
                imageUpload: AnyView? = nil, layout: MomentComposerLayout = .card,
                locationInput: Binding<String>? = nil, locationPlaceholder: String? = nil,
                submitError: String? = nil, submitDisabled: Bool = false) {
        self.layout = layout
        self.images = images; self.maxImages = maxImages; self.location = location
        self.visibility = visibility; self.busy = busy
        self.onSubmit = onSubmit; self.onCancel = onCancel; self.onAddImage = onAddImage
        self.onRemoveImage = onRemoveImage; self.onPickLocation = onPickLocation
        self.onPickVisibility = onPickVisibility; self.imageUpload = imageUpload
        self.locationInput = locationInput
        self.locationPlaceholder = locationPlaceholder
        self.submitError = submitError
        self.submitDisabled = submitDisabled
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        MomentComposerEditor(layout: layout, colors: colors, busy: busy, hasImages: !images.isEmpty,
                             submitDisabled: submitDisabled, submitError: submitError,
                             location: location, locationPlaceholder: locationPlaceholder, visibility: visibility,
                             onSubmit: onSubmit, onCancel: onCancel, onPickLocation: onPickLocation,
                             locationInput: locationInput, onPickVisibility: onPickVisibility) {
            if let imageUpload {
                imageUpload.padding(.horizontal, FlareSizes.spacing2md).padding(.bottom, FlareSizes.spacingMd)
            } else {
                grid(colors).disabled(busy)
            }
        }
        .modifier(MomentComposerFrame(layout: layout, colors: colors))
    }

    @ViewBuilder
    private func grid(_ colors: FlareColors) -> some View {
        if !images.isEmpty || images.count < maxImages {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(Array(images.enumerated()), id: \.offset) { index, urlStr in
                    thumb(colors, urlStr, index)
                }
                if images.count < maxImages {
                    addTile(colors)
                }
            }
            .padding(.horizontal, FlareSizes.spacing2md).padding(.bottom, 12)
        }
    }

    private func thumb(_ colors: FlareColors, _ urlStr: String, _ index: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let url = URL(string: urlStr) {
                    AsyncImage(url: url) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        colors.bgSecondary
                    }
                } else {
                    colors.bgSecondary
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Button { onRemoveImage?(index) } label: {
                ZStack {
                    Circle().fill(Color(.sRGB, red: 17 / 255, green: 19 / 255, blue: 24 / 255, opacity: 0.55))
                    Image(systemName: flareIconSymbol("close")).font(.system(size: 9, weight: .bold)).foregroundColor(.white)
                }
                .frame(width: 18, height: 18)
                // The badge keeps its corner; its 44pt target reaches over the thumbnail.
                .flareTouchTarget()
            }
            .buttonStyle(.plain)
            .flareCompactLayout(width: 18, height: 18)
            .accessibilityLabel(strings.removeImage)
            .padding(2)
        }
    }

    private func addTile(_ colors: FlareColors) -> some View {
        Button { onAddImage?() } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(colors.bgSecondary)
                RoundedRectangle(cornerRadius: 8)
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [4]))
                    .foregroundColor(colors.borderHover)
                Image(systemName: flareIconSymbol("add")).font(.system(size: 26)).foregroundColor(colors.textTertiary)
            }
            .aspectRatio(1, contentMode: .fit)
            // A grid cell is wider than 44pt; the minimum holds when the composer is narrow too.
            .flareTouchTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(strings.addImage)
    }

}

// MARK: - MomentCard

/// A single moment in the feed — author, text, photos, location, meta actions,
/// and a likes / comments engagement panel. Spec: Moments/MomentCard (`MomentCardView`).
///
/// The text opens the post. An image-only post uses its timestamp for that action,
/// so images always lead to their own preview. Share lives under the ellipsis.
///
/// People and comments are controls only when the host handles them (G18): the author's name with
/// `onSelectAuthor` (the avatar then repeats it for pointers and stays out of VoiceOver), each liker with
/// `onSelectLiker`, each comment with `onSelectComment` (see ``CommentThreadView``); otherwise they are text.
/// Names read in the accessible primary text colour. Comments fold past `commentMaxLines` (3; a detail view passes
/// 5), and `focusCommentId` / `focusCommentLabel` mark the located comment (``CommentThreadView``).
/// How a ``MomentCardView`` sits (Vue `appearance`): `card` floats on its own rounded, shadowed surface; `feed` is a
/// flat full-width item with a hairline under it. A detail modal owns its own surface and shows all post text.
public enum MomentCardAppearance: Sendable { case card, feed, detail }

public struct MomentCardView: View {
    private let moment: Moment
    private let appearance: MomentCardAppearance
    private let canDelete: Bool
    private let canReport: Bool
    private let onOpen: (() -> Void)?
    private let onShare: (() -> Void)?
    private let onLike: (() -> Void)?
    private let onComment: (() -> Void)?
    private let onDelete: (() -> Void)?
    private let onReport: (() -> Void)?
    private let onOpenImage: ((Int) -> Void)?
    private let onSelectAuthor: ((String) -> Void)?
    private let onSelectLiker: ((String) -> Void)?
    private let onSelectComment: ((MomentComment) -> Void)?
    private let commentMaxLines: Int
    private let focusCommentId: String?
    private let focusCommentLabel: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareCompactOverlays) private var compact
    @ScaledMetric(relativeTo: .body) private var bodySize = FlareTextRoles.listRowMobile.fontSize
    @State private var expanded = false

    /// A body longer than this, or than ``foldLines`` lines, folds behind 展开 / 收起 (the Vue card's rule).
    static let foldCharacters = 280
    static let foldLines = 6

    static func folds(_ text: String) -> Bool {
        text.count > foldCharacters || text.split(separator: "\n", omittingEmptySubsequences: false).count > foldLines
    }

    public init(moment: Moment, canDelete: Bool = false, canReport: Bool = false,
                onOpen: (() -> Void)? = nil, onShare: (() -> Void)? = nil,
                onLike: (() -> Void)? = nil,
                onComment: (() -> Void)? = nil, onDelete: (() -> Void)? = nil,
                onReport: (() -> Void)? = nil,
                onOpenImage: ((Int) -> Void)? = nil, onSelectAuthor: ((String) -> Void)? = nil,
                onSelectLiker: ((String) -> Void)? = nil, onSelectComment: ((MomentComment) -> Void)? = nil,
                commentMaxLines: Int = 3, focusCommentId: String? = nil, focusCommentLabel: String? = nil,
                appearance: MomentCardAppearance = .card) {
        self.moment = moment; self.appearance = appearance; self.canDelete = canDelete; self.canReport = canReport
        self.onOpen = onOpen
        self.onShare = onShare
        self.onLike = onLike; self.onComment = onComment
        self.onDelete = onDelete; self.onReport = onReport
        self.onOpenImage = onOpenImage; self.onSelectAuthor = onSelectAuthor
        self.onSelectLiker = onSelectLiker; self.onSelectComment = onSelectComment
        self.commentMaxLines = commentMaxLines; self.focusCommentId = focusCommentId
        self.focusCommentLabel = focusCommentLabel
    }

    private var hasEngagement: Bool { !moment.likes.isEmpty || !moment.comments.isEmpty }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: 0) {
            header(colors)
            if let text = moment.text, !text.isEmpty {
                postText(text, colors)
            } else if !moment.images.isEmpty {
                Color.clear.frame(height: 13)
            }
            if !moment.images.isEmpty {
                ImageGridView(images: moment.images, onOpen: onOpenImage)
            }
            if let location = moment.location, !location.isEmpty {
                HStack(spacing: 3) {
                    IconView("location", size: FlareSizes.fontSizeMd, color: colors.primaryText)
                    Text(location).font(.system(size: FlareSizes.fontSizeSm))
                }
                .foregroundColor(colors.primaryText)
                .opacity(0.8)
                .padding(.top, FlareSizes.spacingSm)
            }
            if onLike != nil || onComment != nil { actions(colors).padding(.top, FlareSizes.spacingSm) }
            if hasEngagement || appearance == .detail {
                engagement(colors).padding(.top, appearance == .card ? FlareSizes.spacing2sm : FlareSizes.spacingXs)
            }
        }
        .padding(.horizontal, FlareSizes.controlPadXMd)
        .padding(.vertical, FlareSizes.spacingXl)
        .modifier(MomentCardSurface(appearance: appearance, colors: colors, dark: scheme == .dark))
    }

    private func header(_ colors: FlareColors) -> some View {
        HStack(spacing: FlareSizes.spacing2sm) {
            authorAvatar
            VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                authorName(colors)
                if let time = moment.time, !time.isEmpty {
                    openTarget(enabled: moment.text?.isEmpty ?? true) {
                        Text(time).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textSecondary)
                    }
                }
            }
            Spacer(minLength: .zero)
            MomentActionPopoverView(onShare: onShare, onDelete: canDelete ? onDelete : nil,
                                    onReport: canReport && !canDelete ? onReport : nil)
                .id(moment.id)
        }
    }

    @ViewBuilder
    private func openTarget<Content: View>(enabled: Bool = true, @ViewBuilder content: () -> Content) -> some View {
        if enabled, let onOpen {
            Button(action: onOpen) { content().contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint(strings.momentDetailTitle)
        } else {
            content()
        }
    }

    private func postText(_ text: String, _ colors: FlareColors) -> some View {
        let folds = appearance != .detail && Self.folds(text)
        return VStack(alignment: .leading, spacing: 0) {
            openTarget {
                Text(text)
                    .font(.system(size: bodySize))
                    .lineSpacing(bodySize * 0.5)
                    .foregroundColor(colors.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(folds && !expanded ? Self.foldLines : nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: bodySize * 1.7, alignment: .leading)
                    .padding(.top, FlareSizes.spacing2md)
                    .padding(.bottom, 13)
            }
            if folds {
                Button { expanded.toggle() } label: {
                    Text(expanded ? strings.collapse : strings.expand)
                        .font(.system(size: FlareSizes.fontSizeMd))
                        .foregroundColor(colors.primaryText)
                        .flareTouchTarget()
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var authorAvatar: some View {
        let avatar = AvatarView(userId: moment.author.id, displayName: moment.author.name,
                                avatarURL: moment.author.avatarURL, localPath: moment.author.avatarLocalPath,
                                size: FlareSizes.componentListAvatarSize)
        if let onSelectAuthor {
            // The avatar repeats the name control: a pointer shortcut kept out of VoiceOver.
            Button { onSelectAuthor(moment.author.id) } label: { avatar }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
        } else {
            avatar
        }
    }

    /// A person's name as the card draws it: in the accessible primary text colour, never the raw brand
    /// primary, which is too dark to read on the dark theme.
    static func personName(_ name: String, colors: FlareColors, size: CGFloat, weight: Font.Weight = .regular) -> Text {
        Text(name).font(.system(size: size, weight: weight)).foregroundColor(colors.primaryText)
    }

    @ViewBuilder
    private func authorName(_ colors: FlareColors) -> some View {
        let role = compact ? FlareTextRoles.listRowMobile : FlareTextRoles.listRow
        let name = Text(moment.author.name).font(role.font.weight(.semibold)).foregroundColor(colors.textPrimary)
        if let onSelectAuthor {
            Button { onSelectAuthor(moment.author.id) } label: { name }.buttonStyle(.plain)
        } else {
            name
        }
    }

    private func actions(_ colors: FlareColors) -> some View {
        FlareFlowLayout(spacing: FlareSizes.spacing2xs) {
            if let onLike {
                let liked = moment.likedBySelf
                let tint = liked ? colors.primaryText : colors.textSecondary
                engagementAction(liked ? strings.momentLiked : strings.like, color: tint,
                                 selected: liked, onTap: onLike) {
                    IconView("heart", size: 18, color: tint)
                }
            }
            if let onComment {
                engagementAction(strings.comment, color: colors.textSecondary, onTap: onComment) {
                    QuickMenuOutline.comment.fill(colors.textSecondary).frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private func engagementAction<Icon: View>(_ title: String, color: Color, selected: Bool = false,
                                              onTap: @escaping () -> Void,
                                              @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: onTap) {
            HStack(spacing: 7) {
                icon()
                Text(title).font(.system(size: bodySize, weight: .medium)).foregroundColor(color)
            }
            .padding(.horizontal, FlareSizes.spacing2sm)
            .frame(minWidth: FlareSizes.touchTargetMin, minHeight: FlareSizes.touchTargetMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(selected ? strings.unlike : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Likes and comments under one hairline, inside the card (Vue `__engagement`): no second surface.
    private func engagement(_ colors: FlareColors) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
            if !moment.likes.isEmpty {
                likesRow(colors)
            }
            if appearance == .detail {
                HStack(spacing: FlareSizes.spacingXs) {
                    Text(strings.momentCommentsTitle)
                        .font(.system(size: FlareSizes.fontSizeMd, weight: .semibold))
                        .foregroundColor(colors.textPrimary)
                    Text(String(moment.comments.count))
                        .font(.system(size: FlareSizes.fontSizeSm))
                        .foregroundColor(colors.textTertiary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, FlareSizes.spacingSm)
                if moment.comments.isEmpty {
                    Text(strings.momentNoComments)
                        .font(.system(size: FlareSizes.fontSizeSm))
                        .foregroundColor(colors.textTertiary)
                        .padding(.vertical, FlareSizes.spacingSm)
                }
            }
            if !moment.comments.isEmpty {
                CommentThreadView(comments: moment.comments,
                                  onSelect: onSelectComment,
                                  onSelectAuthor: onSelectAuthor,
                                  maxLines: commentMaxLines, focusCommentId: focusCommentId,
                                  focusLabel: focusCommentLabel ?? (appearance == .detail ? strings.momentLocatedComment : nil))
            }
        }
        .padding(.top, FlareSizes.spacingSm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(colors.borderPrimary).frame(height: 1) }
    }

    private func likesRow(_ colors: FlareColors) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "heart").font(.system(size: 14)).foregroundColor(colors.errorText)
                .padding(.top, 2)
            FlareFlowLayout(spacing: 0, lineSpacing: 2) {
                ForEach(Array(moment.likes.enumerated()), id: \.element.id) { index, like in
                    let name = Self.personName(index < moment.likes.count - 1 ? "\(like.name), " : like.name,
                                               colors: colors, size: FlareSizes.fontSizeMd)
                    if let onSelectLiker {
                        // Named by the person, without the separator drawn after the name.
                        Button { onSelectLiker(like.id) } label: { name }
                            .buttonStyle(.plain)
                            .accessibilityLabel(like.name)
                    } else {
                        name
                    }
                }
            }
        }
    }
}

/// The ground of a ``MomentCardView`` for its appearance.
private struct MomentCardSurface: ViewModifier {
    let appearance: MomentCardAppearance
    let colors: FlareColors
    let dark: Bool

    func body(content: Content) -> some View {
        switch appearance {
        case .card:
            // The card floats on an elevated surface with a deeper dark-mode shadow.
            content
                .background(RoundedRectangle(cornerRadius: 18).fill(colors.bgElevated))
                .shadow(color: Color.black.opacity(dark ? 0.5 : 0.1), radius: 20, y: 8)
        case .feed:
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(colors.bgPrimary)
                .overlay(alignment: .bottom) { Rectangle().fill(colors.borderPrimary).frame(height: 1) }
        case .detail:
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The composer's own frame for its layout: the floating card, or none on a page.
private struct MomentComposerFrame: ViewModifier {
    let layout: MomentComposerLayout
    let colors: FlareColors

    func body(content: Content) -> some View {
        switch layout {
        case .card:
            content
                .frame(width: 360)
                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).fill(colors.bgPrimary)
                    .overlay(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).stroke(colors.borderPrimary, lineWidth: 1)))
                .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusXl))
                .shadow(color: Color.black.opacity(0.16), radius: 28, y: 12)
        case .page:
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(colors.bgPrimary)
        }
    }
}
