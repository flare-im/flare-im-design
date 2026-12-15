#if canImport(UIKit)
import UIKit
#endif
import SwiftUI

extension MessageListView {
    /// The id of the empty row after the newest message: the end of the timeline.
    static let timelineEndId = "flare-timeline-end"

    @ViewBuilder var timeline: some View {
        // What the follow rules read from the messages; the change handlers get it as their new value, because
        // their closures still see the previous messages.
        let followRows = messages.map { TimelineFollow.Row(id: $0.id, own: $0.senderId == currentUserId) }
        let pagingRows = TimelinePagingRows(rows: followRows, detached: hasNewer, windowId: windowId,
                                           followInitialSync: followInitialSync)
        GeometryReader { viewport in
            if #available(iOS 17.0, macOS 14.0, *), !legacyTimelineScrolling {
                boundTimeline(pagingRows, height: viewport.size.height)
            } else {
                proxyTimeline(pagingRows, height: viewport.size.height)
            }
        }
        .overlay(alignment: .bottomTrailing) { scrollToLatestKey }
        .onChange(of: follow.pendingBelowCount(messages)) { count in timelineBelowCountObserver?(count) }
    }

    private func showFirstRows(_ value: TimelinePagingRows) {
        timelineIds = value.rows.map(\.id)
        paging.appeared(value)
    }

    @available(iOS 17.0, macOS 14.0, *)
    private func boundTimeline(_ pagingRows: TimelinePagingRows, height: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView { rows(viewportHeight: height) }
                // The bottom-most visible row is the reading position: rows added above keep it in place.
                .scrollPosition(id: $visibleId, anchor: .bottom)
                // Opens at the newest message, and keeps a reader at the bottom there while the content or
                // the viewport grows.
                .defaultScrollAnchor(.bottom)
                .coordinateSpace(name: coordinateSpace)
                .onAppear { showFirstRows(pagingRows) }
                // Where the reader is, from the scroll view's own position: the bottom-most
                // visible row. A geometry preference inside the content only tells the list
                // where the end was when the content was last laid out, which is not where the
                // reader went (a macOS scroll never lays the content out again).
                .onChange(of: visibleId) { id in syncAnchor(id) }
                .onChange(of: pagingRows) { value in
                    let previousFirst = timelineIds.first
                    let previousLast = timelineIds.last
                    let opening = paging.awaitingInitialLatest
                    switch rowsChanged(value) {
                    case .latest:
                        if opening {
                            // The bound id can already name the end of the cache. Move to the
                            // measured end again as the repaired rows and paging band are laid out.
                            scrollToEnd(proxy, tailId: value.rows.last?.id, bound: true)
                        } else {
                            goToLatest(tailId: value.rows.last?.id)
                        }
                    case .newerPage:
                        // The row at the bottom holds the place rather than the end, which the new rows moved.
                        if visibleId == nil || visibleId == Self.timelineEndId { visibleId = previousLast }
                        if !keepLocatedRow(proxy, in: value) {
                            readingPosition.restore(proxy, rows: value.rows, viewportHeight: height, prepend: false)
                        }
                    case .keep:
                        if !keepLocatedRow(proxy, in: value), previousFirst != value.rows.first?.id {
                            readingPosition.restore(proxy, rows: value.rows, viewportHeight: height,
                                                    prepend: previousLast == value.rows.last?.id)
                        }
                    }
                }
                .onPreferenceChange(TimelineStart.self) { pagingMoved(fromTop: .some($0.map { max(0, -$0) })) }
                .onPreferenceChange(TimelineEnd.self) {
                    pagingMoved(fromBottom: .some($0.map { max(0, $0.distanceToBottom) }))
                    measureBottomFromEndRow($0)
                    if #unavailable(iOS 18.0, macOS 15.0), let end = $0 {
                        finishJump(proxy, distance: end.distanceToBottom, viewport: height)
                    }
                }
                .modifier(ScrollBottomDistance(tailId: pagingRows.rows.last?.id) { position in
                    measureBottom(position)
                    finishJump(proxy, distance: position.distanceToBottom, viewport: height)
                })
                .onChange(of: jumpGeneration) { _ in
                    readingPosition.jumpTail = timelineIds.last
                    goToLatest(tailId: timelineIds.last)
                }
                .onChange(of: height) { _ in
                    // A located row stays where the locate put it: a band that changes the height is not the
                    // reader asking for the bottom.
                    if paging.locatedId == nil, follow.followTail || follow.atBottom {
                        goToLatest(tailId: timelineIds.last)
                    }
                }
                .onChange(of: locateGeneration) { _ in
                    // A row scrolled to by the proxy is not the bound position; a stale one would pull the
                    // list back to it when the content next changes.
                    readingPosition.jumpTail = nil
                    visibleId = nil
                    if let locatedId { paging.located(locatedId); tellBottom { $0.located() } }
                    DispatchQueue.main.async { scrollToLocated(proxy) }
                }
                .modifier(ReaderScrollWatch { readerMoved() })
                .onPreferenceChange(TimelineRowFrames.self) { measureRows($0, height: height, proxy: proxy) }
        }
    }

    private func proxyTimeline(_ pagingRows: TimelinePagingRows, height: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView { rows(viewportHeight: height) }
                .coordinateSpace(name: coordinateSpace)
                // The position this path scrolls with is the proxy (iOS 16 has no bound
                // position), but where the reader *is* comes from the scroll view itself
                // wherever the system reports it — the row frames below are recomputed only
                // when the content is laid out again, which scrolling does not do.
                .modifier(BottomVisibleRow(id: $legacyVisibleId) { ids in
                    // A proxy move can land after the last size change. Both targets must be in the
                    // viewport, since the end marker keeps its id when the page changes.
                    guard placingInitialRows, let tail = timelineIds.last,
                          ids.contains(tail), ids.contains(Self.timelineEndId) else { return }
                    measureBottom(TimelineEnd.Position(distanceToBottom: 0, tailId: tail))
                })
                .onChange(of: legacyVisibleId) { id in syncAnchor(id) }
                .onAppear {
                    showFirstRows(pagingRows)
                    scrollToEnd(proxy, tailId: pagingRows.rows.last?.id)
                }
                .onChange(of: locateGeneration) { _ in
                    // Match the modern path: a row scrolled to by the proxy is not the bound
                    // position. Where the system keeps one (BottomVisibleRow), it still names
                    // the end this list was sent to, and the located row's mark changing the
                    // content would pull the reader back there.
                    legacyVisibleId = nil
                    if let locatedId { paging.located(locatedId); tellBottom { $0.located() } }
                    // Let this update finish before asking the proxy to move. In the legacy
                    // path an onAppear/end-restoration scroll can otherwise run later in the
                    // same pass and pull the reader back.
                    DispatchQueue.main.async { scrollToLocated(proxy) }
                }
                .modifier(ReaderScrollWatch { readerMoved() })
                .onPreferenceChange(TimelineRowFrames.self) { measureRows($0, height: height, proxy: proxy) }
                .onPreferenceChange(TimelineEnd.self) {
                    syncPosition($0)
                    pagingMoved(fromBottom: .some($0.map { max(0, $0.distanceToBottom) }))
                    measureBottomFromEndRow($0)
                }
                .modifier(ScrollBottomDistance(tailId: pagingRows.rows.last?.id) { measureBottom($0) })
                .onPreferenceChange(TimelineStart.self) { pagingMoved(fromTop: .some($0.map { max(0, -$0) })) }
                .onChange(of: jumpGeneration) { _ in scrollToEnd(proxy, tailId: timelineIds.last) }
                .onChange(of: height) { _ in
                    if paging.locatedId == nil, follow.followTail || follow.atBottom {
                        scrollToEnd(proxy, tailId: timelineIds.last)
                    }
                }
                .onChange(of: pagingRows) { value in
                    let rows = value.rows
                    let prepend = timelineIds.first != rows.first?.id && timelineIds.last == rows.last?.id
                    if rowsChanged(value) == .latest {
                        scrollToEnd(proxy, tailId: rows.last?.id)
                        return
                    }
                    if keepLocatedRow(proxy, in: value) { return }
                    readingPosition.restore(proxy, rows: rows, viewportHeight: height, prepend: prepend)
                }
        }
    }

    /// The floating key (``FlareMessageListPaging/latestEntry(hasNewer:handled:belowCount:)``): back to the latest
    /// messages for a detached window, else the count of the messages that arrived below a reader who scrolled up.
    @ViewBuilder private var scrollToLatestKey: some View {
        let entry = FlareMessageListPaging.latestEntry(hasNewer: hasNewer, handled: onJumpToLatest != nil,
                                                       belowCount: follow.pendingBelowCount(messages))
        if entry.shown {
            ScrollToLatestView(count: entry.count) {
                if entry.action == .jumpToLatest {
                    paging.awaitingInitialLatest = false
                    paging.jumpRequested = true
                    onJumpToLatest?()
                } else {
                    tellBottom { $0.wentToLatest() }
                    jumpGeneration += 1
                }
            }
            .padding(FlareSizes.spacingLg)
        }
    }

    /// The rows or the detached state changed: records the ids and says what the reading position does
    /// (``TimelinePaging/rowsChanged(from:to:follow:)``).
    private func rowsChanged(_ value: TimelinePagingRows) -> TimelinePaging.RowsChange {
        let previous = timelineIds
        timelineIds = value.rows.map(\.id)
        let change = paging.rowsChanged(from: previous, to: value, follow: &follow)
        switch paging.bottomStep {
        case .replaced: tellBottom { $0.replaced() }
        case .jumpedToLatest: tellBottom { $0.jumpedToLatest() }
        case .ownArrived: tellBottom { $0.wentToLatest() }
        case .none: break
        }
        return change
    }

    /// Another conversation starts the bottom report over: it answers once more after the first layout.
    func bottomForConversation() {
        guard bottomConversationId != conversationId else { return }
        bottomConversationId = conversationId
        bottom.anotherConversation()
    }

    /// Takes one step of the bottom report (``FlareMessageListPaging/BottomReport``) and tells the host what it
    /// changed about the reader being at the bottom, if anything.
    func tellBottom(_ step: (inout FlareMessageListPaging.BottomReport) -> Bool?) {
        bottomForConversation()
        var report = bottom
        let answer = step(&report)
        if report != bottom { bottom = report }
        if let answer { onAtBottomChange?(answer) }
    }

    /// One layout or scroll, as the bottom report reads it: how far the end of the timeline is below the viewport.
    private func measureBottom(_ position: TimelineEnd.Position) {
        let fromBottom = position.distanceToBottom
        readingPosition.measured(fromBottom) {
            guard let id = position.tailId, timelineIds.last == id else { return }
            if paging.awaitingInitialLatest, let top = position.distanceFromTop {
                pagingMoved(fromTop: .some(top), fromBottom: .some(max(0, fromBottom)))
            }
            guard bottom.reported == true, FlareMessageListPaging.atBottom(fromBottom: fromBottom) else { return }
            onVisibleTail?(id)
        }
        if readingPosition.readerMoved {
            follow.sync(distanceToBottom: fromBottom, tailId: position.tailId)
            if hasNewer { follow.detach() }
        }
        // An append can report its taller content before SwiftUI moves the bottom anchor.
        // Report a departure only if it survives that layout pass.
        if bottom.reported == true && fromBottom > FlareMessageListPaging.bottomWithin {
            readingPosition.confirmDeparture { settled in
                tellBottom { $0.layout(fromBottom: settled) }
            }
        } else {
            tellBottom { $0.layout(fromBottom: max(0, fromBottom)) }
        }
    }

    /// Where the scroll view does not report its geometry (before iOS 18 and macOS 15), the end row's position is the
    /// layout the bottom report reads.
    private func measureBottomFromEndRow(_ end: TimelineEnd.Position?) {
        guard let end else { return }
        if #unavailable(iOS 18.0, macOS 15.0) { measureBottom(end) }
    }

    private func measureRows(_ frames: [String: CGRect], height: CGFloat, proxy: ScrollViewProxy) {
        // A prepend can briefly put all rows outside the viewport. Keep the last visible geometry.
        guard !frames.isEmpty else { return }
        // The proxy can finish while the lazy stack still estimates the target's position.
        // Centre it once when it first has a measured frame.
        keepLocatedRow(proxy) { readingPosition.frames[$0] == nil && frames[$0] != nil }
        readingPosition.frames = frames
        readingPosition.viewportHeight = height
    }

    /// Under a locate the located row is what stays (`locateAfterReplace`): once this update is laid out it is put back
    /// in the middle, where the locate puts it, whatever rows landed around it — the scroll that was taking the reader
    /// there aimed at an offset measured before. False when there is no located row, or it is gone.
    @discardableResult
    private func keepLocatedRow(_ proxy: ScrollViewProxy, in value: TimelinePagingRows) -> Bool {
        keepLocatedRow(proxy) { id in value.rows.contains { $0.id == id } }
    }

    @discardableResult
    private func keepLocatedRow(_ proxy: ScrollViewProxy, loaded: (String) -> Bool) -> Bool {
        guard let id = paging.prependAnchor(readerRow: nil, loaded: loaded) else { return false }
        DispatchQueue.main.async {
            guard paging.locatedId == id else { return }
            proxy.scrollTo(id, anchor: readingPosition.alignment(for: id))
        }
        return true
    }

    /// The reader moved the list themselves: written only when there is a hold to let go of.
    private func readerMoved() {
        readingPosition.restoring = nil
        readingPosition.readerMoved = true
        readingPosition.jumpTail = nil
        if paging.awaitingInitialLatest || !paging.mayAsk || paging.locatedId != nil { paging.readerMoved() }
        tellBottom { $0.readerMoved() }
    }

    /// The reader's position from the end of the timeline, written only when what it decides changes.
    private func syncPosition(_ end: TimelineEnd.Position?) {
        // A proxy moving to a new tail briefly loses the end marker. It is still following the
        // opening until a reader, locate, or manual history request takes over.
        guard !placingInitialRows else { return }
        var next = follow
        next.sync(distanceToBottom: end?.distanceToBottom ?? .infinity, tailId: end?.tailId)
        if hasNewer { next.detach() }
        if next != follow { follow = next }
    }

    /// The reader's position from the bottom-most visible row. Nil is the position the list was put in
    /// and nobody has scrolled away from — it opens at the newest message — so nil decides nothing.
    private func syncAnchor(_ id: String?) {
        guard !placingInitialRows, let id else { return }
        var next = follow
        next.sync(atEnd: id == Self.timelineEndId || id == messages.last?.id, tailId: messages.last?.id)
        if hasNewer { next.detach() }
        if next != follow { follow = next }
    }

    private var placingInitialRows: Bool {
        followInitialSync && !readingPosition.readerMoved && paging.locatedId == nil
            && (paging.awaitingInitialLatest || (!paging.detachedSinceRows && follow.followTail))
    }

    /// A long jump can stop a row short when the lazy stack replaces estimated
    /// heights. Once the end is within a viewport, finish against the measured marker.
    private func finishJump(_ proxy: ScrollViewProxy, distance: CGFloat, viewport: CGFloat) {
        guard let tail = readingPosition.jumpTail, distance < viewport else { return }
        if distance <= 0 {
            readingPosition.jumpTail = nil
            return
        }
        DispatchQueue.main.async {
            guard readingPosition.jumpTail == tail else { return }
            readingPosition.jumpTail = nil
            guard timelineIds.last == tail, paging.locatedId == nil, !hasNewer else { return }
            // Bring the one-point marker as high as the scroll bounds allow.
            // This clamps to the actual end even when row heights are estimates.
            proxy.scrollTo(Self.timelineEndId, anchor: .top)
        }
    }

    /// Goes to the newest message through the bound position (iOS 17 and later).
    private func goToLatest(tailId: String?) {
        readingPosition.readerMoved = false
        if visibleId != Self.timelineEndId { visibleId = Self.timelineEndId }
        follow.reachedBottom(tailId: tailId)
        // Going to the newest message leaves the located row.
        if paging.locatedId != nil { paging.locatedId = nil }
    }

    /// Goes to the newest message through the proxy (iOS 16), again once the rows have been laid out.
    ///
    /// Twice after this update, not once: a row appended in the same update is laid out after the
    /// first scroll, which then lands a row short of the end, and the row the reader is sent to is the
    /// end of the timeline, so it must be measured before the list can reach it.
    private func scrollToEnd(_ proxy: ScrollViewProxy, tailId: String?, bound: Bool = false) {
        // Where the system keeps a bound position, it restores the row that binding names whenever the
        // content changes — the row before the one just added — and would pull the list back off the
        // end it was just sent to. The two say the same thing here.
        readingPosition.readerMoved = false
        if bound { visibleId = Self.timelineEndId } else { legacyVisibleId = Self.timelineEndId }
        proxy.scrollTo(Self.timelineEndId, anchor: .bottom)
        follow.reachedBottom(tailId: tailId)
        // Going to the newest message leaves the located row.
        if paging.locatedId != nil { paging.locatedId = nil }
        let locateAtRequest = locateGeneration
        DispatchQueue.main.async {
            guard locateAtRequest == locateGeneration, !readingPosition.readerMoved, timelineIds.last == tailId else { return }
            proxy.scrollTo(Self.timelineEndId, anchor: .bottom)
            DispatchQueue.main.async {
                guard locateAtRequest == locateGeneration, !readingPosition.readerMoved, timelineIds.last == tailId else { return }
                proxy.scrollTo(Self.timelineEndId, anchor: .bottom)
            }
        }
    }

    /// What a screen reader is told when a jump lands. The ring tells everyone else; a reader who cannot
    /// see it gets the same fact in words — which row, and what it says — from the one summary a reply
    /// strip would show. A Mac posts nothing: this notification is UIKit's.
    @MainActor
    func announceLocated(_ id: String) {
        guard let message = messages.first(where: { $0.id == id || $0.serverId == id }) else { return }
        #if canImport(UIKit)
        UIAccessibility.post(
            notification: .announcement,
            argument: flareLocatedAnnouncement(message, strings: strings))
        #endif
    }

    /// Scrolls the located row into view: animated, or at once under Reduce Motion.
    private func scrollToLocated(_ proxy: ScrollViewProxy) {
        guard let locatedId else { return }
        if readingPosition.restoring?.id == locatedId {
            proxy.scrollTo(locatedId, anchor: readingPosition.alignment(for: locatedId))
            return
        }
        if reduceMotion {
            proxy.scrollTo(locatedId, anchor: .center)
        } else if #available(iOS 17.0, macOS 14.0, *) {
            // Lazy stacks can estimate a newly prepended page a screen away from its actual
            // position. Correct a missed target once, after the animated scroll has settled.
            let request = locateGeneration
            withAnimation(FlareMotion.normalAnimation, completionCriteria: .removed) {
                proxy.scrollTo(locatedId, anchor: .center)
            } completion: {
                guard request == locateGeneration, paging.locatedId == locatedId,
                      readingPosition.frames[locatedId] == nil else { return }
                proxy.scrollTo(locatedId, anchor: .center)
            }
        } else {
            withAnimation(FlareMotion.normalAnimation) { proxy.scrollTo(locatedId, anchor: .center) }
        }
    }

}
