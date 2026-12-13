import SwiftUI

/// Only a downward release while the scroll content is pulled past the indicator arms
/// a refresh. Scroll inertia and scrolling between items cannot issue requests.
struct FlarePullState: Equatable {
    private(set) var distance: CGFloat = .zero
    private(set) var refreshing = false

    mutating func measure(_ top: CGFloat, inset: CGFloat) {
        guard !refreshing else { return }
        distance = min(FlareSizes.touchTarget, max(.zero, top - inset))
    }

    mutating func release(_ translation: CGSize) {
        let armed = distance >= FlareSizes.touchTarget && translation.height >= distance
            && translation.height > abs(translation.width)
        distance = .zero
        if armed { start() }
    }

    mutating func start() {
        guard !refreshing else { return }
        refreshing = true
    }

    mutating func reset() { self = Self() }
}

private struct FlarePullOffset: PreferenceKey {
    static var defaultValue: CGFloat { .zero }
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// A vertical scroll view whose pull indicator uses the kit theme and respects Reduce Motion.
/// Keep the scroll view in a ScrollViewReader to preserve any existing scroll-to-item behavior.
public struct FlareRefreshScrollView<Content: View>: View {
    private let onRefresh: () async -> Void
    private let content: Content
    @State private var space = UUID()
    @State private var pull = FlarePullState()
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareAppStrings) private var appStrings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init(onRefresh: @escaping () async -> Void, @ViewBuilder content: () -> Content) {
        self.onRefresh = onRefresh
        self.content = content()
    }

    public var body: some View {
        GeometryReader { viewport in
            scroll(inset: viewport.safeAreaInsets.top)
        }
        .task(id: pull.refreshing) {
            guard pull.refreshing, !Task.isCancelled else { return }
            await onRefresh()
            if !Task.isCancelled { pull.reset() }
        }
        .onDisappear { pull.reset() }
    }

    private func scroll(inset: CGFloat) -> some View {
        ScrollView {
            GeometryReader { reader in
                Color.clear.preference(key: FlarePullOffset.self,
                                       value: max(.zero, reader.frame(in: .named(space)).minY))
            }
            .frame(height: .zero)
            content
        }
        .coordinateSpace(name: space)
        .onPreferenceChange(FlarePullOffset.self) { pull.measure($0, inset: inset) }
        .simultaneousGesture(DragGesture().onEnded { pull.release($0.translation) })
        .overlay(alignment: .top) {
            if pull.refreshing || pull.distance > .zero {
                FlareRefreshIndicator(refreshing: pull.refreshing)
                    .frame(width: FlareSizes.controlHeightMd, height: FlareSizes.controlHeightMd)
                    .background(Circle().fill(FlareColors.of(scheme, brand: brand).bgElevated))
                    .frame(height: FlareSizes.touchTarget)
                    .padding(.top, inset)
                    .opacity(pull.refreshing ? 1 : Double(pull.distance / FlareSizes.touchTarget))
                    .allowsHitTesting(false)
                    .accessibilityLabel(appStrings.shellRefresh)
                    .accessibilityValue(pull.refreshing ? strings.progressBarLoading : "")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text(appStrings.shellRefresh)) { pull.start() }
    }
}

struct FlareRefreshIndicator: View {
    let refreshing: Bool
    var size: CGFloat = FlareSizes.iconSizeMd
    @State private var rotating = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        let animate = refreshing && !reduceMotion
        FlareIconImage(name: "refresh", size: size, weight: .semibold)
            .foregroundColor(FlareColors.of(scheme, brand: brand).primaryText)
            .rotationEffect(.radians(rotating ? .pi * 2 : .zero))
            .animation(animate ? FlareMotion.refreshLoopAnimation.repeatForever(autoreverses: false) : nil, value: rotating)
            .onAppear { rotating = animate }
            .onChange(of: animate) { rotating = $0 }
    }
}
