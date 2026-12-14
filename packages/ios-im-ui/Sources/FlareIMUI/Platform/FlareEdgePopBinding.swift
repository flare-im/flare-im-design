#if os(iOS)
import UIKit
typealias FlarePopRecognizer = UIGestureRecognizer
typealias FlarePopDelegate = UIGestureRecognizerDelegate
#else
import AppKit
typealias FlarePopRecognizer = NSGestureRecognizer
typealias FlarePopDelegate = NSGestureRecognizerDelegate
#endif

/// The stack owns the recognizers and their transition targets. A visible page
/// borrows only the edge delegate and leaves progress and cancellation to UIKit.
@MainActor
final class FlareEdgePopBinding: NSObject, FlarePopDelegate {
    private weak var edge: FlarePopRecognizer?
    private weak var content: FlarePopRecognizer?
    private weak var previous: FlarePopDelegate?
    private var edgeEnabled = false
    private var contentEnabled = false
    private let begin: () -> Bool

    init(begin: @escaping () -> Bool) {
        self.begin = begin
    }

    func install(edge: FlarePopRecognizer, content: FlarePopRecognizer?) {
        if self.edge !== edge || self.content !== content {
            releaseGesture()
            // Appearance and disappearance can overlap. Never save another
            // destination as the original delegate of the shared recognizer.
            (edge.delegate as? FlareEdgePopBinding)?.releaseGesture()
            self.edge = edge
            self.content = content
            edgeEnabled = edge.isEnabled
            contentEnabled = content?.isEnabled ?? false
        }
        if edge.delegate !== self {
            // A toolbar update may replace just the delegate. The borrowed
            // enablement flags still belong to this page until it leaves.
            previous = edge.delegate
            edge.delegate = self
        }
        // Hiding or updating the system bar can disable a recognizer whose
        // delegate is already ours. An interior pan must remain available to rows.
        if !edge.isEnabled { edge.isEnabled = true }
        if content?.isEnabled == true { content?.isEnabled = false }
    }

    func releaseGesture() {
        if let edge, edge.delegate === self || edge.delegate === previous {
            if edge.delegate === self { edge.delegate = previous }
            edge.isEnabled = edgeEnabled
            content?.isEnabled = contentEnabled
        }
        edge = nil
        content = nil
        previous = nil
    }

    func gestureRecognizerShouldBegin(_ recognizer: FlarePopRecognizer) -> Bool {
        recognizer === edge && recognizer.delegate === self && begin()
    }

    #if os(iOS)
    // Replacing the hidden bar's delegate must not cost the edge pan its
    // priority over a scroll view or another descendant's pan.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                           shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        recognizer === edge && other is UIPanGestureRecognizer
    }
    #endif
}
