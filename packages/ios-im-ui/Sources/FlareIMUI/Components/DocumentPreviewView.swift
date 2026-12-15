#if os(iOS)
import QuickLook
import SwiftUI

/// Present one authorized local copy. The owner releases it on dismissal or failed presentation.
public struct DocumentPreviewView: UIViewControllerRepresentable {
    private let file: URL
    private let finish: (Bool) -> Void

    public init(file: URL, finish: @escaping (Bool) -> Void) {
        self.file = file
        self.finish = finish
    }

    public func makeUIViewController(context: Context) -> UIViewController {
        let host = PreviewHost(item: file as NSURL)
        host.finish = finish
        host.watchPresentation()
        return host
    }

    public func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    public static func dismantleUIViewController(_ controller: UIViewController, coordinator: ()) {
        (controller as? PreviewHost)?.finish = nil
        controller.presentedViewController?.dismiss(animated: false)
    }
}

private final class PreviewHost: UIViewController, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
    let item: NSURL
    var finish: ((Bool) -> Void)?
    private var started = false

    init(item: NSURL) {
        self.item = item
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func watchPresentation() {
        // UIKit can reject a presentation without calling completion or dismissal.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self, self.presentedViewController == nil else { return }
            self.end(false)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started, finish != nil else { return }
        started = true
        guard QLPreviewController.canPreview(item) else { end(false); return }
        let preview = QLPreviewController()
        preview.dataSource = self
        preview.delegate = self
        preview.modalPresentationStyle = .overFullScreen
        present(preview, animated: true)
    }

    private func end(_ presented: Bool) {
        let callback = finish
        finish = nil
        callback?(presented)
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
        item
    }
    func previewController(_ controller: QLPreviewController, shouldOpen url: URL, for item: QLPreviewItem) -> Bool {
        false
    }
    func previewControllerDidDismiss(_ controller: QLPreviewController) { end(true) }
}
#endif
