import SwiftUI

/// The host supplies localized copy, the optional notice and a single task.
/// Auth controls read the form's spacing and treatment from this shell.
public struct FlareAuthShell<Content: View>: View {
    private let product: String
    private let title: String
    private let subtitle: String
    private let registering: Bool
    private let tagline: String?
    private let headline: String?
    private let description: String?
    private let eyebrow: String?
    private let footer: String?
    private let backLabel: String?
    private let onBack: (() -> Void)?
    private let notice: AnyView?
    private let content: Content

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    public init(
        product: String,
        title: String,
        subtitle: String,
        registering: Bool = false,
        tagline: String? = nil,
        headline: String? = nil,
        description: String? = nil,
        eyebrow: String? = nil,
        footer: String? = nil,
        backLabel: String? = nil,
        onBack: (() -> Void)? = nil,
        notice: (() -> AnyView)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.product = product
        self.title = title
        self.subtitle = subtitle
        self.registering = registering
        self.tagline = tagline
        self.headline = headline
        self.description = description
        self.eyebrow = eyebrow
        self.footer = footer
        self.backLabel = backLabel
        self.onBack = onBack
        self.notice = notice?()
        self.content = content()
    }

    public var body: some View {
        FlareScreen(surface: .surface, scroll: false) {
            GeometryReader { proxy in
                let layout = FlareAuthLayout(size: proxy.size, scale: max(1, scale), registering: registering)
                HStack(spacing: 0) {
                    if layout.wide {
                        brandPanel(layout).frame(width: proxy.size.width * 0.44)
                    }
                    formPanel(layout)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .environment(\.flareAuthLayout, layout)
            }
        }
    }

    private var colors: FlareColors { FlareColors.of(scheme, brand: brand) }

    private func brandPanel(_ layout: FlareAuthLayout) -> some View {
        let side = min(80, max(28, layout.size.width * 0.04))
        let top = min(60, max(24, layout.size.height * 0.052))
        let artwork = layout.size.height > 560 * layout.scale
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                brandLockup(wide: true)
                if layout.size.height > 336 * layout.scale {
                    story(layout, artwork: artwork)
                        .frame(maxWidth: 480, alignment: .leading)
                        .frame(maxWidth: .infinity, minHeight: max(0, layout.size.height -
                            top * (artwork ? 2 : 1) - FlareSizes.authBrandLogoSize))
                        .padding(.bottom, artwork ? top : 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, side)
            .padding(.top, top)
        }
        .background(colors.authHero.ignoresSafeArea())
        .clipped()
    }

    private func story(_ layout: FlareAuthLayout, artwork: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let headline {
                let lines = headline.split(separator: "\n", maxSplits: 1)
                let fontSize = FlareSizes.fontSizeAuthHeadline * layout.scale
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lines.indices, id: \.self) { index in
                        Text(String(lines[index]))
                            .foregroundStyle(index == 0 ? colors.textPrimary : colors.primaryText)
                            .frame(minHeight: fontSize * 1.3)
                    }
                }
                .font(.system(size: fontSize, weight: .bold))
                .tracking(-1.44 * layout.scale)
                .accessibilityElement(children: .combine)
            }
            if let description {
                let fontSize = FlareAuthLayout.inputSize * layout.scale
                Text(description)
                    .font(.system(size: fontSize))
                    .foregroundStyle(colors.textSecondary)
                    .lineSpacing(fontSize * 0.35)
                    .frame(maxWidth: 340 * layout.scale, minHeight: fontSize * 1.65, alignment: .leading)
                    .padding(.top, FlareSizes.spacing2md)
            }
            if artwork {
                FlareAuthBrandArtwork(colors: colors)
                    .aspectRatio(1.6, contentMode: .fit)
                    .frame(maxWidth: min(FlareSizes.authArtworkWidth, layout.size.height * 0.54))
                    .frame(maxWidth: .infinity)
                    .padding(.top, min(68, max(20, layout.size.height * 0.06)))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func formPanel(_ layout: FlareAuthLayout) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !layout.wide {
                        brandLockup(wide: false)
                            .padding(.bottom, layout.logoGap)
                    }
                    heading(layout)
                    if let notice { notice.padding(.top, 18) }
                    content
                        .environment(\.flareAuthScroll, scroll)
                        .padding(.top, layout.formGap)
                    if let footer {
                        Text(footer)
                            .font(.system(size: FlareSizes.fontSizeXl * layout.scale))
                            .foregroundStyle(colors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .padding(.top, layout.footerGap)
                    }
                }
                .frame(maxWidth: FlareSizes.authFormMaxWidth, alignment: .leading)
                .padding(layout.insets)
                .frame(maxWidth: .infinity, minHeight: layout.size.height,
                       alignment: layout.centered ? .center : .top)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    @ViewBuilder private func heading(_ layout: FlareAuthLayout) -> some View {
        if let backLabel, let onBack {
            Button(action: onBack) {
                Label(backLabel, systemImage: "arrow.left")
                    .font(.system(size: FlareSizes.fontSize2xl * layout.scale, weight: .semibold))
                    .frame(minWidth: FlareSizes.touchTarget, minHeight: FlareSizes.touchTarget)
            }
            .buttonStyle(.plain)
            .foregroundStyle(colors.textLink)
            .accessibilityLabel(backLabel)
            .padding(.bottom, FlareSizes.spacingMd)
        }
        if let eyebrow {
            Text(eyebrow)
                .font(.system(size: FlareSizes.fontSizeSm * layout.scale, weight: .semibold))
                .foregroundStyle(colors.primaryText)
                .padding(.bottom, FlareSizes.spacingSm)
        }
        let titleSize = FlareSizes.fontSizeAuthTitle * layout.scale
        Text(title)
            .font(.system(size: titleSize, weight: .bold))
            .tracking(-0.98 * layout.scale)
            .foregroundStyle(colors.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: titleSize * 1.25)
        let bodySize = FlareSizes.fontSize2xl * layout.scale
        Text(subtitle)
            .font(.system(size: bodySize))
            .foregroundStyle(colors.textSecondary)
            .lineSpacing(bodySize * 0.25)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: bodySize * 1.52)
            .padding(.top, FlareSizes.spacingSm)
    }

    private func brandLockup(wide: Bool) -> some View {
        HStack(spacing: FlareSizes.spacing2sm) {
            FlareBrandLogo(size: wide ? FlareSizes.authBrandLogoSize : FlareSizes.authMobileLogoSize, variant: .mark)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                Text(product)
                    .font(.system(size: (wide ? 22 : FlareSizes.fontSize4xl) * max(scale, 1), weight: .bold))
                    .tracking(-0.8 * scale)
                    .foregroundStyle(colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let tagline {
                    Text(tagline)
                        .font(.system(size: FlareSizes.fontSizeSm * max(scale, 1)))
                        .foregroundStyle(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
