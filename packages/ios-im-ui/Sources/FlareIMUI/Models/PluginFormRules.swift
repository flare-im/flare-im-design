import Foundation

// MARK: - Forms

enum PluginFormRules {
    /// Conditions may only refer to an earlier unconditional select in this same form.
    static func visible(_ input: PluginInput, in inputs: [PluginInput], draft: [String: PluginJSONValue]) -> Bool {
        guard let condition = input.showWhen else { return true }
        guard let at = inputs.firstIndex(where: { $0.id == input.id }),
              let controller = inputs[..<at].first(where: { $0.id == condition.field }),
              controller.kind == .select, controller.showWhen == nil, !condition.anyOf.isEmpty,
              let selected = draft[controller.id]?.stringValue,
              controller.choices?.contains(where: { $0.value == selected }) == true else { return false }
        return condition.anyOf.contains(selected)
    }

    static func visibleInputs(_ inputs: [PluginInput], _ draft: [String: PluginJSONValue]) -> [PluginInput] {
        inputs.filter { visible($0, in: inputs, draft: draft) }
    }

    static func maxLength(_ input: PluginInput) -> Int? {
        if let length = input.maxLength { return length }
        switch input.kind {
        case .text, .password: return 256
        case .textarea: return 2000
        case .options: return 100
        default: return nil
        }
    }

    /// The most option rows or members of an input (options 50, members 500 when absent).
    static func maxItems(_ input: PluginInput) -> Int {
        if let max = input.max { return Int(max) }
        switch input.kind {
        case .options: return 50
        case .members: return 500
        default: return 1
        }
    }

    /// The fewest option rows the editor keeps.
    static func minRows(_ input: PluginInput) -> Int { Swift.max(Int(input.min ?? 1), 1) }

    /// Characters as the core counts them: Unicode code points.
    static func length(_ text: String) -> Int { text.unicodeScalars.count }

    static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private static func text(of value: PluginJSONValue) -> String {
        switch value {
        case .string(let s): return s
        case .number(let n): return PluginViewFormat.number(n)
        case .bool(let b): return b ? "true" : "false"
        default: return ""
        }
    }

    /// The editable draft of one input: `values[id]`, else its default.
    static func draftValue(_ input: PluginInput, values: [String: PluginJSONValue]?) -> PluginJSONValue {
        let raw = values?[input.id] ?? input.defaultValue
        switch input.kind {
        case .toggle:
            switch raw {
            case .bool(let b)?: return .bool(b)
            case .number(let n)?: return .bool(n != 0)
            case .string(let s)?: return .bool(!s.isEmpty)
            case .array?, .object?: return .bool(true)
            default: return .bool(false)
            }
        case .options:
            if let items = raw?.arrayValue { return .array(items.map { .string(text(of: $0)) }) }
            return .array(Array(repeating: .string(""), count: minRows(input)))
        case .members:
            return .array((raw?.arrayValue ?? []).compactMap { $0.stringValue.map(PluginJSONValue.string) })
        case .file, .image, .document: return PluginFileValue.read(raw)?.json ?? .null
        case .location: return PluginLocationValue.read(raw, precision: input.precision)?.json ?? .null
        case .money: return PluginMoneyRulesCheck.draft(raw)
        case .password: return .string("")
        case .text, .textarea, .select:
            return .string(raw?.stringValue ?? "")
        case .number, .datetime:
            if let n = raw?.numberValue, n.isFinite { return .number(n) }
            return .null
        }
    }

    static func draft(_ inputs: [PluginInput], values: [String: PluginJSONValue]?) -> [String: PluginJSONValue] {
        var result: [String: PluginJSONValue] = [:]
        for input in inputs where visible(input, in: inputs, draft: result) {
            if result[input.id] == nil { result[input.id] = draftValue(input, values: values) }
        }
        return result
    }

    private static func items(_ value: PluginJSONValue?) -> [String] {
        (value?.arrayValue ?? []).map { trimmed(text(of: $0)) }.filter { !$0.isEmpty }
    }

    /// The client's light check of one input: required and length.
    static func check(_ input: PluginInput, _ draft: PluginJSONValue?) -> PluginFormIssue? {
        let limit = maxLength(input)
        switch input.kind {
        case .text, .password, .textarea:
            let value = trimmed(draft?.stringValue ?? "")
            if input.required, value.isEmpty { return .required }
            if let limit, length(value) > limit { return .tooLong }
            return nil
        case .number, .datetime:
            return input.required && (draft?.numberValue == nil) ? .required : nil
        case .select:
            return input.required && (draft?.stringValue ?? "").isEmpty ? .required : nil
        case .options:
            let rows = items(draft)
            if input.required, rows.isEmpty { return .required }
            if let limit, rows.contains(where: { length($0) > limit }) { return .tooLong }
            return nil
        case .members:
            return input.required && (draft?.arrayValue ?? []).isEmpty ? .required : nil
        case .file, .image, .document:
            if draft == nil || draft == .null { return input.required ? .required : nil }
            return PluginFileValue.read(draft) == nil ? .invalidType : nil
        case .location:
            if draft == nil || draft == .null { return input.required ? .required : nil }
            return PluginLocationValue.read(draft, precision: input.precision) == nil ? .invalidType : nil
        case .money:
            return PluginMoneyRulesCheck.check(input, draft)
        case .toggle:
            return nil
        }
    }

    static func check(_ inputs: [PluginInput], _ draft: [String: PluginJSONValue]) -> [PluginFormError] {
        visibleInputs(inputs, draft).compactMap { input in check(input, draft[input.id]).map { PluginFormError(input: input.id, issue: $0) } }
    }

    /// What submit hands over: trimmed text, cleaned option rows, only the inputs with a value.
    static func values(_ inputs: [PluginInput], _ draft: [String: PluginJSONValue]) -> [String: PluginJSONValue] {
        var out: [String: PluginJSONValue] = [:]
        for input in visibleInputs(inputs, draft) {
            let value = draft[input.id]
            switch input.kind {
            case .password:
                let text = value?.stringValue ?? ""
                if !text.isEmpty { out[input.id] = .string(text) }
            case .text, .textarea:
                let text = trimmed(value?.stringValue ?? "")
                if !text.isEmpty { out[input.id] = .string(text) }
            case .number, .datetime:
                if let n = value?.numberValue, n.isFinite { out[input.id] = .number(n) }
            case .toggle:
                out[input.id] = .bool(value?.boolValue ?? false)
            case .select:
                if let s = value?.stringValue, !s.isEmpty { out[input.id] = .string(s) }
            case .options:
                let rows = items(value)
                if !rows.isEmpty { out[input.id] = .array(rows.map(PluginJSONValue.string)) }
            case .members:
                if let ids = value?.arrayValue, !ids.isEmpty { out[input.id] = .array(ids) }
            case .file, .image, .document:
                if let file = PluginFileValue.read(value) { out[input.id] = file.json }
            case .location:
                if let fix = PluginLocationValue.read(value, precision: input.precision) { out[input.id] = fix.json }
            case .money:
                if let money = PluginMoneyRulesCheck.value(input, value) { out[input.id] = money.json }
            }
        }
        return out
    }

    /// The words for one form error under its input.
    static func issueText(_ issue: PluginFormIssue, _ input: PluginInput?, _ strings: FlareStrings) -> String {
        switch issue {
        case .required: return strings.pluginFormRequired
        case .tooLong: return strings.pluginFormTooLong
        case .outOfRange: return strings.pluginFormOutOfRange
        case .duplicateItem: return strings.pluginFormDuplicateItem
        case .tooFewItems:
            return strings.pluginFormTooFewItems.replacingOccurrences(of: "{n}", with: String(Int(input?.min ?? 1)))
        case .tooManyItems:
            return strings.pluginFormTooManyItems.replacingOccurrences(of: "{n}", with: String(input.map(maxItems) ?? 1))
        default: return strings.pluginFormInvalid
        }
    }

    /// "{length}/{maxLength}" under a text or textarea.
    /// R6: the "n/max" counter, only with a limit of at most 200 and something typed.
    static func counter(_ input: PluginInput, _ draft: PluginJSONValue?) -> String? {
        guard input.kind == .text || input.kind == .textarea, let limit = maxLength(input) else { return nil }
        let typed = length(trimmed(draft?.stringValue ?? ""))
        guard PluginExperienceRules.showsCounter(maxLength: limit, length: typed) else { return nil }
        return "\(typed)/\(limit)"
    }
}

/// A page action's native target for the form that holds its `into` input; a new `token` runs it again.
public struct PluginNativeIntoRequest: Equatable, Sendable {
    public let target: PluginActionTarget
    public let token: UUID
    public init(target: PluginActionTarget, token: UUID = UUID()) { self.target = target; self.token = token }
}

extension PluginFormRules {
    /// Host capabilities that write a file into an upload input.
    static let uploadCapabilities: Set<String> = ["documentCapture", "selectImage", "camera", "selectFile"]

    /// Which key of `input` a native action `target` runs through when it names that input as `into`
    /// (spec/plugin-native-into-vectors.json): `file` (the input's own choose, or replace when it holds a file) for
    /// an upload capability into an upload input, `location` (its locate key) for `locationOnce` into a location
    /// input, nil otherwise (the action goes out as itself).
    static func nativeIntoKey(_ target: PluginActionTarget?, _ input: PluginInput) -> String? {
        guard let target, target.kind == "native", let into = target.into, into == input.id else { return nil }
        if target.capability == "locationOnce" { return input.kind == .location ? "location" : nil }
        guard let capability = target.capability, uploadCapabilities.contains(capability), input.kind.isUpload else {
            return nil
        }
        return "file"
    }
}

/// A form being filled in: the draft, which inputs were edited (their client issue shows; their host error is
/// spent) and whether submit was tried (every issue shows).
struct PluginFormState: Equatable, Sendable {
    let inputs: [PluginInput]
    let scope: String
    var files: [String: PluginFileState] = [:]
    var draft: [String: PluginJSONValue]
    var edited: Set<String> = []
    var editedSinceErrors: Set<String> = []
    var attempted = false

    init(inputs: [PluginInput], values: [String: PluginJSONValue]?, scope: String = UUID().uuidString) {
        self.inputs = inputs; self.scope = scope
        draft = PluginFormRules.draft(inputs, values: values)
        for input in inputs where input.kind.isUpload {
            let value = PluginFileValue.read(draft[input.id])
            files[input.id] = PluginFileState(scope: scope, generation: 0, phase: value == nil ? .empty : .uploaded, value: value)
        }
    }

    @discardableResult mutating func set(_ id: String, _ value: PluginJSONValue) -> [PluginFileAction] {
        guard draft[id] != value else { return [] }
        var invalidations: [PluginFileAction] = []
        for dependent in inputs where dependent.showWhen?.field == id {
            draft[dependent.id] = nil
            edited.remove(dependent.id); editedSinceErrors.insert(dependent.id)
            if dependent.kind.isUpload { invalidations.append(fileAction(.invalidate, input: dependent)) }
        }
        draft[id] = value
        edited.insert(id)
        editedSinceErrors.insert(id)
        return invalidations
    }

    mutating func fileAction(_ action: PluginFileActionKind, input: PluginInput) -> PluginFileAction {
        var state = files[input.id] ?? PluginFileState(scope: scope, generation: 0)
        if [.choose, .replace, .cancel, .remove, .invalidate].contains(action) {
            state = PluginFileState(scope: scope, generation: state.generation + 1,
                                    phase: [.choose, .replace].contains(action) ? .selected : .empty)
            draft[input.id] = nil
        }
        files[input.id] = state
        editedSinceErrors.insert(input.id)
        return PluginFileAction(action: action, input: input, scope: scope, generation: state.generation,
                                formValues: PluginFormRules.values(inputs, draft))
    }

    mutating func acceptFiles(_ updates: [String: PluginFileState]) {
        for input in PluginFormRules.visibleInputs(inputs, draft) where input.kind.isUpload {
            guard let next = updates[input.id], let own = files[input.id],
                  next.scope == scope, next.generation == own.generation else { continue }
            files[input.id] = next
            draft[input.id] = next.phase == .uploaded ? next.value?.json : nil
        }
    }

    var filePending: Bool {
        PluginFormRules.visibleInputs(inputs, draft).contains {
            $0.kind.isUpload && [.selected, .uploading, .failed].contains(files[$0.id]?.phase ?? .empty)
        }
    }

    /// New host errors apply again to every input.
    mutating func hostErrorsChanged() { editedSinceErrors = [] }

    /// The text under an input: the host's first error for it, else the client's issue once it may show.
    func errorText(_ input: PluginInput, hostErrors: [PluginFormError], _ strings: FlareStrings) -> String? {
        guard PluginFormRules.visible(input, in: inputs, draft: draft) else { return nil }
        if !editedSinceErrors.contains(input.id), let host = hostErrors.first(where: { $0.input == input.id }) {
            return PluginFormRules.issueText(host.issue, input, strings)
        }
        guard attempted || edited.contains(input.id) else { return nil }
        return PluginFormRules.check(input, draft[input.id]).map { PluginFormRules.issueText($0, input, strings) }
    }

    /// Runs the check: the values to submit, or nil (and every issue shows) when one fails.
    mutating func submit(_ inputs: [PluginInput]) -> [String: PluginJSONValue]? {
        attempted = true
        guard !filePending, PluginFormRules.check(inputs, draft).isEmpty else { return nil }
        return PluginFormRules.values(inputs, draft)
    }

    /// Report the original row before the normal option serializer trims and drops empty items.
    func wrongOption(_ input: PluginInput) -> (index: Int, issue: PluginFormIssue)? {
        var seen = Set<String>()
        for (index, raw) in rows(input.id).enumerated() {
            let value = PluginFormRules.trimmed(raw)
            if value.isEmpty { return (index, .required) }
            if !seen.insert(value).inserted { return (index, .duplicateItem) }
            if let limit = PluginFormRules.maxLength(input), PluginFormRules.length(value) > limit {
                return (index, .tooLong)
            }
        }
        return nil
    }

    var restorable: [String: PluginJSONValue] {
        var result: [String: PluginJSONValue] = [:]
        for input in PluginFormRules.visibleInputs(inputs, draft)
            where [.text, .options, .toggle, .select, .number, .datetime].contains(input.kind) {
            result[input.id] = draft[input.id]
        }
        return result
    }

    func unchanged(_ text: [String: String]) -> Bool {
        text.contains { key, baseline in
            PluginFormRules.trimmed(draft[key]?.stringValue ?? "") == PluginFormRules.trimmed(baseline)
        }
    }

    func firstWrongField(distinctOptions: Bool) -> String? {
        for input in PluginFormRules.visibleInputs(inputs, draft) {
            if distinctOptions && input.kind == .options, let row = wrongOption(input) {
                return "\(input.id).\(row.index)"
            }
            if PluginFormRules.check(input, draft[input.id]) != nil { return input.id }
        }
        return nil
    }

    // Options rows.

    func rows(_ id: String) -> [String] { (draft[id]?.arrayValue ?? []).map { $0.stringValue ?? "" } }

    func canAddRow(_ input: PluginInput) -> Bool { rows(input.id).count < PluginFormRules.maxItems(input) }

    func canRemoveRow(_ input: PluginInput) -> Bool { rows(input.id).count > PluginFormRules.minRows(input) }

    mutating func setRow(_ input: PluginInput, _ index: Int, _ value: String) {
        var rows = self.rows(input.id)
        guard rows.indices.contains(index) else { return }
        rows[index] = value
        set(input.id, .array(rows.map(PluginJSONValue.string)))
    }

    mutating func addRow(_ input: PluginInput) {
        guard canAddRow(input) else { return }
        set(input.id, .array((self.rows(input.id) + [""]).map(PluginJSONValue.string)))
    }

    mutating func removeRow(_ input: PluginInput, _ index: Int) {
        var rows = self.rows(input.id)
        guard canRemoveRow(input), rows.indices.contains(index) else { return }
        rows.remove(at: index)
        set(input.id, .array(rows.map(PluginJSONValue.string)))
    }
}
