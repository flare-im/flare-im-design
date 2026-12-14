/// The choices blocks' local state: drafts and the submit awaiting the host. A submitted
/// selection shows at once and pauses the block until a new view arrives (the truth) or the host reports a failure
/// (`error` turns non-empty, or the host settles — `settleToken` moves, or `busyActionId` leaves the action — while
/// `error` or `formErrors` is set), which reverts it. A clean settle keeps the mark until the new view.
struct PluginChoicesInteraction: Equatable, Sendable {
    struct Pending: Equatable, Sendable {
        let block: Int
        let actionId: String
        let selection: [Int]
    }

    /// Drafts by block position.
    private(set) var drafts: [Int: [Int]] = [:]
    var pending: Pending?

    func isInteractive(_ block: PluginChoicesBlock, at index: Int, locked: Bool) -> Bool {
        block.action != nil && block.action?.disabledReason == nil && !block.closed && !locked && pending?.block != index
    }

    /// The indices drawn as chosen: the submit awaiting the host, else the draft, else the view's.
    func shown(_ block: PluginChoicesBlock, at index: Int) -> [Int] {
        if let pending, pending.block == index { return pending.selection }
        if block.action != nil, !block.closed { return drafts[index] ?? block.selection }
        return block.selection
    }

    /// A non-empty draft that differs from the view's selection and is within the limit.
    func submitEnabled(_ block: PluginChoicesBlock, at index: Int) -> Bool {
        let draft = drafts[index] ?? block.selection
        return !draft.isEmpty && Set(draft) != Set(block.selection) && draft.count <= (block.cap ?? .max)
    }

    /// An option held back by the limit (spec rules.maxSelections): the draft is full and does not hold it. The ones in
    /// the draft stay tappable, so unticking one frees the rest; a selection above a lowered limit can only shrink.
    func capped(_ block: PluginChoicesBlock, at index: Int, option: Int) -> Bool {
        guard let cap = block.cap else { return false }
        let draft = shown(block, at: index)
        return draft.count >= cap && !draft.contains(option)
    }

    /// Only RSVP replies are immediate. A single pick replaces the draft, a multiple pick toggles an option.
    mutating func tap(_ block: PluginChoicesBlock, at index: Int, option: Int, locked: Bool) -> [Int]? {
        guard isInteractive(block, at: index, locked: locked),
              block.options.contains(where: { $0.index == option }) else { return nil }
        if block.multiple {
            guard !capped(block, at: index, option: option) else { return nil }
            var draft = Set(drafts[index] ?? block.selection)
            if draft.contains(option) { draft.remove(option) } else { draft.insert(option) }
            drafts[index] = draft.sorted()
            return nil
        }
        if block.selection == [option] {
            cancel(at: index)
        } else if block.action?.id == "rsvp" {
            return [option]
        } else {
            drafts[index] = [option]
        }
        return nil
    }

    mutating func cancel(at index: Int) { drafts[index] = nil }

    /// The draft to submit, ascending. An unchanged or locked block has nothing to submit.
    func submission(_ block: PluginChoicesBlock, at index: Int, locked: Bool) -> [Int]? {
        guard isInteractive(block, at: index, locked: locked), submitEnabled(block, at: index) else { return nil }
        return drafts[index]
    }

    /// The selection went to the host: it shows until settled.
    mutating func submitted(block index: Int, actionId: String, selection: [Int]) {
        pending = Pending(block: index, actionId: actionId, selection: selection.sorted())
    }

    /// A new view is the truth.
    mutating func viewChanged() { pending = nil; drafts = [:] }

    mutating func revert() {
        guard let pending else { return }
        drafts[pending.block] = nil
        self.pending = nil
    }

    mutating func errorChanged(from old: String?, to new: String?) {
        if let new, !new.isEmpty, new != old { revert() }
    }

    /// The fallback settle: `busyActionId` left the pending action.
    mutating func busyActionChanged(from old: String?, to new: String?, error: String?,
                                    formErrors: [PluginFormError] = []) {
        guard let old, old != new, pending?.actionId == old else { return }
        settled(error: error, formErrors: formErrors)
    }

    /// The host settled the action (`settleToken` moved): a result with an error or form errors reverts the submit,
    /// read now, so the same error text as before still reverts; a clean one keeps the mark until the new view.
    mutating func settled(error: String?, formErrors: [PluginFormError] = []) {
        if PluginHostSignal.failed(error: error, formErrors: formErrors) { revert() }
    }

    /// One host change, seen whole: a new error reverts; `settleToken` moving or `busyActionId` leaving the pending
    /// action settles. Signals arriving together settle once (settling is idempotent).
    mutating func hostChanged(from old: PluginHostSignal, to new: PluginHostSignal) {
        errorChanged(from: old.error, to: new.error)
        if new.settleToken != old.settleToken {
            settled(error: new.error, formErrors: new.formErrors)
        }
        busyActionChanged(from: old.busyActionId, to: new.busyActionId, error: new.error, formErrors: new.formErrors)
    }
}
