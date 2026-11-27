import SwiftUI

/// What the host does for a message list's pictures, videos and files. The kit never touches the SDK: these are the
/// three calls it needs, each keyed by the save key of the media (``flareMediaSaveKey(_:content:)``, or the host's
/// own `keyOf`).
public struct FlareMessageMediaSaveHost {
    /// Save the content of the message; report how far it is (0–100) through the progress callback when the host
    /// knows. Return false when the platform took the file without a receipt on this device (the share panel): its
    /// key stays a download. Throw on failure.
    public var save: @MainActor (_ message: FlareMessageData, _ content: FlareMessageContent,
                                 _ progress: @escaping @MainActor (Int) -> Void) async throws -> Bool
    /// Whether the key is saved on this device and still there. Asked once per key when its message shows up.
    public var isSaved: @MainActor (_ key: String) async throws -> Bool
    /// Show the saved file of the key where it was saved. False when the file is gone: its key becomes a download
    /// again.
    public var reveal: @MainActor (_ key: String, _ message: FlareMessageData, _ content: FlareMessageContent) async throws -> Bool

    public init(
        save: @escaping @MainActor (FlareMessageData, FlareMessageContent, @escaping @MainActor (Int) -> Void) async throws -> Bool,
        isSaved: @escaping @MainActor (String) async throws -> Bool,
        reveal: @escaping @MainActor (String, FlareMessageData, FlareMessageContent) async throws -> Bool
    ) {
        self.save = save; self.isSaved = isSaved; self.reveal = reveal
    }
}

/// The key a saved picture, video, voice clip or file is recorded under: its address, else its local copy. Nil for
/// anything else, and for a picture of an album — one key cannot stand for its pictures, so an album keeps its own save flow.
public func flareMediaSaveKey(_ message: FlareMessageData, content: FlareMessageContent) -> String? {
    if message.isRecalled || message.content is FlareImageGroupContent { return nil }
    let key: String
    switch content {
    case let image as FlareImageContent: key = image.url.isEmpty ? image.localPath ?? "" : image.url
    case let video as FlareVideoContent: key = video.url.isEmpty ? video.localPath ?? "" : video.url
    case let audio as FlareAudioContent: key = audio.url
    case let file as FlareFileContent: key = file.url
    default: key = ""
    }
    return key.isEmpty ? nil : key
}

/// A message list's save keys, for ``MessageListView``'s `mediaDownloadStates`, `onMediaDownload` and
/// `onMediaReveal`: a download until the file is saved (its progress while the save runs), then its folder; a folder
/// whose file is gone is a download again, and the next save makes it a folder once more. A failed save is `failed`,
/// which the key offers again. Messages that carry the same file share the state.
///
/// The host owns one (`@StateObject private var saves = FlareMessageMediaSaves()`), keeps it on the list's messages
/// with ``SwiftUI/View/flareMessageMediaSaves(_:messages:host:)`` and hands ``states(_:)``, ``download(_:_:)`` and
/// ``reveal(_:_:)`` to the list, and ``isSaved(_:)`` to the menu source's `mediaSaved`.
@MainActor
public final class FlareMessageMediaSaves: ObservableObject {
    /// Where each save key stands; a key that is not here is idle.
    @Published public private(set) var byKey: [String: FlareMediaDownloadState] = [:]
    /// The host every call from now on uses (the latest one a host gave).
    public var host: FlareMessageMediaSaveHost
    public let keyOf: (FlareMessageData, FlareMessageContent) -> String?

    private var asked: Set<String> = []
    private var queue: Task<Void, Never>?

    public init(
        host: FlareMessageMediaSaveHost = FlareMessageMediaSaveHost(save: { _, _, _ in false }, isSaved: { _ in false },
                                                                    reveal: { _, _, _ in false }),
        keyOf: @escaping (FlareMessageData, FlareMessageContent) -> String? = flareMediaSaveKey
    ) {
        self.host = host; self.keyOf = keyOf
    }

    /// The list's `mediaDownloadStates` for `messages`: each message's state by its id, idle ones left out.
    public func states(_ messages: [FlareMessageData]) -> [String: FlareMediaDownloadState] {
        guard !byKey.isEmpty else { return [:] }
        var out: [String: FlareMediaDownloadState] = [:]
        for message in messages {
            if let key = keyOf(message, message.content), let state = byKey[key] { out[message.id] = state }
        }
        return out
    }

    /// Whether the message's media is saved here: its menu offers "show in folder" in place of "save" (the menu
    /// source's `mediaSaved`).
    public func isSaved(_ message: FlareMessageData) -> Bool {
        keyOf(message, message.content).flatMap { byKey[$0]?.isSaved } == true
    }

    /// Asks the host once per new key in `messages` whether it is saved, one at a time: a long history fans out
    /// nothing.
    public func track(_ messages: [FlareMessageData]) {
        for message in messages {
            guard let key = keyOf(message, message.content), asked.insert(key).inserted else { continue }
            let previous = queue
            queue = Task { [weak self] in
                await previous?.value
                guard let self, self.byKey[key] == nil else { return }
                let saved = (try? await self.host.isSaved(key)) ?? false
                if saved, self.byKey[key] == nil { self.byKey[key] = FlareMediaDownloadState(status: .done) }
            }
        }
    }

    /// The list's `onMediaDownload`: saves the content; a second press while it runs does nothing.
    public func download(_ message: FlareMessageData, _ content: FlareMessageContent) {
        guard let key = keyOf(message, content), byKey[key]?.isDownloading != true else { return }
        byKey[key] = FlareMediaDownloadState(status: .downloading)
        let save = host.save
        Task { [weak self] in
            let next: FlareMediaDownloadState?
            do {
                let kept = try await save(message, content) { [weak self] pct in
                    guard let self, self.byKey[key]?.isDownloading == true else { return }
                    self.byKey[key] = FlareMediaDownloadState(status: .downloading, progressPct: min(max(pct, 0), 100))
                }
                next = kept ? FlareMediaDownloadState(status: .done) : nil
            } catch {
                // The host said why; the key offers the download again.
                next = FlareMediaDownloadState(status: .failed)
            }
            self?.byKey[key] = next
        }
    }

    /// The list's `onMediaReveal`: shows the saved file; one that is gone turns back into a download, one not saved
    /// is saved.
    public func reveal(_ message: FlareMessageData, _ content: FlareMessageContent) {
        guard let key = keyOf(message, content) else { return }
        guard byKey[key]?.isSaved == true else { return download(message, content) }
        let reveal = host.reveal
        Task { [weak self] in
            let there = (try? await reveal(key, message, content)) ?? true
            guard let self, !there, self.byKey[key]?.isSaved == true else { return }
            self.byKey[key] = nil
        }
    }
}

public extension View {
    /// Keeps `saves` on the list's `messages`, asking `host` about each new file as its message shows up; the latest
    /// `host` is the one every call uses.
    func flareMessageMediaSaves(_ saves: FlareMessageMediaSaves, messages: [FlareMessageData],
                                host: FlareMessageMediaSaveHost) -> some View {
        modifier(FlareMessageMediaSavesBinding(saves: saves, messages: messages, host: host))
    }
}

/// The host's messages and calls, handed to the holder.
private struct FlareMessageMediaSavesBinding: ViewModifier {
    let saves: FlareMessageMediaSaves
    let messages: [FlareMessageData]
    let host: FlareMessageMediaSaveHost

    func body(content: Content) -> some View {
        // The host is not drawn: holding the newest one changes nothing on screen.
        saves.host = host
        let keys = messages.compactMap { saves.keyOf($0, $0.content) }
        return content
            .onAppear { saves.track(messages) }
            .onChange(of: keys) { _ in saves.track(messages) }
    }
}
