/// Track IME transitions separately from the text binding. A candidate may change
/// repeatedly and its final spelling may match the last marked value.
struct SearchInputState {
    enum Key: CaseIterable { case up, down, escape, submit }

    private(set) var composing = false

    mutating func update(_ text: String, marked: Bool, committedOnly: Bool,
                         write: (String) -> Void, notify: (Bool) -> Void) {
        let changed = composing != marked
        composing = marked
        if changed && marked { notify(true) }
        if !marked || !committedOnly { write(text) }
        if changed && !marked { notify(false) }
    }

    /// Check both the latest edit and the responder's live range. A key may
    /// arrive between a change to the range and the editing notification.
    func acceptsCommands(marked: Bool) -> Bool {
        !marked && !composing
    }

    func perform(_ key: Key, marked: Bool, keyboard: FlareSearchKeyboard?, submit: () -> Void) {
        guard acceptsCommands(marked: marked) else { return }
        switch key {
        case .up: keyboard?.onMove?(-1)
        case .down: keyboard?.onMove?(1)
        case .escape: keyboard?.onEscape?()
        case .submit: submit()
        }
    }
}
