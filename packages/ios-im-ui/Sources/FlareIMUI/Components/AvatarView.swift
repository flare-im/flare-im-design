import SwiftUI

/// A compact avatar with a full touch target for a page header.
public struct ScreenHeaderAvatarLink<Destination: View>: View {
    private let userId: String
    private let displayName: String
    private let avatarURL: String?
    private let avatarLocalPath: String?
    private let label: String
    private let destination: () -> Destination

    public init(userId: String, displayName: String, avatarURL: String? = nil, avatarLocalPath: String? = nil,
                label: String, @ViewBuilder destination: @escaping () -> Destination) {
        self.userId = userId
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.avatarLocalPath = avatarLocalPath
        self.label = label
        self.destination = destination
    }

    public var body: some View {
        NavigationLink(destination: destination) {
            ScreenHeaderAvatar(userId: userId, displayName: displayName, avatarURL: avatarURL, avatarLocalPath: avatarLocalPath)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Header avatar for apps that switch the active destination through the shell.
public struct ScreenHeaderAvatarButton: View {
    private let avatar: ScreenHeaderAvatar
    private let label: String
    private let action: () -> Void

    public init(userId: String, displayName: String, avatarURL: String? = nil, avatarLocalPath: String? = nil,
                label: String, action: @escaping () -> Void) {
        avatar = ScreenHeaderAvatar(userId: userId, displayName: displayName, avatarURL: avatarURL, avatarLocalPath: avatarLocalPath)
        self.label = label
        self.action = action
    }

    public var body: some View {
        Button(action: action) { avatar }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }
}

private struct ScreenHeaderAvatar: View {
    let userId: String
    let displayName: String
    let avatarURL: String?
    let avatarLocalPath: String?

    var body: some View {
        AvatarView(userId: userId, displayName: displayName, avatarURL: avatarURL, localPath: avatarLocalPath, size: FlareSizes.iconSizeXl)
            .flareTouchTarget()
    }
}

/// Presence state shown as a corner dot on ``AvatarView``. Neutral spec union
/// `'online' | 'offline' | 'busy' | 'away'`.
public enum FlarePresence: Sendable {
    case online, offline, busy, away
}

/// Round user avatar — image, or deterministic initials fallback, plus an
/// optional presence dot. Spec: General/Avatar (`AvatarView`).
/// Rows using the same web URL share a download and a decoded in-memory thumbnail; the
/// row's own copy (`localPath`, from the SDK media cache) is read before the network.
/// While the photo loads the avatar is its plain tint; initials show only with no photo or a failed one.
public struct AvatarView: View {
    private let userId: String
    private let displayName: String
    let photoURL: URL?
    let localFile: URL?
    var imageLoader = AvatarImageLoader.shared
    @State private var photo: AvatarImageLoader.Photo?
    @State private var failedURL: URL?
    private let size: CGFloat
    private let presence: FlarePresence?
    private let group: Bool
    private let retryGeneration: Int

    private struct LoadKey: Equatable {
        let url: URL
        let localFile: URL?
        let retryGeneration: Int
    }

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(
        userId: String,
        displayName: String,
        avatarURL: String? = nil,
        localPath: String? = nil,
        size: CGFloat = FlareSizes.avatarSize,
        presence: FlarePresence? = nil,
        group: Bool = false,
        retryGeneration: Int = 0
    ) {
        self.userId = userId
        self.displayName = displayName
        // The only path read from disk: the SDK media cache's copy, passed by the host.
        let local = localPath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        localFile = local.isEmpty ? nil : URL(fileURLWithPath: local)
        photoURL = Self.webURL(avatarURL) ?? localFile
        self.size = size
        self.presence = presence
        self.group = group
        self.retryGeneration = retryGeneration
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        ZStack(alignment: .bottomTrailing) {
            avatarBody
                .frame(width: size, height: size)
                .clipShape(group ? AnyShape(RoundedRectangle(cornerRadius: FlareSizes.radiusXl)) : AnyShape(Circle()))
                .accessibilityLabel(group ? strings.displayNameGroup : displayName)
            if !group, let presence {
                Circle()
                    .fill(Self.presenceColor(colors, presence))
                    .frame(width: size * 0.28, height: size * 0.28)
                    .overlay(Circle().stroke(colors.bgPrimary, lineWidth: 2))
            }
        }
        .frame(width: size, height: size)
    }

    /// Avatar addresses can come from messages. Never infer a host or open a local file.
    private static func webURL(_ raw: String?) -> URL? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URLComponents(string: raw), let host = url.host, !host.isEmpty,
              let scheme = url.scheme?.lowercased(), flareSafeURLSchemes.contains(scheme) else { return nil }
        return url.url
    }

    @ViewBuilder private var avatarBody: some View {
        if let url = photoURL {
            let current: AvatarImageLoader.Photo? = {
                if let photo, photo.url == url, photo.localFile == localFile { return photo }
                if let hit = imageLoader.cached(url, localFile: localFile) { return hit }
                if let photo, photo.url == url { return photo }
                return nil
            }()
            Group {
                if let current {
                    Image(flarePlatformImage: current.image).resizable().scaledToFill()
                } else if failedURL == url {
                    initials
                } else {
                    tint.bg
                }
            }
            .task(id: LoadKey(url: url, localFile: localFile, retryGeneration: retryGeneration)) {
                guard !(photo?.url == url && photo?.localFile == localFile) else { return }
                if failedURL == url { failedURL = nil }
                let loaded = await imageLoader.photo(for: url, localFile: localFile)
                guard !Task.isCancelled else { return }
                if let loaded { photo = loaded; failedURL = nil } else { failedURL = url }
            }
        } else {
            initials
        }
    }

    // Seed by the stable display name (not the id, which varies by surface —
    // peer id vs conversation id vs sender id) so a person is one colour
    // everywhere: list, chat header, message bubbles.
    private var tint: (bg: Color, fg: Color) {
        Self.seedTint(displayName.isEmpty ? userId : displayName, FlareColors.of(scheme, brand: flareBrandTheme))
    }

    private var initials: some View {
        let tint = tint
        return ZStack {
            tint.bg
            Text(Self.initials(displayName))
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundColor(tint.fg)
        }
    }

    /// The name's first character, upper-cased (Vue `FlareAvatar`: one letter for "Lab Bob", 「群」 for a group).
    static func initials(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "?" : String(trimmed.prefix(1)).uppercased()
    }

    /// Soft pastel identity — matches the reference app (avatarPastelForKey): a
    /// tinted surface + dark initials reads more premium than a saturated solid
    /// and stays legible in both themes.
    /// 身份色板现在来自 token 真源(`colors.avatarTint.*`),四端同一组值、**并且有暗色**。
    /// 原来这里是 6 组 sRGB 浮点三元组:肉眼核对不了,三端各写一份,暗色下还会当作
    /// 浅色马卡龙直接糊在深色表面上 —— 只有 web 侧做过暗色处理。
    /// 顺序是契约的一部分(按种子哈希取模选色),生成器不排序,按真源里的插入序走。
    static func seedTint(_ seed: String, _ colors: FlareColors) -> (bg: Color, fg: Color) {
        let pairs: [(Color, Color)] = [
            (colors.avatarTintBlueBg, colors.avatarTintBlueFg),
            (colors.avatarTintPurpleBg, colors.avatarTintPurpleFg),
            (colors.avatarTintPinkBg, colors.avatarTintPinkFg),
            (colors.avatarTintGreenBg, colors.avatarTintGreenFg),
            (colors.avatarTintAmberBg, colors.avatarTintAmberFg),
            (colors.avatarTintSlateBg, colors.avatarTintSlateFg),
        ]
        return pairs[tintIndex(seed)]
    }

    /// The palette slot of `seed`, computed exactly as Vue `avatarTint` does (JS: per code point its first UTF-16
    /// unit `c`, `hash = c + ((hash << 5) - hash)` with the shift on int32, then `|hash| % 6`; a blank seed is
    /// "user"), so one name gets one colour on every platform.
    static func tintIndex(_ seed: String) -> Int {
        var hash: Int64 = 0
        for scalar in (seed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "user" : seed).unicodeScalars {
            let unit = scalar.value > 0xFFFF ? 0xD800 + ((scalar.value - 0x10000) >> 10) : scalar.value
            hash = Int64(Int32(truncatingIfNeeded: hash) << 5) - hash + Int64(unit)
        }
        return Int(hash.magnitude % 6)
    }

    static func presenceColor(_ colors: FlareColors, _ presence: FlarePresence) -> Color {
        switch presence {
        case .online: return colors.success
        case .busy: return colors.error
        case .away: return colors.warning
        case .offline: return colors.textTertiary
        }
    }
}
