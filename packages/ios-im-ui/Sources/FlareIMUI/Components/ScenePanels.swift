import SwiftUI

public enum FlareCapabilityState { case loading, available, unavailable, denied, failed }
public struct FlareSceneAction:Identifiable {
 public let id:String;public let label:String;public let destructive:Bool;public let disabled:Bool
 public init(id:String,label:String,destructive:Bool=false,disabled:Bool=false){self.id=id;self.label=label;self.destructive=destructive;self.disabled=disabled}
}
public struct FlareSceneEntry:Identifiable {
 public let id:String;public let title:String;public let detail:String;public let badge:String?;public let busy:Bool;public let actions:[FlareSceneAction];public let error:String?
 public init(id:String,title:String,detail:String,badge:String?=nil,busy:Bool=false,actions:[FlareSceneAction]=[],error:String?=nil){self.id=id;self.title=title;self.detail=detail;self.badge=badge;self.busy=busy;self.actions=actions;self.error=error}
}
public struct FlareDeviceSessionEntry {
    public let entry: FlareSceneEntry
    public let current: Bool
    /// Only other, explicitly identified sessions on this device can be acted on from a current row.
    let otherSessionActions: [FlareSceneAction]
    public init(entry: FlareSceneEntry, current: Bool = false, otherSessionActions: [FlareSceneAction] = []) {
        self.entry = entry
        self.current = current
        self.otherSessionActions = otherSessionActions.filter { $0.id != entry.id }
    }
}
public enum FlareMediaAvailability {case available,expired,unavailable}
public enum FlareMediaKind {case image,video,audio,file}
public struct FlareMediaEntry {
 public let entry:FlareSceneEntry;public let kind:FlareMediaKind;public let availability:FlareMediaAvailability
 public init(entry:FlareSceneEntry,kind:FlareMediaKind,availability:FlareMediaAvailability){self.entry=entry;self.kind=kind;self.availability=availability}
}
public struct FlareNotificationPreference:Identifiable {
 public let id:String;public let title:String;public let detail:String;public let value:Bool;public let enabled:Bool;public let busy:Bool
 public init(id:String,title:String,detail:String,value:Bool,enabled:Bool,busy:Bool=false){self.id=id;self.title=title;self.detail=detail;self.value=value;self.enabled=enabled;self.busy=busy}
}
private struct SceneList: View {
    let title: String
    let items: [FlareSceneEntry]
    let loading: Bool
    let error: String?
    let onAction: ((String, String) -> Void)?
    let onReload: (() -> Void)?
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: FlareSizes.fontSize2xl * scale, weight: .medium))
                .accessibilityAddTraits(.isHeader)
            if loading { ProgressBarView(indeterminate: true, label: title) }
            if let error {
                StatusBannerView(text: error, tone: .danger, actionText: strings.retry, onAction: loading ? nil : onReload)
            }
            if items.isEmpty && !loading && error == nil {
                Text(strings.noContent).padding(FlareSizes.spacingLg)
            }
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 0) {
                    Text(item.title).fontWeight(.medium)
                    if let badge = item.badge { Text(badge) }
                    Text(item.detail).fixedSize(horizontal: false, vertical: true)
                    if let error = item.error { Text(error).foregroundColor(colors.errorText).onAppear { flareAnnounce(error) } }
                    if item.busy { ProgressBarView(indeterminate: true, label: item.title) }
                    FlareFlowLayout(spacing: FlareSizes.spacingSm, lineSpacing: 0, constrainSubviews: true) {
                        ForEach(item.actions.filter { !$0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { action in
                            ButtonView(label: action.label, variant: action.destructive ? .danger : .text, size: .sm,
                                       disabled: item.busy || action.disabled || onAction == nil,
                                       appearance: .text, maintainTouchTarget: true) { onAction?(item.id, action.id) }
                        }
                    }
                }
                .padding(.vertical, FlareSizes.spacingMd)
            }
        }
        .font(.system(size: FlareSizes.fontSizeLg * scale))
        .foregroundColor(colors.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public struct MemberPanelView:View {
 let items:[FlareSceneEntry];let title:String?;let loading:Bool;let error:String?;let onAction:((String,String)->Void)?;let onReload:(()->Void)?
 @Environment(\.flareStrings) private var strings
 public init(items:[FlareSceneEntry],title:String?=nil,loading:Bool=false,error:String?=nil,onAction:((String,String)->Void)?=nil,onReload:(()->Void)?=nil){self.items=items;self.title=title;self.loading=loading;self.error=error;self.onAction=onAction;self.onReload=onReload}
 public var body:some View {SceneList(title:title ?? strings.groupMembers,items:items,loading:loading,error:error,onAction:onAction,onReload:onReload)}
}
public struct DeviceSessionsView:View {
 let items:[FlareDeviceSessionEntry];let title:String?;let currentText:String?;
 @Environment(\.flareStrings) private var strings
let loading:Bool;let error:String?;let onAction:((String,String)->Void)?;let onReload:(()->Void)?
 public init(items:[FlareDeviceSessionEntry],title:String?=nil,currentText:String?=nil,loading:Bool=false,error:String?=nil,onAction:((String,String)->Void)?=nil,onReload:(()->Void)?=nil){self.items=items;self.title=title;self.currentText=currentText;self.loading=loading;self.error=error;self.onAction=onAction;self.onReload=onReload}
 public var body:some View {SceneList(title:title ?? strings.loginDevices,items:items.map{i in FlareSceneEntry(id:i.entry.id,title:i.entry.title,detail:i.entry.detail,badge:i.current ? (currentText ?? strings.currentDevice) : i.entry.badge,busy:i.entry.busy,actions:(i.current ? [] : i.entry.actions) + i.otherSessionActions,error:i.entry.error)},loading:loading,error:error,onAction:onAction,onReload:onReload)}
}
public struct MediaCenterView:View {
 let items:[FlareMediaEntry];let transfers:[FlareTransferQueueItem]?;let title:String?;
 @Environment(\.flareStrings) private var strings
let loading:Bool;let error:String?;let onAction:((String,String)->Void)?;let onReload:(()->Void)?;let onTransferAction:((String,FlareTransferAction)->Void)?;let onRetryFailed:(([String])->Void)?
 public init(items:[FlareMediaEntry],transfers:[FlareTransferQueueItem]?=nil,title:String?=nil,loading:Bool=false,error:String?=nil,onAction:((String,String)->Void)?=nil,onReload:(()->Void)?=nil,onTransferAction:((String,FlareTransferAction)->Void)?=nil,onRetryFailed:(([String])->Void)?=nil){self.items=items;self.transfers=transfers;self.title=title;self.loading=loading;self.error=error;self.onAction=onAction;self.onReload=onReload;self.onTransferAction=onTransferAction;self.onRetryFailed=onRetryFailed}
 public var body:some View {VStack {SceneList(title:title ?? strings.filesAndMedia,items:items.map{i in FlareSceneEntry(id:i.entry.id,title:i.entry.title,detail:i.entry.detail,badge:i.entry.badge,busy:i.entry.busy,actions:i.entry.actions.filter{i.availability == .available || $0.id != "open"},error:i.entry.error)},loading:loading,error:error,onAction:onAction,onReload:onReload)
 if let transfers {TransferQueueView(items:transfers,onAction:onTransferAction,onRetryFailed:onRetryFailed).frame(height:400)}
 }}
}
public struct CapabilityBoundaryView<Content:View>:View {
 let state:FlareCapabilityState;let text:String;let actionText:String?;let onAction:(()->Void)?;let content:()->Content
 public init(state:FlareCapabilityState,text:String,actionText:String?=nil,onAction:(()->Void)?=nil,@ViewBuilder content:@escaping ()->Content){self.state=state;self.text=text;self.actionText=actionText;self.onAction=onAction;self.content=content}
 public var body:some View {if state == .available {content()} else {VStack {if state == .loading {ProgressView().accessibilityLabel(text)};StatusBannerView(text:text,tone:state == .failed ? .danger : .neutral,actionText:actionText,onAction:state == .loading ? nil : onAction)}}}
}
public struct NotificationPreferencesView:View {
 let items:[FlareNotificationPreference];let permission:FlareCapabilityState;let permissionText:String;let permissionActionText:String?;let title:String?;let onChange:((String,Bool)->Void)?;let onPermissionAction:(()->Void)?
 @Environment(\.flareStrings) private var strings
 public init(items:[FlareNotificationPreference],permission:FlareCapabilityState,permissionText:String,permissionActionText:String?=nil,title:String?=nil,onChange:((String,Bool)->Void)?=nil,onPermissionAction:(()->Void)?=nil){self.items=items;self.permission=permission;self.permissionText=permissionText;self.permissionActionText=permissionActionText;self.title=title;self.onChange=onChange;self.onPermissionAction=onPermissionAction}
    public var body: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
            Text(title ?? strings.notificationSettings).font(.headline)
            CapabilityBoundaryView(state: permission, text: permissionText, actionText: permissionActionText,
                                   onAction: onPermissionAction) { Text(permissionText) }
            ForEach(items) { item in
                Toggle(isOn: Binding(get: { item.value }, set: { onChange?(item.id, $0) })) {
                    VStack(alignment: .leading) {
                        Text(item.title)
                        Text(item.detail).font(.caption)
                    }
                }
                .toggleStyle(FlareSwitchStyle(size: .sm, fillsRow: true))
                .disabled(permission != .available || !item.enabled || item.busy || onChange == nil)
            }
        }
    }
}

/// Present inside a kit bottom sheet (auto: a sheet on the phone form factor, a Modal otherwise); host keeps it
/// open after failures. Dismissing the layer that holds it is blocked while busy (``SwiftUI/View/flareLayerDismissDisabled(_:)``).
/// ``FlareFeedback/confirm(_:)`` presents it for you. An empty `target` shows no target line.
public struct DangerConfirmView: View {
    let title: String
    let description: String
    let target: String
    let blocked: Bool
    let busy: Bool
    let error: String?
    let confirmText: String?
    let cancelText: String?
    let onConfirm: () -> Void
    let onCancel: () -> Void

    public init(title: String, description: String, target: String, busy: Bool = false, error: String? = nil,
                blocked: Bool = false,
                confirmText: String? = nil, cancelText: String? = nil,
                onConfirm: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.title = title
        self.description = description
        self.target = target
        self.blocked = blocked
        self.busy = busy
        self.error = error
        self.confirmText = confirmText
        self.cancelText = cancelText
        self.onConfirm = onConfirm
        self.onCancel = onCancel
    }

    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.flareBottomSheetHosted) private var hosted
    @Environment(\.flareModalSheetBody) private var inModal
    @Environment(\.flareCompactOverlays) private var compact
    @AccessibilityFocusState private var focused: Bool

    static let insets = EdgeInsets(top: FlareSizes.spacingXs, leading: FlareSizes.spacingLg,
                                   bottom: FlareSizes.spacingLg, trailing: FlareSizes.spacingLg)

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let stacked = compact && !inModal
        let caption = hosted && stacked
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            Text(title)
                .font(.system(size: (caption ? FlareSizes.fontSizeMd : FlareSizes.fontSizeXl) * textScale,
                              weight: caption ? .medium : .semibold))
                .foregroundColor(caption ? colors.textTertiary : colors.textPrimary)
                .multilineTextAlignment(caption ? .center : .leading)
                .frame(maxWidth: .infinity, alignment: caption ? .center : .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focused)
            if !description.isEmpty {
                Text(description).font(.system(size: FlareSizes.fontSizeLg * textScale))
                    .foregroundColor(colors.textSecondary)
            }
            if !target.isEmpty {
                Text(target).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .semibold))
                    .foregroundColor(colors.textPrimary)
            }
            if let error, !error.isEmpty {
                Text(error).font(.system(size: FlareSizes.fontSizeMd * textScale))
                    .foregroundColor(colors.errorText)
                    .onAppear { flareAnnounce(error) }
            }
            Group {
                if stacked {
                    VStack(spacing: FlareSizes.spacingSm) { buttons }
                } else {
                    HStack(spacing: FlareSizes.spacingMd) { buttons }
                }
            }
            .padding(.top, FlareSizes.spacingSm)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Self.insets)
        .onAppear { focused = true }
        .flareLayerDismissDisabled(busy)
    }

    @ViewBuilder
    private var buttons: some View {
        ButtonView(label: cancelText ?? strings.cancel, variant: .secondary, size: .lg,
                   disabled: busy, block: true, action: onCancel)
        ButtonView(label: confirmText ?? strings.confirm, variant: .danger, size: .lg,
                   loading: busy, disabled: busy || blocked, block: true, action: onConfirm)
    }
}
