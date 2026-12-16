import SwiftUI

/// The message thread — grouping, media state, load-older. Spec:
/// Message/MessageList (`MessageListView`). Uses a lazy stack (O(visible));
/// order is oldest→newest. The host feeds `messages` from the timeline view.
///
/// The list opens at the newest message, at the bottom. Messages added at the end keep a reader who is at the
/// bottom there, and bring the reader down when one of them is the reader's own; a reader who scrolled up stays
/// where they are and gets ``ScrollToLatestView`` with the count of the messages below. Older messages added
/// above keep the visible message in place, and a viewport that resizes keeps a reader at the bottom there
/// (``TimelineFollow``, the Vue list's rules). Jumps are not animated.
///
/// Paging (`spec/message-list-paging-vectors.json`): the older end above the timeline and, for a window detached from
/// the latest (`hasNewer`), the newer end below it draw a spinner while loading, else the error and the load or retry
/// button. The list asks for a page by itself (`onLoadOlder`, `onLoadNewer`) when the reader moves within 160 pt of
/// that edge. A detached window shows ``ScrollToLatestView`` without a count, which asks the host for the latest
/// window (`onJumpToLatest`); that window opens at its newest message. A newer page read into a detached window keeps
/// the reader on the rows they are reading. A window the host replaces as a whole (`windows`: `windowId` changed, the
/// latest window the reader asked for, or no row left in common) opens at its newest row, keeps nothing of the reader's
/// place in the old one, and asks for no page by itself until the reader moves it. A located row stays where the
/// locate put it until the reader moves: a page that lands meanwhile keeps it in the middle (`locateAfterReplace`).
public struct MessageListView: View {
    private let hasOlder: Bool
    private let olderError: String?
    private let loadOlderText: String?
    private let onLoadOlder: (() -> Void)?
    let hasNewer: Bool
    let followInitialSync: Bool
    private let loadingNewer: Bool
    private let newerError: String?
    private let onLoadNewer: (() -> Void)?
    let onJumpToLatest: (() -> Void)?
    let windowId: String?
    let onAtBottomChange: ((Bool) -> Void)?
    let onVisibleTail: ((String) -> Void)?
    let conversationId: String?
    /// Whether the reader is at the bottom (`atBottom`), as last told to the host, for ``bottomConversationId``.
    @Environment(\.imageRetry) var imageRetry
    @Environment(\.onGalleryShow) var onGalleryShow
    @State var bottom = FlareMessageListPaging.BottomReport()
    @State var bottomConversationId: String?
    @State private var requested = false
    @State private var requestedNewer = false
    /// Whether the reader asked for the latest window, and whether the window was detached since the rows last changed.
    @State var paging = TimelinePaging()
    /// How far the first row's top is above the viewport's top and the end below its bottom, as last reported;
    /// nil until the row is laid out.
    @State private var pagingFromTop: CGFloat?
    @State private var pagingFromBottom: CGFloat?
    /// The window a fill last asked for: its first and last rows and how far it overflowed. A page that brings no rows
    /// does not ask again.
    @State private var fillAskedFor: String?
    /// The bottom-most visible row (iOS 17 and later): the reading position the scroll view keeps when rows are
    /// added above it.
    @State var visibleId: String?
    @State var readingPosition = TimelineReadingPosition()
    @State var coordinateSpace = UUID()
    /// The quoted row a quote tap asked for; each tap bumps the generation, so a repeated
    /// tap on the same quote scrolls again.
    @State var locatedId: String?
    @State private var locateMark: FlareLocateMark = .none
    /// Where VoiceOver is reading. Moving it is accessibility-only on this platform — it changes
    /// nothing about keyboard focus — so a jump can take the reader to the row it landed on.
    @AccessibilityFocusState var readingCursor: String?
    @State var locateGeneration = 0
    /// This list's identity on the host's handle: a list that goes away only lets go of an attachment
    /// it still owns.
    @State private var controllerToken = UUID()
    /// Where the reader is, and whether new messages bring the list down.
    @State var follow = TimelineFollow()
    /// The message ids the timeline last drew, to tell messages added at the end from older ones added above.
    @State var timelineIds: [String] = []
    /// Bumped to go to the newest message.
    @State var jumpGeneration = 0
    /// The bottom-most visible row on the iOS 16 path, where the system reports one: read, never written.
    @State var legacyVisibleId: String?
    @Environment(\.flareCompactOverlays) var compactTimeline
    @Environment(\.flareLegacyTimelineScrolling) var legacyTimelineScrolling
    @Environment(\.flareTimelineBelowCountObserver) var timelineBelowCountObserver
    let messages: [FlareMessageData]
    let currentUserId: String
    let conversationKind: FlareConversationKind
    private let loading: Bool
    private let loadingOlder: Bool
    private let emptyText: String?
    /// Replaces the whole empty state, for a timeline that is empty for a reason only the host
    /// knows — a filter, a first conversation, a chat nobody has written in yet. `emptyText`
    /// stays the shorthand for changing only the line.
    private let empty: AnyView?
    let mediaDownloadStates: [String: FlareMediaDownloadState]
    let onMessageLongPress: ((FlareMessageData) -> Void)?
    let onMediaAction: ((FlareMessageData, FlareMessageContent) -> Void)?
    let onMediaDownload: ((FlareMessageData, FlareMessageContent) -> Void)?
    let onMediaReveal: ((FlareMessageData, FlareMessageContent) -> Void)?
    let onOpenFile: ((FlareMessageData, FlareFileContent) -> Void)?
    let onOpenLink: ((FlareMessageData, String) -> Void)?
    let onVote: ((FlareMessageData, Int) -> Void)?
    let onTaskToggle: ((FlareMessageData, Bool) -> Void)?
    let onCardOpen: ((FlareMessageData, String) -> Void)?
    let onLocationOpen: ((FlareMessageData, FlareLocationContent) -> Void)?
    let onResend: ((FlareMessageData) -> Void)?
    let resendDisabledReason: String?
    let multiSelectMode: Bool
    let selectedIds: Set<String>
    let onToggleSelect: ((String) -> Void)?
    let onSwipeReply: ((FlareMessageData) -> Void)?
    let showIncomingAvatar: Bool
    let showSelfAvatar: Bool
    let showGroupSenderName: Bool
    let onReact: ((FlareMessageData, String) -> Void)?
    let onLocateMessage: ((String) -> Void)?
    let unreadFromId: String?
    let footer: AnyView?
    private let controller: FlareMessageListController?
    let onReadReceiptOpen: ((FlareMessageData) -> Void)?
    let onAvatarTap: ((FlareMessageData) -> Void)?
    let menu: FlareMessageMenuSource?
    /// The timeline's media defaults: the full-screen viewer and one voice message at a time.
    @StateObject var mediaSession = FlareMediaSession()
    /// Rows without a menu snapshot that came on screen, asked for in one call per turn of the run loop.
    @StateObject var menuPrefetcher = FlareMessageMenuPrefetcher()
    /// A single active surface, keyed to a live row instead of retaining its old permissions.
    @State var menuTarget: MessageMenuTarget?
    /// A long-pressed message whose snapshot the host is still reading: its sheet opens once the snapshot is there.
    @State var pendingMenuId: String?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) var strings
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.locale) var locale
    @Environment(\.flareContentSurfaces) var contentSurfaces

    /// - Parameters:
    ///   - onMediaAction: Takes every media tap. Without it the list opens images and videos in the
    ///     kit's full-screen viewer and plays voice messages in their bubbles, one at a time, stopping
    ///     when the list goes away. Files, locations and links always go to the host.
    ///   - mediaDownloadStates: The host's media download states by message id
    ///     (``FlareMediaDownloadState``). A file card's key, and the key of the image preview and the video
    ///     player, show a download, the save's progress, or once the media is saved a folder. A viewer that
    ///     is open follows the states as they change.
    ///   - onMediaDownload: Offered as the download key of the kit's image preview and video player, and as
    ///     the key at the trailing edge of every file card; without it none of them has a key. A tapped
    ///     picture opens the conversation's gallery, every picture of `messages` in timeline order, and each
    ///     one's key downloads that picture with the message it belongs to; a video's key downloads that video.
    ///   - onMediaReveal: The folder key of a saved file, picture or video (message, the content): the host
    ///     shows it where it was saved — or, finding it gone, passes `idle` for it again, and the key is a
    ///     download once more. Album actions use the original index via the menu source.
    ///   - onOpenFile: A file tap when there is no `onMediaAction`: the host opens the file (after
    ///     ``safeExternalURL(_:)`` for a remote one), and images, videos and voice keep the kit defaults.
    ///   - onOpenLink: A tapped link, in a text body or on a link card, with its raw URL. Without it the
    ///     timeline opens a web address after ``safeExternalURL(_:)`` and opens nothing else.
    ///   - onVote: A tapped poll option (message, option index). Without it polls are read-only.
    ///   - onTaskToggle: A tapped task checkbox (message, the done state asked for). Without it tasks
    ///     are read-only.
    ///   - onCardOpen: A tapped contact card (message, the user id it shares), for the host to open the profile;
    ///     before `onMediaAction`.
    ///   - onLocationOpen: A tapped location (message, the location); before `onMediaAction`. Without either the
    ///     card opens Apple Maps at the point.
    ///   - multiSelectMode: Batch-selection mode (same name as Flutter/Compose).
    ///     Rows show a check control, row taps toggle, long-press is suspended.
    ///   - selectedIds: The host-owned selection; rows whose id is contained render selected.
    ///   - onToggleSelect: Called with the tapped message id in multi-select mode.
    ///   - onReact: Reaction pill tap (toggle the current user's reaction); without it
    ///     the pills are display-only.
    ///   - onLocateMessage: A reply quote whose message is not in `messages` asks the host
    ///     for it with this id (the host may load older messages). A quoted message the list
    ///     holds is scrolled into view without asking.
    ///   - unreadFromId: Id of the first unread message. The list draws ``UnreadDividerView`` above
    ///     it, below the date separator. Keep this id fixed while the conversation stays open.
    ///   - controller: A handle the host keeps to ask this list to show a message —
    ///     ``FlareMessageListController/scrollToMessage(_:)``, which answers whether the list had it.
    ///     It is the same locate path a quote tap takes, so the host that paged a quoted message in
    ///     can finish the jump instead of asking for a second tap.
    ///   - hasNewer: The window is detached from the latest messages (it was opened around a message): there is newer
    ///     history past its last row. The list draws its newer end below the timeline, asks for newer pages as the
    ///     reader nears the bottom (`onLoadNewer`) and offers the way back to the latest (`onJumpToLatest`). Left at
    ///     the defaults the list draws no newer end, never asks for newer and keeps only the new-messages key.
    ///   - followInitialSync: Open at the latest, including an empty or cached window below a sync gap. The first
    ///     attached page ends this behavior. A reader scroll, manual page, unread marker or locate takes priority.
    ///     Leave this off for history and search windows.
    ///   - loadingNewer: A newer page is being read: the newer end shows a spinner.
    ///   - newerError: The last newer page failed: the newer end shows it with a retry.
    ///   - onLoadNewer: Reads the next newer page.
    ///   - onJumpToLatest: The back-to-latest key of a detached window: the host replaces the window with the latest
    ///     messages.
    ///   - windowId: The host's name for the window it hands the list (the core timeline view's `viewId`). When it
    ///     changes from one name to another the window was replaced as a whole, even where the two share rows. Without
    ///     it a window is replaced when no row is left in common.
    ///   - onAtBottomChange: Whether the reader is at the bottom of the window (`spec/message-list-paging-vectors.json`
    ///     `atBottom`): the end of the timeline at most 80 pt below the viewport. Called when the answer changes and once
    ///     after the first layout of each conversation. A window replaced without the reader asking for it and a locate
    ///     answer false until the reader moves the list, goes to the newest row (the new-messages key, a message of
    ///     their own) or gets the latest window they asked for. It is the bottom of the window shown, attached to the
    ///     latest or not (Vue `atBottomChange`).
    ///   - onVisibleTail: The measured last row at the bottom of the displayed window, by row ID. A host
    ///     can confirm that a positive bottom report still applies after a detached window gains rows.
    ///   - onAvatarTap: The host handles a visible sender avatar outside multi-select mode.
    ///   - onReadReceiptOpen: Open the member list from a valid group read ring.
    ///   - resendDisabledReason: Disables retry and explains why beside the failed message.
    ///   - menu: One snapshot source for the long-press panel and pointer menu. A secondary
    ///     click and the hover toolbar use the same commands as the panel. Presses on a
    ///     touch screen always use the panel, even with a pointer attached.
    ///     Rows coming on screen without a snapshot are prefetched, and so is the
    ///     message of an open pointer menu once the host drops its snapshot. With a `menu`, `onMessageLongPress` is
    ///     not called; without one the long press calls it as before.
    ///
    /// Each row is one VoiceOver element — sender, content summary, time and status — with the actions reply
    /// (`onSwipeReply`), the message menu (`onMessageLongPress`) and, while failed, retry (`onResend`).
    public init(
        messages: [FlareMessageData],
        currentUserId: String,
        conversationKind: FlareConversationKind = .single,
        loading: Bool = false,
        loadingOlder: Bool = false,
        emptyText: String? = nil,
        empty: AnyView? = nil,
        mediaDownloadStates: [String: FlareMediaDownloadState] = [:],
        onMessageLongPress: ((FlareMessageData) -> Void)? = nil,
        onMediaAction: ((FlareMessageData, FlareMessageContent) -> Void)? = nil,
        onMediaDownload: ((FlareMessageData, FlareMessageContent) -> Void)? = nil,
        onMediaReveal: ((FlareMessageData, FlareMessageContent) -> Void)? = nil,
        onOpenFile: ((FlareMessageData, FlareFileContent) -> Void)? = nil,
        onOpenLink: ((FlareMessageData, String) -> Void)? = nil,
        onVote: ((FlareMessageData, Int) -> Void)? = nil,
        onTaskToggle: ((FlareMessageData, Bool) -> Void)? = nil,
        onCardOpen: ((FlareMessageData, String) -> Void)? = nil,
        onLocationOpen: ((FlareMessageData, FlareLocationContent) -> Void)? = nil,
        onResend: ((FlareMessageData) -> Void)? = nil,
        resendDisabledReason: String? = nil,
        hasOlder: Bool = false, olderError: String? = nil, loadOlderText: String? = nil,
        onLoadOlder: (() -> Void)? = nil,
        hasNewer: Bool = false, loadingNewer: Bool = false, newerError: String? = nil,
        followInitialSync: Bool = false,
        onLoadNewer: (() -> Void)? = nil, onJumpToLatest: (() -> Void)? = nil,
        windowId: String? = nil,
        onAtBottomChange: ((Bool) -> Void)? = nil,
        onVisibleTail: ((String) -> Void)? = nil,
        conversationId: String? = nil,
        multiSelectMode: Bool = false,
        selectedIds: Set<String> = [],
        onToggleSelect: ((String) -> Void)? = nil,
        onSwipeReply: ((FlareMessageData) -> Void)? = nil,
        showIncomingAvatar: Bool = true,
        showSelfAvatar: Bool = true,
        showGroupSenderName: Bool = true,
        onReact: ((FlareMessageData, String) -> Void)? = nil,
        onLocateMessage: ((String) -> Void)? = nil,
        unreadFromId: String? = nil,
        controller: FlareMessageListController? = nil,
        /// Host content under the newest message, scrolling with the timeline — the contract's `footer`
        /// slot, as on Vue (`AnyView`, as the kit's other slots take: `ContactItemView.trailing`). The
        /// typing indicator lives here: it belongs to the conversation, not to the composer, and a reader
        /// scrolled up must not be told someone is typing at a row they are not looking at.
        footer: AnyView? = nil,
        onAvatarTap: ((FlareMessageData) -> Void)? = nil,
        onReadReceiptOpen: ((FlareMessageData) -> Void)? = nil,
        menu: FlareMessageMenuSource? = nil
    ) {
        self.hasOlder = hasOlder; self.olderError = olderError; self.loadOlderText = loadOlderText
        self.onLoadOlder = onLoadOlder; self.conversationId = conversationId
        self.hasNewer = hasNewer; self.loadingNewer = loadingNewer; self.newerError = newerError
        self.onLoadNewer = onLoadNewer; self.onJumpToLatest = onJumpToLatest
        self.windowId = windowId
        self.onAtBottomChange = onAtBottomChange
        self.onVisibleTail = onVisibleTail
        let opening = followInitialSync && unreadFromId == nil
        self.followInitialSync = opening
        self._paging = State(initialValue: TimelinePaging(detachedSinceRows: hasNewer, windowId: windowId,
                                                         awaitingInitialLatest: opening && (hasNewer || messages.isEmpty)))
        self._bottomConversationId = State(initialValue: conversationId)
        self.messages = messages
        self.currentUserId = currentUserId
        self.conversationKind = conversationKind
        self.loading = loading
        self.loadingOlder = loadingOlder
        self.emptyText = emptyText
        self.empty = empty
        self.mediaDownloadStates = mediaDownloadStates
        self.onMessageLongPress = onMessageLongPress
        self.onMediaAction = onMediaAction
        self.onMediaDownload = onMediaDownload
        self.onMediaReveal = onMediaReveal
        self.onOpenFile = onOpenFile
        self.onOpenLink = onOpenLink
        self.onVote = onVote
        self.onTaskToggle = onTaskToggle
        self.onCardOpen = onCardOpen
        self.onLocationOpen = onLocationOpen
        self.onResend = onResend
        self.resendDisabledReason = resendDisabledReason
        self.multiSelectMode = multiSelectMode
        self.selectedIds = selectedIds
        self.onToggleSelect = onToggleSelect
        self.onSwipeReply = onSwipeReply
        self.showIncomingAvatar = showIncomingAvatar
        self.showSelfAvatar = showSelfAvatar
        self.showGroupSenderName = showGroupSenderName
        self.onReact = onReact
        self.onLocateMessage = onLocateMessage
        self.unreadFromId = unreadFromId
        self.controller = controller
        self.footer = footer
        self.onReadReceiptOpen = onReadReceiptOpen
        self.onAvatarTap = onAvatarTap
        self.menu = menu
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        // The host's handle learns the rows this pass draws before the pass draws them, so
        // `scrollToMessage` never answers from the previous set of messages.
        let _ = attachController()
        // The rows asked for whose snapshot has arrived are settled, so a snapshot that lapses later is asked for
        // again rather than swallowed as a repeat of the request it answered.
        let _ = settleArrivedMenuSnapshots()
        // 量一次窗格宽,经环境值下发给每一行 —— 气泡最大宽 = 可用宽 × 比例,再被
        // layout.bubbleMaxWidth 封顶,与另外三端同一条规则。
        GeometryReader { proxy in
            timelineBody(colors)
                .environment(\.flareBubbleMaxWidth, flareBubbleMaxWidth(paneWidth: proxy.size.width))
                .environment(\.flareTimelineWidth, proxy.size.width)
        }
        #if os(iOS)
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { FlareLayerPlatform.endEditing() })
        #endif
        .preference(
            key: VoiceConnection.self,
            value: VoiceConnection(
                scope: conversationId.map {
                    VoiceScope(account: currentUserId, conversation: $0)
                })
        )
        .flareMessageReceiptTips()
        .modifier(MessageMenuHost())
        // A framed editor can lose its layout priority. Yield the phone timeline first.
        .layoutPriority(compactTimeline ? -1 : 0)
        .onChange(of: pendingMenuReady) { id in
            guard let id else { return }
            pendingMenuId = nil
            menuTarget = MessageMenuTarget(id: id)
        }
        .onChange(of: conversationId) { _ in pendingMenuId = nil; menuTarget = nil }
        .onChange(of: multiSelectMode) { _ in pendingMenuId = nil; menuTarget = nil }
    }

    /// The two ends of the window (`spec/message-list-paging-vectors.json`): one rule above and below the timeline.
    private var olderEnd: FlareMessageListPaging.End {
        .init(has: hasOlder, loading: loadingOlder, error: olderError, handled: onLoadOlder != nil)
    }
    private var newerEnd: FlareMessageListPaging.End {
        .init(has: hasNewer, loading: loadingNewer, error: newerError, handled: onLoadNewer != nil)
    }

    /// An empty window with unread history is incomplete, not an empty conversation. Keep its page progress or
    /// recovery in one place; a host-provided empty slot still owns an idle placeholder.
    private var emptyNeedsRecovery: Bool {
        messages.isEmpty && (loadingOlder || loadingNewer
            || (empty == nil && (hasOlder || hasNewer || olderEnd.failed || newerEnd.failed)))
    }

    @ViewBuilder private var emptyRecovery: some View {
        let error = olderEnd.failed ? olderError : (newerEnd.failed ? newerError : nil)
        let retry: (() -> Void)? = hasOlder && onLoadOlder != nil ? { askOlder(retry: true) }
            : (hasNewer && onLoadNewer != nil ? { askNewer(retry: true) } : nil)
        EmptyStateView(title: error ?? strings.conversationWorkspaceChatFailure, icon: "chats", tone: .error,
            actions: retry.map { action in
                AnyView(ButtonView(label: strings.retry, variant: .secondary, size: .lg,
                                   disabled: requested || requestedNewer, action: action))
            })
    }

    /// Whether it asked: an end that already asked and has not settled asks nothing.
    @discardableResult private func askOlder(retry: Bool) -> Bool {
        guard !requested, !loadingOlder, hasOlder, let onLoadOlder, retry || !olderEnd.failed else { return false }
        if retry { paging.awaitingInitialLatest = false }
        requested = true
        onLoadOlder()
        return true
    }

    @discardableResult private func askNewer(retry: Bool) -> Bool {
        guard !requestedNewer, !loadingNewer, hasNewer, let onLoadNewer, retry || !newerEnd.failed else { return false }
        // A layout callback for the cache can still be in flight after its repair has arrived.
        guard retry || !followInitialSync || (paging.detachedSinceRows && messages.last?.id == timelineIds.last) else {
            return false
        }
        if retry { paging.awaitingInitialLatest = false }
        requestedNewer = true
        // The row at the bottom holds the reading position while the page grows under it, rather than the end
        // of the timeline, which would carry the reader down with the new rows.
        if !paging.awaitingInitialLatest, visibleId == Self.timelineEndId { visibleId = messages.last?.id }
        onLoadNewer()
        return true
    }

    /// One end of the window: the spinner while a page loads, else the error and the load or retry button.
    @ViewBuilder
    private func endBand(_ edge: FlareMessageListPaging.Edge, error: String?, label: String, disabled: Bool,
                         colors: FlareColors, load: @escaping () -> Void) -> some View {
        if edge.error || edge.spinner || edge.button {
            let band = VStack(spacing: 0) {
                if edge.error, let error { Text(error).foregroundColor(colors.textPrimary).padding(.horizontal, 12) }
                if edge.spinner { ProgressView().frame(minHeight: 48) }
                else if edge.button {
                    Button(action: load) { Text(label).frame(minWidth: 48, minHeight: 48) }.disabled(disabled)
                }
            }
            ViewThatFits(in: .vertical) {
                band
                ScrollView { band }
            }
        }
    }

    /// The reader moved: an edge row reported a new position. Pages are asked for within the shared distance of
    /// either edge; the first report of a window only records where it is, and so does every report of a replaced
    /// window until the reader moves it. Any report may also fill the viewport (``pagingFill()``).
    func pagingMoved(fromTop: CGFloat?? = .none, fromBottom: CGFloat?? = .none) {
        // During initial placement the proxy can report the old top and the new bottom separately.
        // Where scroll geometry is available, only the pair from the same layout can ask for a fill.
        if #available(iOS 18.0, macOS 15.0, *), paging.awaitingInitialLatest,
           fromTop == nil || fromBottom == nil { return }
        var moved = false
        if case .some(let top) = fromTop, top != pagingFromTop { moved = pagingFromTop != nil; pagingFromTop = top }
        if case .some(let bottom) = fromBottom, bottom != pagingFromBottom { moved = moved || pagingFromBottom != nil; pagingFromBottom = bottom }
        // In a replaced window the reader's first move lets the list ask again; its own moves never do.
        guard paging.mayAsk else { return }
        // Moving the tail to a repaired local page is a layout change, not a reader paging gesture.
        guard moved, !paging.awaitingInitialLatest else { return pagingFill() }
        let wanted = FlareMessageListPaging.requests(fromTop: pagingFromTop ?? .infinity, fromBottom: pagingFromBottom ?? .infinity,
                                                     older: olderEnd, newer: newerEnd)
        if wanted.older { askOlder(retry: false) }
        if wanted.newer { askNewer(retry: false) }
    }

    /// A window that fits the viewport or barely overflows it cannot be moved far enough to report anything new, so it
    /// asks by itself until it overflows (`fill`): without that, a first window of about one screen neither scrolled
    /// nor grew. Once per window, and only when a page was really asked for: an end still waiting for its last page
    /// asks again from the layout after that page settles.
    private func pagingFill() {
        guard paging.mayAsk, let first = messages.first?.id, let last = messages.last?.id,
              FlareMessageListPaging.fillsViewport(fromTop: pagingFromTop, fromBottom: pagingFromBottom),
              let top = pagingFromTop, let bottom = pagingFromBottom else { return }
        let shown = "\(first)|\(last)|\(Int((top + bottom).rounded()))"
        guard shown != fillAskedFor else { return }
        let wanted = FlareMessageListPaging.requests(fromTop: top, fromBottom: bottom, older: olderEnd, newer: newerEnd)
        let askedOlder = wanted.older && askOlder(retry: false)
        let askedNewer = wanted.newer && askNewer(retry: false)
        if askedOlder || askedNewer { fillAskedFor = shown }
    }

    /// An end may ask again (its page settled, its edge row or its error changed): the layout that follows may still
    /// fill the viewport, and no edge row reports anything new when the window still fits.
    private func pagingSettled() {
        DispatchQueue.main.async { pagingFill() }
    }

    @ViewBuilder
    private func timelineBody(_ colors: FlareColors) -> some View {
        VStack(spacing: 0) {
            if !emptyNeedsRecovery {
                endBand(FlareMessageListPaging.edge(olderEnd), error: olderError, label: loadOlderText ?? strings.messageListLoadOlder,
                        disabled: requested, colors: colors) { askOlder(retry: true) }
            }
            if messages.isEmpty {
                Group {
                    if loading || loadingOlder || loadingNewer { ProgressView() }
                    else if let empty { empty }
                    else if emptyNeedsRecovery { emptyRecovery }
                    else { Text(emptyText ?? strings.messageListEmpty).font(.body).foregroundColor(colors.textTertiary) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                timeline.id(conversationId)
            }
            if !emptyNeedsRecovery {
                endBand(FlareMessageListPaging.edge(newerEnd), error: newerError, label: strings.messageListLoadNewer,
                        disabled: requestedNewer, colors: colors) { askNewer(retry: true) }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
            // The chat canvas the four kits share (Vue `--flare-component-chat-window-bg`): the incoming bubble is drawn
            // by its fill against this surface, so it has to be the one the bubble's colour was chosen for.
            .background(colors.messageCanvas)
            .onChange(of: loadingOlder) { if !$0 { requested = false; pagingSettled() } }
            .onChange(of: messages.first?.id) { _ in requested = false; pagingSettled() }
            .onChange(of: olderError) { _ in requested = false }
            .onChange(of: loadingNewer) { if !$0 { requestedNewer = false; pagingSettled() } }
            .onChange(of: messages.last?.id) { _ in requestedNewer = false; pagingSettled() }
            .onChange(of: newerError) { _ in requestedNewer = false }
            .onChange(of: conversationId) { _ in
                requested = false; visibleId = nil; readingPosition.reset(); locatedId = nil
                requestedNewer = false
                paging = TimelinePaging(detachedSinceRows: hasNewer, windowId: windowId,
                                        awaitingInitialLatest: followInitialSync && (hasNewer || messages.isEmpty))
                pagingFromTop = nil; pagingFromBottom = nil; fillAskedFor = nil
                follow = TimelineFollow()
                bottomForConversation()
                mediaSession.voice.stop()
                mediaSession.dismiss()
            }
            // An empty list is at its bottom (`atBottom`): the first layout of one answers that, and so does a window
            // that loses all its rows.
            .onAppear { if messages.isEmpty { tellBottom { $0.emptied() } } }
            .onChange(of: messages.isEmpty) { empty in if empty { tellBottom { $0.emptied() } } }
            // A list that comes back without its body being evaluated again takes the handle back;
            // a list that goes away lets go of it, so the handle answers false instead of writing to
            // a view that is no longer there.
            .onAppear { attachController() }
            .onDisappear {
                readingPosition.reset()
                controller?.detach(controllerToken)
            }
            // The viewer is presented over the list and follows the host's states from here.
            .onAppear { mediaSession.downloads.update(mediaDownloadStates) }
            .onChange(of: mediaDownloadStates) { mediaSession.downloads.update($0) }
            // The mark the located row wears (`spec/locate-highlight-vectors.json`). Keyed on the locate
            // generation, so a second jump inside the window cancels the first window instead of adding a
            // second marked row — and the row that was marked stops being marked the moment the new one is.
            .task(id: locateGeneration) {
                guard locateGeneration > 0, let id = locatedId else { return }
                announceLocated(id)
                // And take the reader there: the ring is for the people who can see it, this is the same
                // fact for the people who cannot. A row the list is not drawing takes no cursor, and the
                // announcement is then the whole answer.
                readingCursor = messages.first(where: { $0.id == id || $0.serverId == id })?.id
                locateMark = FlareLocateMark(messageId: id, startedAt: Date())
                try? await Task.sleep(nanoseconds: UInt64(FlareLocateHighlight.durationMs) * 1_000_000)
                guard !Task.isCancelled else { return }
                locateMark = .none
            }
            .environment(\.flareLocateMark, locateMark)
            .flareMediaDefaults(mediaSession)
    }

    /// Hands the host's handle the rows this list is drawing and its way into the locate path — the
    /// one a tap on a loaded quote takes. The two state wrappers are captured rather than the view,
    /// so a handle the host holds does not hold the host back.
    private func attachController() {
        guard let controller else { return }
        let located = _locatedId
        let generation = _locateGeneration
        controller.attach(controllerToken, rows: MessageRowIndex(messages), position: readingPosition) { id in
            located.wrappedValue = id
            generation.wrappedValue += 1
        }
    }
}
