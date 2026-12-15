import SwiftUI

/// Only a timeline row with a current copy permission can enable its code blocks.
private enum CodeSelectionKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var flareCodeSelection: Bool {
        get { self[CodeSelectionKey.self] }
        set { self[CodeSelectionKey.self] = newValue }
    }
}

struct MessageTextSelection: View {
    let text: String
    let size: CGFloat
    let color: Color
    var code = false
    @State private var selection = 0
    @Environment(\.flareStrings) private var strings

    var body: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacing2xs) {
            #if canImport(UIKit)
            SelectableBody(text: text, size: size, color: color, code: code, selection: selection)
            if code {
                Button(strings.messageSelectCode) { selection += 1 }
                    .frame(minHeight: FlareSizes.touchTarget)
            }
            #else
            Text(verbatim: text).font(.system(size: size, design: code ? .monospaced : .default))
                .foregroundColor(color).textSelection(.enabled)
            #endif
        }
    }
}

#if canImport(UIKit)
import UIKit

private struct SelectableBody: UIViewRepresentable {
    let text: String
    let size: CGFloat
    let color: Color
    let code: Bool
    let selection: Int

    final class Coordinator { var selection = 0 }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isScrollEnabled = false
        view.isSelectable = true
        view.textContainer.lineFragmentPadding = 0
        view.textContainerInset = .zero
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        if view.text != text { view.text = text }
        view.font = code ? .monospacedSystemFont(ofSize: size, weight: .regular) : .systemFont(ofSize: size)
        view.textColor = UIColor(color)
        guard selection != context.coordinator.selection else { return }
        context.coordinator.selection = selection
        view.becomeFirstResponder()
        view.selectAll(nil)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite else { return nil }
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: size.height)
    }
}
#endif
