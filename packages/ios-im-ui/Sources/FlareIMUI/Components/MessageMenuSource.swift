import SwiftUI

/// One source for a timeline's message menu, drawn in two places from the same entries: the long-press sheet
/// (``MessageActionSheetView``) and, on a pointer, the kit's secondary-click menu. Spec: MessageList `menu` (`FlareMessageMenuSource`).
///
/// - `availability` reads the host's snapshot of the core's action availability for a message, synchronously; nil
///   while the host has none yet. The host refreshes its snapshot asynchronously and redraws the list.
/// - `prefetch` is called with the ids of rows coming on screen that have no snapshot, of a menu asked for without
///   one, and of the message an open pointer menu shows once the host drops its snapshot, so the host reads them
///   ahead of the menu. Asking again for the open menu is the list's job; the host drops a snapshot that no longer
///   holds (returns nil) and answers `prefetch`, nothing more.
/// - `hiddenActions` means what it means on ``MessageActionSheetView``; `extraActions` gives the host's own entries for
///   a message (its `actions` there), so an entry can depend on the message — "report" only on someone else's.
/// - `mediaSaved` says whether a message's media is saved on this device (``FlareMessageMediaSaves/isSaved(_:)``):
///   its save entry is then `locate`.
/// - `perform` gets the chosen entry's id from either menu.
///
/// Without a snapshot the pointer menu holds one disabled entry, "正在读取…" (`messageMenuLoading`), and asks for
/// that message each time the entry comes up — when the menu opens, and when the host drops the snapshot while it is
/// open — not again on redraws while it stays; a long press asks for it and opens the sheet once the snapshot is
/// there.
public struct FlareMessageMenuSource {
    public let availability: (FlareMessageData) -> FlareMessageActionAvailability?
    public let prefetch: ([String]) -> Void
    public let hiddenActions: Set<String>
    public let extraActions: (FlareMessageData) -> [FlareMessageMenuEntry]
    public let mediaSaved: (FlareMessageData) -> Bool
    /// A tile or the current gallery picture, using the original zero-based album index.
    public let albumAction: ((FlareMessageData, Int, FlareMediaSaveAction) -> Void)?
    public let perform: (FlareMessageData, String) -> Void

    public init(availability: @escaping (FlareMessageData) -> FlareMessageActionAvailability?,
                prefetch: @escaping ([String]) -> Void = { _ in },
                hiddenActions: Set<String> = [],
                extraActions: @escaping (FlareMessageData) -> [FlareMessageMenuEntry] = { _ in [] },
                mediaSaved: @escaping (FlareMessageData) -> Bool = { _ in false },
                albumAction: ((FlareMessageData, Int, FlareMediaSaveAction) -> Void)? = nil,
                perform: @escaping (FlareMessageData, String) -> Void) {
        self.availability = availability; self.prefetch = prefetch; self.hiddenActions = hiddenActions
        self.albumAction = albumAction
        self.extraActions = extraActions; self.mediaSaved = mediaSaved; self.perform = perform
    }

    /// The menu's entries for `message` (``messageMenuEntries(_:strings:hidden:extra:content:)``), or nil while the
    /// host has no snapshot for it. The sheet and the pointer menu both draw these.
    public func entries(for message: FlareMessageData, strings: FlareStrings) -> [FlareMessageMenuEntry]? {
        guard !message.isEphemeral, let snapshot = availability(message) else { return nil }
        return entries(for: message, snapshot: snapshot, strings: strings)
    }

    func entries(for message: FlareMessageData, snapshot: FlareMessageActionAvailability,
                 strings: FlareStrings) -> [FlareMessageMenuEntry] {
        messageMenuEntries(snapshot, strings: strings, hidden: hiddenActions, extra: extraActions(message),
                           content: message.content, mediaSaved: mediaSaved(message))
    }

    func allowsCodeSelection(_ message: FlareMessageData) -> Bool {
        !hiddenActions.contains("copy") && !message.isRecalled && !message.isDeleted && !message.isEphemeral &&
            message.content is FlareRichTextContent && availability(message)?.canCopy == true &&
            flareCopyableText(message.content) != nil
    }

    /// A pointer-capable idiom still supports the same touch long press as a phone.
    public static var pointerIdiom: Bool { flareDeviceIsPointerFirst() }
}

/// Gathers the rows that came on screen within one turn of the run loop into one `prefetch` call, and asks for a
/// message once while it waits for its snapshot. The list settles a message once its snapshot arrives, so a snapshot
/// that lapses later is asked for again; a menu asked for without a snapshot always asks (``ask(_:_:)``).
final class FlareMessageMenuPrefetcher: ObservableObject {
    private var pending: [String] = []
    private var asked: Set<String> = []
    private var scheduled = false

    /// Asks for `id` on the next turn of the run loop, with every other id asked for in this one.
    func request(_ id: String, _ prefetch: @escaping ([String]) -> Void) {
        guard asked.insert(id).inserted else { return }
        pending.append(id)
        guard !scheduled else { return }
        scheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let ids = self.pending
            self.pending = []
            self.scheduled = false
            if !ids.isEmpty { prefetch(ids) }
        }
    }

    /// A menu was asked for and there is no snapshot: asks for `id` even while an earlier request waits — that one
    /// may have failed, or its snapshot lapsed since. A long press and the pointer menu's loading entry ask this way.
    func ask(_ id: String, _ prefetch: @escaping ([String]) -> Void) {
        settle(id)
        request(id, prefetch)
    }

    /// The snapshot for `id` arrived: a later miss may ask again.
    func settle(_ id: String) { asked.remove(id) }

    /// Settles every message asked for that `settled` answers true for: its snapshot arrived, or it left the list.
    func settleArrived(_ settled: (String) -> Bool) {
        guard !asked.isEmpty else { return }
        asked = asked.filter { !settled($0) }
    }
}
