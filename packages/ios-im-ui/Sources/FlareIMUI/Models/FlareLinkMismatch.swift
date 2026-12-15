import Foundation

/// Compare only the source a sender claims with the actual link. No path, credentials,
/// query or fragment may enter a warning.
public struct FlareLinkMismatch: Hashable, Identifiable {
    let source: String
    let destination: String
    public var id: Self { self }

    private static let separators = CharacterSet.whitespacesAndNewlines
        .union(CharacterSet(charactersIn: "·，。；：、！？（）《》“”<>()\"',;|"))
    private static let fileExtensions: Set<String> = [
        "c", "cpp", "dart", "go", "h", "java", "js", "json", "jsx", "kt", "md",
        "mjs", "py", "rb", "rs", "sh", "swift", "ts", "tsx", "txt", "yaml", "yml",
    ]

    private struct Site {
        let host: String
        let port: Int?
        var address: String { port.map { "\(host):\($0)" } ?? host }

        init?(_ url: URL) {
            guard let raw = url.host?.lowercased(), !raw.isEmpty else { return nil }
            host = raw.hasSuffix(".") ? String(raw.dropLast()) : raw
            let standard = url.scheme?.lowercased() == "https" ? 443 : 80
            port = url.port == standard ? nil : url.port
        }

        func matches(_ other: Self) -> Bool {
            port == other.port && (host == other.host || host.hasSuffix("." + other.host)
                || other.host.hasSuffix("." + host))
        }

        var looksLikeHost: Bool {
            host.contains(":") || host.range(
                of: #"^(?:[a-z0-9%-]+\.)+(?:[a-z]{2,}|xn--[a-z0-9-]+|%[a-f0-9%]+)$|^(?:\d{1,3}\.){3}\d{1,3}$"#,
                options: .regularExpression
            ) != nil
        }
    }

    public static func check(_ target: URL, label: String?) -> Self? {
        guard let actual = Site(target), let label else { return nil }
        for token in label.components(separatedBy: separators) {
            let explicit = token.contains("://")
            if !explicit {
                guard token.contains(".") || token.contains(":") else { continue }
                if let dot = token.lastIndex(of: "."), fileExtensions.contains(token[token.index(after: dot)...].lowercased()) {
                    continue
                }
            }
            guard let safe = safeExternalURL(token), let url = URL(string: safe), let shown = Site(url),
                  explicit || (url.user == nil && shown.looksLikeHost), !shown.matches(actual) else { continue }
            return Self(source: shown.address, destination: actual.address)
        }
        return nil
    }
}

/// SwiftUI routes a Text tap by URL alone. Give each blocked span a local identifier so
/// another span with the same href and an honest label stays usable.
struct FlareRichLinkWarnings {
    private(set) var links: [Int: URL] = [:]
    private(set) var warnings: [URL: FlareLinkMismatch] = [:]

    init(_ runs: [FlareRichRun], revealed: Bool) {
        var end = 0
        while end < runs.count {
            let start = end
            end += 1
            guard let href = runs[start].link else { continue }
            while end < runs.count, runs[end].link == href { end += 1 }
            let label = runs[start..<end].filter { revealed || !$0.has(.spoiler) }.map(\.text).joined()
            guard let safe = safeExternalURL(href), let target = URL(string: safe),
                  let warning = FlareLinkMismatch.check(target, label: label),
                  let local = URL(string: "flare-link-warning:\(start)") else { continue }
            warnings[local] = warning
            for index in start..<end { links[index] = local }
        }
    }
}
