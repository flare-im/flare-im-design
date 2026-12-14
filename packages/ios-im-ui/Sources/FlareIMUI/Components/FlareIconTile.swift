import SwiftUI

/// Palette pairs are shared by service shortcuts, directory entries and composer actions.
public enum FlareTileTone: Sendable {
    case green, blue, amber, orange, red, violet

    public static func forIcon(_ icon: String) -> Self {
        switch icon {
        case "wallet", "people", "group", "image", "images", "photo": return .green
        case "person-add", "list-checks", "admin", "shield", "camera", "chart", "poll", "check", "task": return .blue
        case "tags", "tag", "target", "folder", "file": return .amber
        case "calendar-check", "calendar": return .orange
        case "gift", "location", "red-packet": return .red
        default: return .violet
        }
    }

    func palette(_ colors: FlareColors) -> (background: Color, foreground: Color) {
        switch self {
        case .green: return (colors.tileGreenBackground, colors.tileGreenForeground)
        case .blue: return (colors.tileBlueBackground, colors.tileBlueForeground)
        case .amber: return (colors.tileAmberBackground, colors.tileAmberForeground)
        case .orange: return (colors.tileOrangeBackground, colors.tileOrangeForeground)
        case .red: return (colors.tileRedBackground, colors.tileRedForeground)
        case .violet: return (colors.tileVioletBackground, colors.tileVioletForeground)
        }
    }
}

public enum FlareTileSize: Sendable {
    case row, quick, action

    var side: CGFloat {
        switch self {
        case .row: return FlareSizes.componentIconTileSize
        case .quick: return FlareSizes.componentQuickTileSize
        case .action: return FlareSizes.componentActionTileSize
        }
    }
}

public struct FlareIconTile: View {
    private let icon: String
    private let tone: FlareTileTone
    private let size: FlareTileSize
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init(_ icon: String, tone: FlareTileTone? = nil, size: FlareTileSize = .row) {
        self.icon = flareIconNameOrFallback(icon) ?? "plugin"
        self.tone = tone ?? .forIcon(icon)
        self.size = size
    }

    public var body: some View {
        let colors = tone.palette(FlareColors.of(scheme, brand: brand))
        IconView(icon, size: size == .row ? FlareSizes.iconSizeMd : FlareSizes.iconSizeLg, color: colors.foreground)
            .frame(width: size.side, height: size.side)
            .background(RoundedRectangle(cornerRadius: size == .quick ? FlareSizes.radiusXl : FlareSizes.radiusLg)
                .fill(colors.background))
            .accessibilityHidden(true)
    }
}
