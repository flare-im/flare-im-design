import SwiftUI

extension MessageListView {
    /// Long-press opens the message action sheet only outside multi-select mode
    /// (Flutter parity: `onLongPress: multiSelectMode ? null : ...`).
    static func longPressEnabled(multiSelectMode: Bool, onMessageLongPress: ((FlareMessageData) -> Void)?,
                                 menu: FlareMessageMenuSource? = nil) -> Bool {
        !multiSelectMode && (onMessageLongPress != nil || menu != nil)
    }

    /// A long press or the menu accessibility action on `message`: with a menu source the kit's sheet (now, or once
    /// the host has read the snapshot), else the host's `onMessageLongPress`.
    private func openMenu(_ message: FlareMessageData) {
        guard let menu else { onMessageLongPress?(message); return }
        if menu.availability(message) != nil {
            pendingMenuId = nil
            menuTarget = MessageMenuTarget(id: message.id)
            return
        }
        pendingMenuId = message.id
        menuPrefetcher.ask(message.id, menu.prefetch)
        // A snapshot that never comes does not open a sheet much later.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            if pendingMenuId == message.id { pendingMenuId = nil }
        }
    }

    /// Settles the rows whose snapshot has arrived since they were asked for (and the ones no longer in the list).
    func settleArrivedMenuSnapshots() {
        guard let menu else { return }
        menuPrefetcher.settleArrived { id in
            guard let message = messages.first(where: { $0.id == id }) else { return true }
            return menu.availability(message) != nil
        }
    }

    /// The long-pressed message waiting for its snapshot, once the snapshot is there.
    var pendingMenuReady: String? {
        guard let id = pendingMenuId, let menu, let message = messages.first(where: { $0.id == id }),
              menu.availability(message) != nil else { return nil }
        return id
    }

    /// The bubble's quote callback for `message`, routed by ``quoteLocateTarget(_:rows:hostLocates:)``.
    private func locateCallback(_ message: FlareMessageData, rows: MessageRowIndex) -> ((String) -> Void)? {
        switch Self.quoteLocateTarget(message, rows: rows, hostLocates: onLocateMessage != nil) {
        case .row(let id)?:
            return { _ in locatedId = id; locateGeneration += 1 }
        case .host(let id)?:
            return { _ in onLocateMessage?(id) }
        case nil:
            return nil
        }
    }

    private func bubble(_ msg: FlareMessageData, layout: RowLayout, rowIndex: MessageRowIndex) -> some View {
        let actionable = Self.isActionable(msg)
        let handlesMenus = actionable && !multiSelectMode
        return MessageBubbleView(message: msg, currentUserId: currentUserId, conversationKind: conversationKind,
            rowPresentation: layout.presentation, surface: layout.surface,
            mediaState: mediaDownloadStates[msg.id],
            onMediaAction: onMediaAction, onMediaDownload: onMediaDownload, onMediaReveal: onMediaReveal,
            onOpenFile: onOpenFile,
            onOpenLink: onOpenLink, onResend: onResend, resendDisabledReason: resendDisabledReason,
            multiSelectMode: multiSelectMode,
            selected: Self.isSelected(msg.id, multiSelectMode: multiSelectMode, selectedIds: selectedIds),
            onToggleSelect: onToggleSelect,
            onReact: onReact,
            onLocateMessage: locateCallback(msg, rows: rowIndex),
            onVote: onVote, onTaskToggle: onTaskToggle,
            onCardOpen: onCardOpen, onLocationOpen: onLocationOpen,
            onAvatarTap: onAvatarTap, onReadReceiptOpen: onReadReceiptOpen)
            .mediaDefaults(mediaSession, gallery: FlareImageGallerySource(messages: messages, download: onMediaDownload,
                                                                          reveal: onMediaReveal,
                                                                          albumAction: menu?.albumAction,
                                                                          states: mediaDownloadStates, row: msg, retry: imageRetry,
                                                                          onShow: onGalleryShow))
            .environment(\.flareCodeSelection, handlesMenus && menu?.allowsCodeSelection(msg) == true)
            .environment(\.flareMessageConversationId, conversationId)
            .accessibilityFocused($readingCursor, equals: msg.id)
            .contentShape(Rectangle())
            .modifier(RowLongPress(enabled: actionable && !(menu != nil && msg.content is FlareImageGroupContent)
                                   && Self.longPressEnabled(multiSelectMode: multiSelectMode,
                                                            onMessageLongPress: onMessageLongPress, menu: menu)) {
                openMenu(msg)
            })
            .modifier(MessageRowMenu(message: msg, outgoing: msg.senderId == currentUserId,
                                     source: handlesMenus ? menu : nil, states: mediaDownloadStates,
                                     prefetcher: menuPrefetcher, onReact: onReact,
                                     target: $menuTarget, pending: $pendingMenuId))
            .onAppear {
                // A row coming on screen without a snapshot is read ahead of its menu.
                guard actionable, let menu else { return }
                if menu.availability(msg) == nil { menuPrefetcher.request(msg.id, menu.prefetch) }
                else { menuPrefetcher.settle(msg.id) }
            }
            .modifier(RowSwipeReply(enabled: handlesMenus && onSwipeReply != nil) {
                onSwipeReply?(msg)
            })
            .modifier(RowAccessibilityActions(
                actions: handlesMenus
                    ? Self.accessibilityActions(msg, currentUserId: currentUserId, strings: strings,
                                                reply: onSwipeReply,
                                                menu: menu != nil || onMessageLongPress != nil ? openMenu : nil,
                                                resend: resendDisabledReason == nil ? onResend : nil,
                                                conversationKind: conversationKind, readReceipt: onReadReceiptOpen)
                    : []))
    }

    func rows(viewportHeight: CGFloat) -> some View {
        let rowIndex = MessageRowIndex(messages)
        // One pass over the timeline: each row's date label, unread divider, presentation and surface.
        let layouts = Self.rowLayouts(
            messages, currentUserId: currentUserId, conversationKind: conversationKind, unreadFromId: unreadFromId,
            options: FlareMessageGroupingOptions(showIncomingAvatar: showIncomingAvatar, showSelfAvatar: showSelfAvatar,
                                                 showGroupSenderName: showGroupSenderName),
            surfaces: contentSurfaces)
        let now = Date()
        // Each message already contributes half the 14-point gap.
        let edge = (compactTimeline ? 11 : FlareSizes.spacingMd) - FlareSizes.spacing2md / 2
        return LazyVStack(spacing: 0) {
            ForEach(Array(messages.enumerated()), id: \.element.id) { index, msg in
                let layout = layouts[index]
                VStack(spacing: 0) {
                    // The day comes first, then where the unread messages start inside it.
                    if let date = layout.date {
                        DatePillView(label: Self.dateLabel(date, atMs: msg.sentAtMs, strings: strings, locale: locale,
                                                           now: now))
                            .padding(.vertical, FlareSizes.spacingSm)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if layout.unread {
                        UnreadDividerView()
                    }
                    bubble(msg, layout: layout, rowIndex: rowIndex)
                }
                .padding(.top, index == 0 ? edge : 0)
                .padding(.bottom, index == messages.count - 1 ? edge : 0)
                .id(msg.id)
                .background {
                    // The first row says how far the top of the timeline is above the viewport, for paging.
                    if index == 0 {
                        GeometryReader { proxy in
                            Color.clear.preference(key: TimelineStart.self, value: proxy.frame(in: .named(coordinateSpace)).minY)
                        }
                    }
                }
                .background {
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .named(coordinateSpace))
                        let visible = frame.maxY > 0 && frame.minY < viewportHeight
                        Color.clear.preference(key: TimelineRowFrames.self, value: visible ? [msg.id: frame] : [:])
                    }
                }
            }
            if let footer { footer }
            // The end of the timeline: how far it is below the viewport says whether the reader is at the newest message.
            Color.clear.frame(height: 1)
                .id(Self.timelineEndId)
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: TimelineEnd.self, value: TimelineEnd.Position(
                        distanceToBottom: proxy.frame(in: .named(coordinateSpace)).minY - viewportHeight,
                        tailId: messages.last?.id))
                })
                .accessibilityHidden(true)
        }
        // Marks the rows as the scroll position's targets, so the scroll view can say which row the
        // reader has at the bottom (``BottomVisibleRow``). Both paths need it: the iOS 16 path scrolls
        // with the proxy but still reads its position from the system where the system has one.
        .modifier(ScrollTargets())
        .frame(maxWidth: FlareSizes.messageTimelineContentMaxWidth)
        .padding(.horizontal, compactTimeline ? 0 : 5)
        .frame(maxWidth: .infinity)
    }
}
