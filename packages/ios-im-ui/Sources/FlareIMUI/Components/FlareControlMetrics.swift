import SwiftUI

struct FlareControlMetrics {
    let phone: Bool
    let compact: Bool

    var glyph: CGFloat { phone ? FlareSizes.iconSizeLg : FlareSizes.iconSizeMd }
    var toolbarGlyph: CGFloat { phone ? FlareSizes.iconSizeLg : FlareSizes.iconSizeXs }

    var headerKey: CGSize {
        guard compact else {
            return CGSize(width: FlareSizes.componentIconButtonSideMd, height: FlareSizes.controlHeightMd)
        }
        let side = phone ? FlareSizes.touchTarget : FlareSizes.touchTargetMin
        return CGSize(width: side, height: side)
    }
}

extension EnvironmentValues {
    var flareControlMetrics: FlareControlMetrics {
        #if os(iOS)
        let phone = flareCompactOverlays && horizontalSizeClass != .regular && !flareDeviceIsPointerFirst()
        #else
        // On the Mac only an explicit phone layout opts into touch controls.
        let phone = flareShellResponsiveMode == .mobile
        #endif
        return FlareControlMetrics(phone: phone, compact: flareCompactOverlays)
    }
}
