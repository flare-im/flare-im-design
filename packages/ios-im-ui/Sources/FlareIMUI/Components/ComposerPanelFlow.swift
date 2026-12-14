import Foundation

enum ComposerPanel: Hashable {
    case emoji, mention, actions
}

/// The composer has one panel at a time. A typed mention also remembers where to insert the name.
struct ComposerPanelFlow {
    private struct TypedMention {
        let prefix: String
        let suffix: String

        func query(in text: String) -> Substring? {
            guard text.hasPrefix(prefix), text.hasSuffix(suffix),
                  text.count >= prefix.count + suffix.count else { return nil }
            let query = text.dropFirst(prefix.count).dropLast(suffix.count)
            guard query.count <= 40, !query.contains(where: \.isNewline) else { return nil }
            return query
        }
    }

    private(set) var active: ComposerPanel?
    private var typedMention: TypedMention?
    var mentionTrigger: Int? { typedMention.map { $0.prefix.count - 1 } }
    var mentionSuffixLength: Int { typedMention?.suffix.count ?? 0 }

    func mentionQuery(in text: String) -> String? { typedMention?.query(in: text).map { String($0) } }

    mutating func toggle(_ panel: ComposerPanel) {
        active = active == panel ? nil : panel
        typedMention = nil
    }

    /// Opens the picker when the edit typed an "@" at the start of a word; true when it opened.
    mutating func textChanged(previous: String, next: String) -> Bool {
        if active == .mention {
            if typedMention != nil, mentionQuery(in: next) == nil { close(.mention) }
            return false
        }
        guard let index = ComposerView.typedMentionTrigger(previous: previous, next: next) else { return false }
        active = .mention
        typedMention = TypedMention(prefix: String(next.prefix(index + 1)), suffix: String(next.dropFirst(index + 1)))
        return true
    }

    /// Puts "@label " into `text` over the typed token, closes the picker and returns the new text. The
    /// label is the candidate's name — the roster display name the core matches — and the everyone
    /// candidate is written with `everyoneLabel`.
    mutating func pick(_ candidate: MentionCandidate, into text: String, everyoneLabel: String) -> String {
        let query = mentionQuery(in: text)
        defer { close() }
        guard typedMention == nil || query != nil else { return text }
        let name = candidate.isEveryone ? everyoneLabel : candidate.name
        return ComposerView.insertingMention(name, into: text, at: mentionTrigger, queryLength: query?.count ?? 0)
    }

    mutating func close(_ panel: ComposerPanel? = nil) {
        guard panel == nil || active == panel else { return }
        active = nil
        typedMention = nil
    }
}
