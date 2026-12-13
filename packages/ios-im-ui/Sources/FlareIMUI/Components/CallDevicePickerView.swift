import SwiftUI

public enum FlareCallDeviceKind: String, Sendable { case microphone, speaker, camera }

public struct FlareCallDevice: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let disabled: Bool

    public init(id: String, label: String, disabled: Bool = false) {
        self.id = id
        self.label = label
        self.disabled = disabled
    }
}

public struct FlareCallDeviceGroup: Sendable {
    public let kind: FlareCallDeviceKind
    public let label: String
    public let selectedId: String?
    public let devices: [FlareCallDevice]
    public let busy: Bool

    public init(kind: FlareCallDeviceKind, label: String, selectedId: String? = nil,
                devices: [FlareCallDevice], busy: Bool = false) {
        self.kind = kind
        self.label = label
        self.selectedId = selectedId
        self.devices = devices
        self.busy = busy
    }

    public var uniqueDevices: [FlareCallDevice] {
        var ids = Set<String>()
        return devices.filter { !$0.id.isEmpty && ids.insert($0.id).inserted }
    }
}

/// Single-choice device rows for the call's anchored menu. Only the host's confirmed selection is checked.
public struct CallDevicePickerView: View {
    private let groups: [FlareCallDeviceGroup]
    private let permission: FlareCapabilityState
    private let permissionText: String
    private let actionText: String?
    private let placeholder: String?
    private let onSelect: ((FlareCallDeviceKind, String) -> Void)?
    private let onPermissionAction: (() -> Void)?
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareBrandTheme) private var brand
    @FocusState private var focused: Row?
    @AccessibilityFocusState private var accessibilityFocus: Row?

    private struct Row: Hashable {
        let kind: FlareCallDeviceKind
        let id: String
    }

    public init(groups: [FlareCallDeviceGroup], permission: FlareCapabilityState, permissionText: String,
                actionText: String? = nil, placeholder: String? = nil, onSelect: ((FlareCallDeviceKind, String) -> Void)? = nil,
                onPermissionAction: (() -> Void)? = nil) {
        self.groups = groups
        self.permission = permission
        self.permissionText = permissionText
        self.actionText = actionText
        self.placeholder = placeholder
        self.onSelect = onSelect
        self.onPermissionAction = onPermissionAction
    }

    private var colors: FlareColors { FlareColors.of(.dark, brand: brand) }

    public var body: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingLg) {
            if permission != .available {
                CapabilityBoundaryView(state: permission, text: permissionText, actionText: actionText,
                                       onAction: onPermissionAction) { Text(permissionText) }
            }
            ForEach(groups, id: \.kind) { group in
                section(group)
            }
        }
        .padding(FlareSizes.spacingMd)
        .frame(maxWidth: FlareSizes.componentCallDevicePanelWidth, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: FlareSizes.radiusCard).fill(colors.callPopover))
        .onAppear { focusFirstAvailable() }
        .onChange(of: enabledRows) { _ in focusFirstAvailable() }
        .background {
            ForEach([NavigationRailMenuKey.up, .down], id: \.self) { key in
                Button { move(key) } label: { EmptyView() }
                    .keyboardShortcut(key.equivalent, modifiers: [])
                    .frame(width: .zero, height: .zero)
                    .accessibilityHidden(true)
            }
        }
    }

    private func section(_ group: FlareCallDeviceGroup) -> some View {
        let devices = group.uniqueDevices
        return VStack(alignment: .leading, spacing: .zero) {
            HStack(spacing: FlareSizes.spacingXs) {
                Text(group.label).font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.callOnStageSecondary)
                if group.busy {
                    FlareRefreshIndicator(refreshing: true, size: FlareSizes.iconSizeSm)
                        .accessibilityLabel(strings.loading)
                }
            }
            .accessibilityAddTraits(.isHeader)
            if !devices.contains(where: { $0.id == group.selectedId }) {
                Text(placeholder ?? strings.selectDevice)
                    .font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.callOnStageSecondary)
            }
            VStack(spacing: .zero) {
                ForEach(devices) { device in
                    button(device, group: group)
                }
            }
            .padding(.top, FlareSizes.spacingSm)
        }
    }

    private func button(_ device: FlareCallDevice, group: FlareCallDeviceGroup) -> some View {
        let row = Row(kind: group.kind, id: device.id)
        let chosen = device.id == group.selectedId
        return Button { onSelect?(group.kind, device.id) } label: {
            HStack(spacing: FlareSizes.spacingSm) {
                Text(device.label).font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.callOnStage)
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: .zero)
                if chosen { IconView("check", size: FlareSizes.iconSizeSm, color: colors.callOnStage) }
            }
            .padding(.horizontal, FlareSizes.spacingSm)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTargetMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlarePressStyle(fill: .clear, pressed: colors.callControlHover,
                                     shape: AnyShape(RoundedRectangle(cornerRadius: FlareSizes.radiusSm))))
        .disabled(!enabled(group, device))
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .focused($focused, equals: row)
        .accessibilityFocused($accessibilityFocus, equals: row)
        .flareFocusRing(focused == row, cornerRadius: FlareSizes.radiusSm, color: colors.borderSelected)
    }

    private func enabled(_ group: FlareCallDeviceGroup, _ device: FlareCallDevice) -> Bool {
        permission == .available && !group.busy && !device.disabled && onSelect != nil
    }

    private var enabledRows: [Row] {
        groups.flatMap { group in
            group.uniqueDevices.filter { enabled(group, $0) }.map { Row(kind: group.kind, id: $0.id) }
        }
    }

    private func focusFirstAvailable() {
        let rows = enabledRows
        if let focused, rows.contains(focused) { return }
        let selected = rows.first { row in groups.contains { $0.kind == row.kind && $0.selectedId == row.id } }
        focused = selected ?? rows.first
        accessibilityFocus = selected ?? rows.first
    }

    /// Up and down stay in a device group. Tab can move to another one.
    private func move(_ key: NavigationRailMenuKey) {
        guard let current = focused else { focusFirstAvailable(); return }
        let rows = enabledRows.filter { $0.kind == current.kind }
        guard let index = rows.firstIndex(of: current) else { return }
        let next = key == .up ? index - 1 : index + 1
        if rows.indices.contains(next) { focused = rows[next] }
    }
}
