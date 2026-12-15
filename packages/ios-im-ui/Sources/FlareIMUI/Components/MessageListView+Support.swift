import SwiftUI

extension MessageListView {
    /// The long-press sheet of `message`: the menu source's entries (the pointer menu's too), the chosen action to
    /// `perform` and a reaction to `onReact`, each after `done` closes the sheet.
    static func menuSheet(_ message: FlareMessageData, menu: FlareMessageMenuSource,
                          strings: FlareStrings = .init(), onReact: ((FlareMessageData, String) -> Void)?,
                          done: @escaping () -> Void) -> MessageActionSheetView {
        let snapshot = menu.availability(message) ?? .init()
        // Use the same resolved entries as the pointer menu, including this tile's position and locate label.
        let entries = menu.entries(for: message, snapshot: snapshot, strings: strings)
        return MessageActionSheetView(
            availability: .init(canReact: snapshot.canReact), actions: entries,
            selectedReactions: message.selectedReactions,
            onAction: { id in
                guard menu.entries(for: message, strings: strings)?.contains(where: {
                    $0.id == id && $0.enabled
                }) == true else { return }
                done()
                menu.perform(message, id)
            },
            onReact: onReact.map { react in { emoji in done(); react(message, emoji) } })
    }

    /// Notices (system lines, recalled and deleted messages) carry no message actions:
    /// no long-press menu, no swipe-to-reply.
    static func isActionable(_ message: FlareMessageData) -> Bool {
        !message.isSystem && !message.isRecalled && !message.isDeleted && !message.isEphemeral
    }

    /// Per-row selected flag derived from the host's id set.
    static func isSelected(_ id: String, multiSelectMode: Bool, selectedIds: Set<String>) -> Bool {
        multiSelectMode && selectedIds.contains(id)
    }

    /// Where a row's quote tap goes.
    enum QuoteLocateTarget: Equatable {
        /// The quoted message is loaded: scroll its row into view; the host is not asked.
        case row(String)
        /// The quoted message is not loaded: ask the host's `onLocateMessage`.
        case host(String)
    }

    /// The quote tap for `message`: nil — a plain quote — when it quotes no message id, or
    /// when that message is not loaded and the host cannot locate it.
    ///
    /// The quote names its original by the core's id (``FlareReplyTarget/messageId``), which is the
    /// row's own id for most messages and not for one this device sent: ``MessageRowIndex`` answers
    /// for both, and answers with the row id, so `.row` is always a row the list can scroll to and
    /// `.host` is only ever a message the list really does not have.
    static func quoteLocateTarget(_ message: FlareMessageData, rows: MessageRowIndex,
                                  hostLocates: Bool) -> QuoteLocateTarget? {
        guard let id = MessageBubbleView.quote(message)?.messageId,
              !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        if let rowId = rows.rowId(for: id) { return .row(rowId) }
        return hostLocates ? .host(id) : nil
    }

    /// A timeline row, in the order the list draws them (Vue `timelineRows`).
    enum TimelineEntry: Equatable {
        /// A date separator for the day of the message sent at this time.
        case date(sentAtMs: Int64)
        case unread
        case message(id: String)
    }

    /// Every row of the timeline, as the list draws them (``flareTimelineRows(_:currentUserId:conversationKind:unreadFromId:options:nowMs:timeZone:utcOffsetMinutes:)``
    /// over the rows' surfaces): before a message, the date separator when it starts a local day, then the unread
    /// divider when it is the first unread message.
    static func timelineEntries(_ messages: [FlareMessageData], unreadFromId: String?, currentUserId: String,
                                timeZone: TimeZone = .current,
                                surfaces: [String: FlareMessageRegisteredSurface] = [:]) -> [TimelineEntry] {
        let items = messages.map { $0.groupingItem(surface: $0.surface(registry: surfaces)) }
        return flareTimelineRows(items, currentUserId: currentUserId, conversationKind: .single,
                                 unreadFromId: unreadFromId, timeZone: timeZone).map { row in
            switch row {
            case .date(let atMs, _): return .date(sentAtMs: atMs)
            case .unread: return .unread
            case .message(let index, _): return .message(id: messages[index].id)
            }
        }
    }

    /// What a message row draws above and of itself: its date label, the unread divider, its
    /// presentation, and its surface.
    struct RowLayout {
        var date: FlareTimelineDateLabel?
        var unread = false
        var presentation = MessageRowPresentation()
        var surface: FlareMessageSurface = .bubble
    }

    /// The layout of every message row, by index.
    static func rowLayouts(_ messages: [FlareMessageData], currentUserId: String, conversationKind: FlareConversationKind,
                           unreadFromId: String?, options: FlareMessageGroupingOptions,
                           surfaces registry: [String: FlareMessageRegisteredSurface],
                           timeZone: TimeZone = .current) -> [RowLayout] {
        let surfaces = messages.map { $0.surface(registry: registry) }
        let items = zip(messages, surfaces).map { $0.groupingItem(surface: $1) }
        var layouts = surfaces.map { RowLayout(surface: $0) }
        var pendingDate: FlareTimelineDateLabel?
        var pendingUnread = false
        for row in flareTimelineRows(items, currentUserId: currentUserId, conversationKind: conversationKind,
                                     unreadFromId: unreadFromId, options: options, timeZone: timeZone) {
            switch row {
            case .date(_, let label): pendingDate = label
            case .unread: pendingUnread = true
            case .message(let index, let presentation):
                layouts[index].date = pendingDate
                layouts[index].unread = pendingUnread
                layouts[index].presentation = presentation
                pendingDate = nil
                pendingUnread = false
            }
        }
        return layouts
    }

    /// A date label's words: the strings table's today and yesterday, else the locale's month and day (with the year
    /// outside this one).
    static func dateLabel(_ label: FlareTimelineDateLabel, atMs: Int64, strings: FlareStrings, locale: Locale,
                          now: Date) -> String {
        switch label {
        case .today: return strings.today
        case .yesterday: return strings.yesterday
        case .monthDay, .yearMonthDay:
            return FlareTimeFormat.timelineDateLabel(Date(timeIntervalSince1970: TimeInterval(atMs) / 1000),
                                                     today: strings.today, yesterday: strings.yesterday,
                                                     locale: locale, now: now)
        }
    }

    /// One custom accessibility action of a message row.
    struct RowAction: Identifiable {
        enum Kind: String { case reply, menu, retry, readReceipt }
        let kind: Kind
        let name: String
        let perform: () -> Void
        var id: String { kind.rawValue }
    }

    /// The row's custom accessibility actions (`spec/message-receipt-vectors.json` markRules.labels): reply,
    /// open the menu, and retry while the viewer's message has failed — each only when the host handles it.
    static func accessibilityActions(_ message: FlareMessageData, currentUserId: String, strings: FlareStrings,
                                     reply: ((FlareMessageData) -> Void)?, menu: ((FlareMessageData) -> Void)?,
                                     resend: ((FlareMessageData) -> Void)?,
                                     conversationKind: FlareConversationKind = .single,
                                     readReceipt: ((FlareMessageData) -> Void)? = nil) -> [RowAction] {
        guard !message.isEphemeral else { return [] }
        var actions: [RowAction] = []
        if let reply { actions.append(RowAction(kind: .reply, name: strings.messageActionReply) { reply(message) }) }
        if let menu { actions.append(RowAction(kind: .menu, name: strings.more) { menu(message) }) }
        if let resend, message.senderId == currentUserId, message.receiptStatus == .failed {
            actions.append(RowAction(kind: .retry, name: strings.messageSendFailedRetry) { resend(message) })
        }
        if let readReceipt, flareMessageReceiptPresentation(
            conversationKind: conversationKind, isSelf: message.senderId == currentUserId,
            status: message.receiptStatus, readSummary: message.readSummary).ring != nil {
            actions.append(RowAction(kind: .readReceipt, name: strings.messageReadRingOpen) { readReceipt(message) })
        }
        return actions
    }
}

/// `scrollTargetLayout()` where the system has it (iOS 17, macOS 14).
struct ScrollTargets: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content.scrollTargetLayout()
        } else {
            content
        }
    }
}

/// Where the timeline's end row is: how far below the bottom of the viewport, with the newest message it follows;
/// nil while that row is not laid out.
struct TimelineEnd: PreferenceKey {
    struct Position: Equatable {
        let distanceToBottom: CGFloat
        let tailId: String?
        var distanceFromTop: CGFloat?
    }
    static let defaultValue: Position? = nil
    static func reduce(value: inout Position?, nextValue: () -> Position?) { value = nextValue() ?? value }
}

/// Where the first row's top is, relative to the top of the viewport (negative once it scrolled above it); nil while
/// that row is not laid out.
struct TimelineStart: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = nextValue() ?? value }
}

/// The rows the follow rules read, with whether the window is detached from the latest: one change value, so a
/// handler sees both as they are now.
struct TimelinePagingRows: Equatable {
    let rows: [TimelineFollow.Row]
    let detached: Bool
    /// The host's name for the window (`windowId`), nil when it names none.
    var windowId: String? = nil
    var followInitialSync = false
}

/// What a change of the rows does to the reading position of a window that may be detached from the latest.
struct TimelinePaging: Equatable {
    /// The window has been detached since the rows last changed: rows appended now are a newer page. Sticky, so a
    /// host that clears `hasNewer` an update before it hands over the page that attached the window still has that
    /// page kept in place.
    var detachedSinceRows = false
    /// The reader asked for the latest messages: the window the host replaces this one with opens at its newest.
    var jumpRequested = false
    /// The host's name for the window the rows last came with.
    var windowId: String?
    /// A normal open is waiting for its first non-empty, attached page. Browsing or locating cancels it.
    var awaitingInitialLatest = false
    /// The window was replaced and the reader has not moved since: the list asks for no page by itself. Neither the
    /// list placing the new window nor a locate landing near an end is the reader moving (`locateAfterReplace`).
    var requestsHeld = false
    /// The row a locate took the reader to, until the reader moves: a page that lands meanwhile keeps it in the middle,
    /// where the locate put it.
    var locatedId: String?
    /// What the last change of the rows was to the bottom report (``FlareMessageListPaging/BottomReport``).
    private(set) var bottomStep: BottomStep = .none

    /// A change of the rows as the bottom report reads it.
    enum BottomStep: Equatable {
        case none
        /// A window that replaces the one shown, without the reader asking for it.
        case replaced
        /// The latest window the reader asked for.
        case jumpedToLatest
        /// A message of the reader's own, added at the end.
        case ownArrived
    }

    enum RowsChange: Equatable {
        /// Go to the newest message.
        case latest
        /// A newer page grew under a detached window's reader, who stays where they are.
        case newerPage
        /// Keep the reading position.
        case keep
    }

    /// A list that started empty only mounts its scroll view when the first rows arrive.
    mutating func appeared(_ value: TimelinePagingRows) {
        windowId = value.windowId
        if value.detached { detachedSinceRows = true }
        awaitingInitialLatest = awaitingInitialLatest && value.followInitialSync && value.detached
    }

    /// The latest window the reader asked for opens at its newest message; rows appended to a window that was
    /// detached are a newer page; everything else follows ``TimelineFollow/rowsChanged(from:to:)``.
    mutating func rowsChanged(from previous: [String], to value: TimelinePagingRows, follow: inout TimelineFollow) -> RowsChange {
        bottomStep = .none
        if value.detached { detachedSinceRows = true }
        let previousWindowId = windowId
        windowId = value.windowId
        if !value.followInitialSync { awaitingInitialLatest = false }
        if FlareMessageListPaging.windowReplaced(previous: previous, next: value.rows.map(\.id), jumpRequested: jumpRequested,
                                                 hasNewer: value.detached, previousWindowId: previousWindowId,
                                                 windowId: value.windowId) {
            // A new window (`windows`), and the latest one the reader asked for is one: it opens at its newest row,
            // nothing of the reader's place in the old one applies, and the list asks for nothing by itself until the
            // reader moves it. The reader is not at the bottom of a window they did not ask for until they move it.
            bottomStep = jumpRequested && !value.detached ? .jumpedToLatest : .replaced
            awaitingInitialLatest = awaitingInitialLatest && previousWindowId == value.windowId && value.detached
            jumpRequested = false
            detachedSinceRows = value.detached
            requestsHeld = true
            locatedId = nil
            follow.reachedBottom(tailId: value.rows.last?.id)
            // The bottom of a detached window is not the latest message: nothing arrives there to follow.
            if value.detached { follow.detach() }
            return .latest
        }
        if jumpRequested && !value.detached {
            bottomStep = .jumpedToLatest
            awaitingInitialLatest = false
            jumpRequested = false
            detachedSinceRows = false
            follow.reachedBottom(tailId: value.rows.last?.id)
            return .latest
        }
        if awaitingInitialLatest {
            // A cache repair and the first attached page share one opening intent. Do not leave the
            // detached flag sticky if the gap closes one update before the next rows arrive.
            awaitingInitialLatest = value.detached || value.rows.isEmpty
            detachedSinceRows = value.detached
            follow.reachedBottom(tailId: value.rows.last?.id)
            return .latest
        }
        let ids = value.rows.map(\.id)
        guard previous != ids else { return .keep }
        let wasDetached = detachedSinceRows
        detachedSinceRows = value.detached
        if FlareMessageListPaging.isNewerPage(from: previous, to: ids, wasDetached: wasDetached) {
            follow.readNewerPage(tailId: ids.last)
            return .newerPage
        }
        // A message of the reader's own added at the end takes them to the newest row: the reader arriving there.
        if let window = TimelineFollow.window(from: previous, to: ids), window.appended > 0,
           value.rows.suffix(window.appended).contains(where: \.own) {
            bottomStep = .ownArrived
        }
        return follow.rowsChanged(from: previous, to: value.rows) ? .latest : .keep
    }

    /// A move of the list may ask for pages: always, except in a replaced window the reader has not moved yet.
    var mayAsk: Bool { !requestsHeld }

    /// The reader moved the list themselves: their place is theirs again, not the located row's, and so is paging.
    mutating func readerMoved() {
        awaitingInitialLatest = false
        requestsHeld = false
        locatedId = nil
    }

    /// The list scrolled to a located row.
    mutating func located(_ id: String) {
        awaitingInitialLatest = false
        locatedId = id
    }

    /// The row to keep in place while older rows land above: the located row while a locate holds the reader there,
    /// else `readerRow`, the row the reader sees. Nil when neither is still loaded.
    func prependAnchor(readerRow: String?, loaded: (String) -> Bool) -> String? {
        if let locatedId, loaded(locatedId) { return locatedId }
        if let readerRow, loaded(readerRow) { return readerRow }
        return nil
    }
}

/// Tells the list when the reader moves it themselves: the scroll phase where the system reports one (iOS 18,
/// macOS 15), else a drag on the timeline. The list's own scrolls (the proxy, the bound position) are neither.
struct ReaderScrollWatch: ViewModifier {
    let moved: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            content.onScrollPhaseChange { _, phase in
                if phase == .interacting { moved() }
            }
        } else {
            content.simultaneousGesture(DragGesture(minimumDistance: 10).onChanged { _ in moved() })
        }
    }
}

/// How far the end of the content is below the bottom of the scroll view, from the scroll view's own geometry where the
/// system reports it (iOS 18, macOS 15): it follows every scroll, which a geometry preference inside the content does
/// not on a Mac. Older systems read the end row's position instead.
struct ScrollBottomDistance: ViewModifier {
    let tailId: String?
    let measured: (TimelineEnd.Position) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            content.onScrollGeometryChange(for: TimelineEnd.Position.self) { geometry in
                let distance = geometry.contentSize.height + geometry.contentInsets.bottom
                    - geometry.contentOffset.y - geometry.containerSize.height
                let top = geometry.contentOffset.y + geometry.contentInsets.top
                return TimelineEnd.Position(distanceToBottom: distance, tailId: tailId,
                                            distanceFromTop: geometry.contentSize.height > 0 ? max(0, top) : nil)
            } action: { _, position in
                measured(position)
            }
        } else {
            content
        }
    }
}

/// Reads the bottom-most visible row from the scroll view, where the system offers it (iOS 17,
/// macOS 14). Older systems keep the row frames the list collects itself.
struct BottomVisibleRow: ViewModifier {
    @Binding var id: String?
    let visibleTargets: ([String]) -> Void
    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            content.scrollPosition(id: $id, anchor: .bottom)
                .defaultScrollAnchor(.bottom)
                .onScrollTargetVisibilityChange(idType: String.self, visibleTargets)
        } else if #available(iOS 17.0, macOS 14.0, *) {
            content.scrollPosition(id: $id, anchor: .bottom).defaultScrollAnchor(.bottom)
        } else {
            content
        }
    }
}

private struct LegacyTimelineScrollingKey: EnvironmentKey {
    static let defaultValue = false
}

/// The width a bubble may take, measured once on the timeline instead of per row.
private struct FlareBubbleMaxWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = FlareSizes.bubbleMaxWidth
}

private struct TimelineBelowCountObserverKey: EnvironmentKey {
    static let defaultValue: ((Int) -> Void)? = nil
}

private enum FlareTimelineWidthKey: EnvironmentKey {
    static let defaultValue = FlareSizes.messageTimelineContentMaxWidth
}

extension EnvironmentValues {
    var flareTimelineWidth: CGFloat {
        get { self[FlareTimelineWidthKey.self] }
        set { self[FlareTimelineWidthKey.self] = newValue }
    }

    /// Measured once on the timeline and read by every row.
    var flareBubbleMaxWidth: CGFloat {
        get { self[FlareBubbleMaxWidthKey.self] }
        set { self[FlareBubbleMaxWidthKey.self] = newValue }
    }

    /// Draws the timeline with the iOS 16 scrolling on a later system, so tests on a current host cover that path.
    var flareLegacyTimelineScrolling: Bool {
        get { self[LegacyTimelineScrollingKey.self] }
        set { self[LegacyTimelineScrollingKey.self] = newValue }
    }

    /// Told the count on the scroll-to-latest key whenever it changes (zero: no key), for tests on a host whose
    /// accessibility tree is not built.
    var flareTimelineBelowCountObserver: ((Int) -> Void)? {
        get { self[TimelineBelowCountObserverKey.self] }
        set { self[TimelineBelowCountObserverKey.self] = newValue }
    }
}

/// A message row that starts a reply when it is dragged towards the trailing edge and let go. The rule
/// lives in ``FlareSwipeReply`` so this kit, Flutter and Compose all arm at the same distance and give way
/// to a vertical scroll in the same place; this modifier only draws it. The gesture is never the only way
/// to reply — the message menu carries the same intent — so it adds no accessibility element of its own.
struct RowSwipeReply: ViewModifier {
    let enabled: Bool
    let action: () -> Void
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var gesture = FlareSwipeReplyGesture.none
    @State private var seekBounds: CGRect?
    #if os(iOS)
    @Environment(\.flareOverlayHostSize) private var hostSize
    @State private var rowX: ClosedRange<CGFloat> = 0...0
    #endif

    func body(content: Content) -> some View {
        if enabled {
            let colors = FlareColors.of(scheme, brand: flareBrandTheme)
            let row = ZStack(alignment: .leading) {
                Image(systemName: flareIconSymbol("reply"))
                    .font(.system(size: FlareSizes.iconSizeMd))
                    .foregroundColor(colors.textTertiary)
                    // Full strength exactly at the arming distance: the reader sees that one more
                    // millimetre replies before letting go.
                    .opacity(min(1, gesture.travel / FlareSwipeReply.armDistance))
                    .padding(.leading, FlareSizes.spacingMd)
                    .accessibilityHidden(true)
                content
                    .coordinateSpace(name: VoiceSeekBounds.row)
                    .onPreferenceChange(VoiceSeekBounds.self) { seekBounds = $0 }
                    .offset(x: direction == .rightToLeft ? -gesture.travel : gesture.travel)
            }
            #if os(iOS)
            if #available(iOS 18.0, *) {
                // A UIKit pan that only begins on a mostly sideways drag and runs beside the timeline's scroll:
                // since iOS 18 a SwiftUI drag on every row kept the scroll view's pan from starting, and a finger
                // that went down on a row did not scroll the list.
                row.gesture(SwipeReplyPan(seekBounds: seekBounds, changed: changed, ended: ended))
            } else {
                // iOS 16–17 report the local start used by the waveform. Measure only
                // the horizontal extent so vertical scrolling never changes this state.
                row.onGeometryChange(for: ClosedRange<CGFloat>.self) { geometry in
                    let frame = geometry.frame(in: .global)
                    return frame.minX...frame.maxX
                } action: { rowX = $0 }
                .simultaneousGesture(drag)
            }
            #else
            row.simultaneousGesture(drag)
            #endif
        } else { content }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged {
                guard acceptsStart($0.startLocation) else { return }
                changed(dx: $0.translation.width, dy: $0.translation.height)
            }
            .onEnded {
                guard acceptsStart($0.startLocation) else { return }
                ended(dx: $0.translation.width, dy: $0.translation.height)
            }
    }

    private func acceptsStart(_ point: CGPoint) -> Bool {
        guard seekBounds?.contains(point) != true else { return false }
        #if os(iOS)
        return FlareSwipeReply.acceptsStart(x: rowX.lowerBound + point.x, width: max(hostSize?.width ?? 0, rowX.upperBound),
                                            rtl: direction == .rightToLeft)
        #else
        return true
        #endif
    }

    /// Following a finger is direct manipulation, not an animation; only the spring back to rest is animated, and
    /// not under Reduce Motion.
    private func changed(dx: CGFloat, dy: CGFloat) {
        let next = FlareSwipeReply.resolve(dx: dx, dy: dy, rtl: direction == .rightToLeft)
        // Crossing the arming distance changes what letting go means, so it is felt as well as seen.
        if flareHapticCrossed(was: gesture.armed, now: next.armed) { flareHapticTick() }
        gesture = next
    }

    private func ended(dx: CGFloat, dy: CGFloat) {
        let armed = FlareSwipeReply.resolve(dx: dx, dy: dy, rtl: direction == .rightToLeft).armed
        withAnimation(reduceMotion ? nil : FlareMotion.fastAnimation) { gesture = .none }
        if armed { action() }
    }
}

/// The row's custom accessibility actions (reply, the menu, retry).
struct RowAccessibilityActions: ViewModifier {
    let actions: [MessageListView.RowAction]

    func body(content: Content) -> some View {
        if actions.isEmpty {
            content
        } else {
            content.accessibilityActions {
                ForEach(actions) { action in Button(action.name, action: action.perform) }
            }
        }
    }
}

/// Long-press only when the row can act on it; in multi-select mode the tap
/// gesture owns the row and a long-press must not open the action sheet.
struct RowLongPress: ViewModifier {
    let enabled: Bool
    let action: () -> Void
    func body(content: Content) -> some View {
        if enabled { content.onLongPressGesture(perform: action) } else { content }
    }
}

/// The bound scroll position keeps a message id, but can snap a partially visible row to an edge
/// when older rows arrive. Keep the pixel offset as well. Updating the cache never invalidates a row.
final class TimelineReadingPosition {
    var viewportHeight: CGFloat = 0
    var restoring: FlareReadingAnchor?

    var anchor: FlareReadingAnchor? {
        guard viewportHeight > 0 else { return nil }
        return frames.filter { $0.value.maxY > 0 && $0.value.minY < viewportHeight && $0.value.minY.isFinite }
            .min { $0.value.minY < $1.value.minY }
            .map { FlareReadingAnchor(id: $0.key, offset: $0.value.minY) }
    }

    func alignment(for id: String) -> UnitPoint {
        guard let restoring, restoring.id == id else { return .center }
        guard let row = frames[id] else { return .top }
        return restoring.alignment(height: row.height, viewport: viewportHeight)
    }

    var frames: [String: CGRect] = [:]
    var jumpTail: String?
    var readerMoved = false
    private var generation = 0
    private var distance: CGFloat?
    private var settledDistance: CGFloat?

    func measured(_ distance: CGFloat, settled: @escaping () -> Void) {
        self.distance = distance
        DispatchQueue.main.async { [generation] in
            guard generation == self.generation, self.distance == distance else { return }
            self.settledDistance = distance
            settled()
        }
    }

    private var checkingDeparture = false

    func confirmDeparture(_ report: @escaping (CGFloat) -> Void) {
        guard !checkingDeparture else { return }
        checkingDeparture = true
        DispatchQueue.main.async { [generation] in
            self.checkingDeparture = false
            guard self.generation == generation, let distance = self.distance,
                  distance > FlareMessageListPaging.bottomWithin else { return }
            report(distance)
        }
    }

    func reset() {
        distance = nil
        settledDistance = nil
        jumpTail = nil
        readerMoved = false
        frames.removeAll()
        restoring = nil
        viewportHeight = 0
        generation += 1
    }

    func restore(_ proxy: ScrollViewProxy, rows: [TimelineFollow.Row], viewportHeight: CGFloat, prepend: Bool) {
        let surviving = Set(rows.map(\.id))
        // ScrollViewProxy aligns the same unit point in the viewport and target.
        // A clipped leading row asks for a negative anchor and can snap to zero.
        // Prefer the row nearest the middle, keeping the target inside both.
        let middle = viewportHeight / 2
        let anchor = frames.filter { surviving.contains($0.key) && $0.value.maxY > 0 && $0.value.minY < viewportHeight }
            .min { abs($0.value.midY - middle) < abs($1.value.midY - middle) }
        guard let anchor else { return }
        let before = prepend ? settledDistance : nil
        generation += 1
        DispatchQueue.main.async { [generation] in
            guard generation == self.generation else { return }
            let height = self.frames[anchor.key]?.height ?? anchor.value.height
            let travel = viewportHeight - height
            var target = anchor.value.minY
            if let before, let distance = self.distance, let frame = self.frames[anchor.key] {
                target = frame.minY + before - distance
            }
            let fraction = abs(travel) > 1 ? target / travel : 0
            proxy.scrollTo(anchor.key, anchor: UnitPoint(x: 0, y: fraction))
        }
    }
}

struct TimelineRowFrames: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) { value.merge(nextValue(), uniquingKeysWith: { _, new in new }) }
}


/// Compact bubbles use 80% of the thread inside its gutters. Room for the avatar
/// and the remaining margin comes from the other 20%.
public func flareBubbleMaxWidth(paneWidth: CGFloat) -> CGFloat {
    if paneWidth < FlareSizes.navigationRailMinWidth {
        return max(0, paneWidth - 2 * MessageBubbleView.compactGutter) * FlareSizes.componentBubbleMaxWidthRatioCompact
    }
    return min(paneWidth * FlareSizes.componentBubbleMaxWidthRatioRegular, FlareSizes.bubbleMaxWidth)
}
