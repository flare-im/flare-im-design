// Architectural guard for migrated surfaces, not a substitute for interaction tests.
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
const root = fileURLToPath(new URL('../../', import.meta.url));
const imApps = 'flare-im-examples/apps';
// Without the sibling checkout (a CI clone of this repository alone) the gate skips, like the
// reference-app consumer gate does.
if (!existsSync(resolve(root, imApps))) {
  console.log(`ui reuse skipped: no sibling checkout at ${imApps}`);
  process.exit(0);
}
let failures = 0;
let checked = 0;
// A Dart library is its file and its `part` files: a screen split into parts is still one surface.
function librarySource(path) {
  const full = resolve(root, path);
  const source = readFileSync(full, 'utf8');
  if (!path.endsWith('.dart')) return source;
  const parts = [...source.matchAll(/^part '([^']+)';/gm)].map(([, part]) => readFileSync(resolve(dirname(full), part), 'utf8'));
  return [source, ...parts].join('\n');
}
function check(path, required, forbidden) {
  const source = librarySource(path);
  checked++;
  const ok = required.every(pattern => pattern.test(source)) && !forbidden.test(source);
  console.log(`${ok ? 'PASS' : 'FAIL'} ${path}`);
  if (!ok) failures++;
}
// The 我 page (base_shell's me tab part) hands whole surfaces to the kit (profile panel, settings
// sections), so guard the composites instead of a standalone button.
check(`${imApps}/flare-im-flutter-app/lib/screens/base_shell.dart`, [/FlareProfilePanel\(/, /FlareSettingsSection\(/, /package:flare_im_design/], /\b(?:FilledButton|OutlinedButton|TextButton|TextField|AlertDialog)\s*[.(]/);
// The feed delegates its publish button to the same widget as My Moments.
check(`${imApps}/flare-im-flutter-app/lib/screens/moments_screen.dart`, [
  /import 'moment_publish\.dart';/, /MomentPublishButton\(/, /package:flare_im_design/,
], /\b(?:FilledButton|OutlinedButton|TextButton|TextField|AlertDialog)\s*[.(]/);
for (const page of ['moment_publish', 'base_shell']) {
  check(`${imApps}/flare-im-flutter-app/lib/screens/${page}.dart`, [/FlareButton\(/, /package:flare_im_design/], /\b(?:FilledButton|OutlinedButton|TextButton|TextField|AlertDialog)\s*[.(]/);
}
// The IM action host now delegates whole contact/group/request/search surfaces to the kit, so
// it legitimately has no standalone button. Guard the high-level components instead of requiring a
// token FlareButton call that would reward adding redundant app-side chrome.
check(`${imApps}/flare-im-flutter-app/lib/screens/im_action_screens.dart`, [
  /FlareContactDetail\(/,
  /FlareGroupDetail\(/,
  /FlareNewFriendRequests\(/,
  /package:flare_im_design/,
], /\b(?:FilledButton|OutlinedButton|TextButton|TextField|AlertDialog)\s*[.(]/);
// The Tauri app compiles the web app's pages (its own src holds only host overrides), so the web
// entries below guard both; the obsolete list at the end keeps it from growing pages of its own again.
// Settings rows come from the kit, either one row at a time or as a whole settings list.
check(`${imApps}/flare-im-web-app/src/components/SettingsPanel.vue`, [/FlareSettingsRow|FlareSettingsList/, /@flareim\/design-vue/], /SettingsToggleRow|SettingsMenuItem|settings-toggle-row|settings-menu-item/);
for (const [panel, kit] of [['ContactDetailPanel', /<FlareContactDetail/], ['GroupDetailPanel', /<FlareGroupDetail/]]) {
  check(`${imApps}/flare-im-web-app/src/components/${panel}.vue`, [kit, /@flareim\/design-vue/], /SettingsToggleRow|SettingsMenuItem|settings-toggle-row|settings-menu-item/);
}
for (const page of ['FriendActionScreens', 'MomentsScreen']) {
  // A kit dialog surface: the FormDialog component, or the dialog presenter that replaced it for
  // screens that only need a prompt (`LocalFlareDialog.prompt`, Round 5).
  check(`${imApps}/flare-im-android-app/app/src/main/kotlin/com/flare/im/app/${page}.kt`, [/com\.flare\.im\.ui\.(?:FormDialog|LocalFlareDialog)/], /\b(?:AlertDialog|TextButton|OutlinedTextField)\s*\(/);
}
check(`${imApps}/flare-im-ios-app/Sources/FlareIMApp/AuthView.swift`, [/InputView\(/, /FormFieldView\(/, /ButtonView\(/], /\b(?:TextField|SecureField|glassInput|fieldBackground)\s*\(/);
for (const app of ['web']) {
  check(`${imApps}/flare-im-${app}-app/src/components/ContactDetailPanel.vue`, [/FlareFormSheet/, /@flareim\/design-vue/], /contact-detail-panel__sheet-actions|<FlareBottomSheet/);
}
// Same rule as Android's: the form sheet component, or the kit presenter that replaced it for a
// single prompt (`FlareFeedback.prompt`) with the kit's own sheet.
// Add/join pages use the kit search control; request messages use the kit prompt.
// Requiring a spare InputView would reward redundant fields after that migration.
check(`${imApps}/flare-im-ios-app/Sources/FlareIMApp/FriendActionViews.swift`, [/FormSheetView\(|FlareFeedback\.prompt|flareBottomSheet/, /SearchBarView\(/], /\b(?:TextField|SecureField|TextEditor)\s*\(/);
// FR-114: a message row answers to two ids — the one the list draws it with and the core's id for
// it — and locating a quoted message depends on the app filling the second one. Nothing else would
// catch its removal: the natives have no unit test target over their SDK adapters, and every gate
// stays green without it while a quote of your own message reads as "that message is gone".
for (const [app, file] of [
  ['flare-im-flutter-app', 'lib/sdk/im_client.dart'],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Chat/ChatViewModel+MessageMapping.swift'],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/features/chat/ChatViewModel.kt'],
]) {
  check(`${imApps}/${app}/${file}`, [/FlareMessageData\(/, /serverId/], /$^/);
}

// B8: the trip a tapped quote takes when the message it names is not loaded — ask the list, read a page,
// ask again. All five apps had written it, with five different page budgets (48, 48, 24, 20, 5) and five
// different ideas about waiting for the list to draw the page it had just read. It is the kit's now, and
// an app that grows a sixth copy of the loop would pass every other gate. An app on the core timeline view
// takes the kit's other form of the same trip, the one that opens a window around the message.
for (const [app, file, wired] of [
  ['flare-im-web-app', 'src/components/ChatArea.vue', /useChatPositionViewModel\(convId[,)]/],
  ['flare-im-flutter-app', 'lib/screens/chat_screen.dart', /flareLocateMessage(?:Around)?\(/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Chat/ChatView+Timeline.swift', /FlareLocate\.run(?:Around)?\(/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/ChatScreen.kt', /ChatMessageLocator\(session,/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}
// The split chat surfaces forward typed intents to the operation used for restoration.
check(`${imApps}/flare-im-web-app/src/components/ChatArea.vue`, [
  /@intent="onTimelineIntent"/, /case "locate": locate\(intent\.targetMessageId\)/,
], /$^/);
check(`${imApps}/flare-im-web-app/src/features/chat/useChatPositionViewModel.ts`, [
  /from "@flareim\/design-vue\/utils"/, /await flareLocateMessageAround\(/, /openAround: anchor => openTimelineAround\(/,
], /\bflareLocateMessage\(/);
const androidChat = `${imApps}/flare-im-android-app/app/src/main/kotlin/com/flare/im/app`;
check(`${androidChat}/ChatScreen.kt`, [/onLocateMessage = \{ locator\.locate\(it\) \}/], /$^/);
check(`${androidChat}/ChatMessageLocator.kt`, [
  /import com\.flare\.im\.ui\.flareLocateMessageAround\b/, /flareLocateMessageAround\(/, /openAround = /,
], /\bflareLocateMessage\(/);

// B5: the swipe that starts a reply. The kits raise it; an app that does not take it has a gesture
// that does nothing, which looks exactly like a gesture that was never built. Only the Flutter app
// has a test that drags a row (`chat_screen_test`), so the other two need the gate.
check(`${imApps}/flare-im-flutter-app/lib/screens/chat_screen/chat_message_list.dart`, [
  /onIntent: _onMessageIntent/, /case FlareMessageIntentAction\.swipeReply:\s*case FlareMessageIntentAction\.reply:\s*_replyToMessage\(message\)/,
], /$^/);
for (const [app, file, wired] of [
  ['flare-im-ios-app', 'Sources/FlareIMApp/ChatView.swift', /onSwipeReply:/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/ChatScreen.kt', /onSwipeReply =/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}

// R7-B1: when to tell a conversation "I am typing". Five apps had written it and written it
// differently — the pause that ends typing was 3000, 2800, 1500, 1500 and, on iOS, never; two
// re-reported on every keystroke and two never refreshed the report at all, so a message longer
// than the peer's belief stopped showing as typing while it was still being typed. The rule is the
// kit's now (`FlareTypingSignal`, `spec/typing-vectors.json`); an app that grows a sixth timer
// passes every other gate, because a typing indicator that is wrong is not a typing indicator that
// is missing.
for (const [app, file, wired, forbidden] of [
  ['flare-im-web-app', 'src/features/chat-composer/useChatComposerViewModel.ts', /new FlareTypingSignal\(/, /TYPING_IDLE_MS|TYPING_IDLE_STOP_MS/],
  ['flare-im-flutter-app', 'lib/screens/chat_screen.dart', /FlareTypingSignal\(\)/, /_reportedTyping/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Chat/ChatViewModel.swift', /FlareTypingSignal\(\)/, /$^/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/features/chat/ComposerViewModel.kt', /FlareTypingSignal\(\)/, /class TypingReporter/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], forbidden);
}

// R7-B2: who is typing, the receiving half. Two apps had it, with two different expiries (6000 and
// 5000 ms) and two different sets of facts — the Tauri one only ever heard "someone started", so a
// server listing of who is typing did nothing — and three apps had never subscribed at all: they
// reported their own typing and could not see anyone else's. The rule is the kit's now
// (`FlareTypingRoster`), and an app that grows its own expiry timer passes every other gate.
for (const [app, file, wired, forbidden] of [
  ['flare-im-web-app', 'src/features/typing/useTypingViewModel.ts', /new FlareTypingRoster\(/, /TYPING_TTL_MS|function reduceTyping/],
  ['flare-im-flutter-app', 'lib/features/conversations/conversation_signals.dart', /FlareTypingRoster\(/, /$^/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Presence/PresenceViewModel.swift', /FlareTypingRoster\(/, /$^/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/features/presence/PresenceViewModel.kt', /FlareTypingRoster\(/, /$^/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], forbidden);
}

// Reload Web conversations only for events that can change a row. Typing and presence update their own stores.
check(`${imApps}/flare-im-web-app/src/features/connection/useConnectionViewModel.ts`, [
  /if \(LIST_CHANNELS\.has\(channel\)\) return true/,
  /if \(movesConversationRow\(channel, event\.payload\)\) scheduleReload\(0, false\)/,
], /const LIST_CHANNELS = new Set\(\[[^\]]*"im:\/\/(?:typing|message_typing_aggregate|presence_changed)"/);
// Native apps keep ephemeral events on their signal paths too.
for (const [app, file, wired] of [
  // These two subscribe to typed events only, so the guard is that typing goes to the roster and nowhere else.
  ['flare-im-flutter-app', 'lib/features/conversations/conversation_signals.dart', /events\.onInputStatusChanged\(_typing\)/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/App/FlareSession.swift', /listen\(events\.onInputStatusChanged\) \{ \$0\.presence\.applyTyping\(\$1\) \}/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/FlareSession.kt', /isEphemeralEvent\(/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}

// R7-B3: presence. Three apps never showed it at all — the Flutter app had no presence code of any
// kind, the iOS app only ever passed `showPresence: false`, and the Android app had the facade and
// never called it. The kit has drawn the dot on four platforms for rounds; nothing fed it.
for (const [app, file, wired] of [
  ['flare-im-web-app', 'src/features/presence/usePresenceViewModel.ts', /refreshPresenceFor\(/],
  ['flare-im-flutter-app', 'lib/features/conversations/conversations_view_model.dart', /presence\.batchGetUserPresence\(/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Presence/PresenceViewModel.swift', /presence\.batchGetUserPresence\(/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/features/presence/PresenceViewModel.kt', /sdk\.presence\.batchGet\(/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}

// And the conversation rows that must carry it. A presence nobody could look up must stay absent, so
// each of these feeds the row only when it knows: the kit draws no dot for an absent presence, which is
// what "unknown" looks like. Reading a failed lookup as 离线 puts a false state in front of a reader.
for (const [app, file, wired] of [
  ['flare-im-web-app', 'src/features/conversations/useConversationsViewModel.ts', /presenceByUser\.get\(/],
  ['flare-im-flutter-app', 'lib/screens/base_shell.dart', /presence: c\.isGroup \? null : _signals\.presenceOf\(/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/ConversationsView.swift', /presence: presence\.presenceFor\(/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/ConversationsScreen.kt', /session\.presenceViewModel\.presenceFor\(/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}

// R7-B4: drafts. "Draft" meant four different lifetimes: the web app wrote to the core (so it roamed),
// the Tauri app to localStorage (so it survived a restart on that machine), the Android app to a map in
// memory (so it survived switching conversations), and the Flutter and iOS apps did not save at all.
// The rule is the kit's now (`FlareDraftAutosave`) and the store is the core for all five.
for (const [app, file, wired, forbidden] of [
  ['flare-im-web-app', 'src/features/chat-composer/useChatComposerViewModel.ts', /new FlareDraftAutosave\(/, /DRAFT_SAVE_DELAY_MS/],
  ['flare-im-flutter-app', 'lib/features/conversations/conversation_signals.dart', /FlareDraftAutosave\(\)/, /$^/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Conversations/ConversationsViewModel.swift', /FlareDraftAutosave\(\)/, /$^/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/features/chat/ComposerViewModel.kt', /FlareDraftAutosave\(\)/, /$^/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], forbidden);
}

// And the write that makes a draft roam. Without it a draft is a note to this device, which is what four
// of the five were: the core op has existed since the beginning and only the web app ever called it.
for (const [app, file, wired] of [
  ['flare-im-web-app', 'src/im/sdk.ts', /conversations\.updateConversationDraft\(/],
  ['flare-im-flutter-app', 'lib/sdk/base_im_client.dart', /conversations\.updateDraft\(/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Conversations/ConversationsViewModel.swift', /conversationsApi\.updateConversationDraft\(/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/features/chat/ComposerViewModel.kt', /sdk\.conversations\.updateDraft\(/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}

// R8-B2: what a client owes the server when the connection comes back. A gap is not a pause — a belief
// formed before it may be stale, a presence stream dies with the socket that carried it, and a change
// that happened during the gap was never delivered — and all five apps were treating it as one: they
// subscribed and read when the list loaded and when a chat opened, and a reconnect is neither.
for (const [app, file, wired] of [
  ['flare-im-web-app', 'src/features/connection/useConnectionViewModel.ts', /new FlareConnectionRefresh\(/],
  ['flare-im-flutter-app', 'lib/screens/base_shell.dart', /FlareConnectionRefresh\(\)/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/App/FlareSession.swift', /FlareConnectionRefresh\(\)/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/features/presence/PresenceViewModel.kt', /FlareConnectionRefresh\(\)/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}

// The screens that must hand the person's own edits to that rule. `onUserInput` (Vue `user-input`)
// is the kit's "the person typed" seam: a host that drives typing from the controlled value instead
// reports its own housekeeping — restoring a failed send's text into the composer, for one — as
// someone typing.
for (const [app, file, wired] of [
  ['flare-im-web-app', 'src/components/ChatArea.vue', /@user-input="onUserInput"/],
  ['flare-im-flutter-app', 'lib/screens/chat_screen.dart', /onTyping: _onTyping/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/Features/Chat/ChatView+Composer.swift', /onUserInput: \{/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/ChatScreen.kt', /onUserInput = \{/],
]) {
  check(`${imApps}/${app}/${file}`, [wired], /$^/);
}

// R9 (FR-095): the shell measures its own box, keeps every tab it has shown, and decides when the phone navigation
// steps aside. All five apps had been doing one or more of the three themselves — a window listener, a
// GeometryReader, a LayoutBuilder or a BoxWithConstraints to resolve the mode; a KeepAlive or an opacity ZStack to
// keep tabs; a boolean formula, or a "secondary page" flag threaded up from every tab, to hide the bottom
// navigation — and each of those still compiles beside the kit's own answer.
const shellWork = /resolveApplicationResponsiveMode\s*\(|flareApplicationResponsiveModeForWidth\s*\(|useResponsiveMode\s*\(|hideMobileNavigation|<KeepAlive|IndexedStack\s*\(|tabRoot\s*\(|\bimmersive\b|emit\(\s*["']secondary["']/;
for (const [app, file, wired] of [
  ['flare-im-web-app', 'src/views/MainView.vue', /#destination="\{ id, active \}"/],
  ['flare-im-web-app', 'src/components/ContactsTab.vue', /<FlareScreen/],
  ['flare-im-web-app', 'src/components/MomentsTab.vue', /<FlareScreen/],
  ['flare-im-web-app', 'src/components/MeTab.vue', /<FlareScreen/],
  ['flare-im-flutter-app', 'lib/screens/base_shell.dart', /destinationBuilder: _destination/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/MainShell.swift', /IMAppKitView\(groups: groups, activeID: [^\n]+\n?\s*onNavigate:/],
  ['flare-im-ios-app', 'Sources/FlareIMApp/ConversationsView.swift', /\.flareDestinationDepth\(!path\.isEmpty\)/],
  ['flare-im-android-app', 'app/src/main/kotlin/com/flare/im/app/FlareIMApp.kt', /onNavigate = \{ tab = it \},\s*\) \{ id ->/],
]) {
  // A tab may cache its own pushed sub-pages (DM-02.6: each contacts sub-list keeps its query and scroll);
  // keeping the tabs themselves is the shell's, so <KeepAlive> stays forbidden outside the tab files.
  check(`${imApps}/${app}/${file}`, [wired], /Tab\.vue$/.test(file) ? new RegExp(shellWork.source.replace('|<KeepAlive', '')) : shellWork);
}

for (const path of [
  `${imApps}/flare-im-web-app/src/host/responsive.ts`,
  // The Tauri app's own page tree, replaced by the web app's pages.
  `${imApps}/flare-im-tauri-app/src/components`,
  `${imApps}/flare-im-tauri-app/src/views`,
  `${imApps}/flare-im-tauri-app/src/utils/responsiveMode.ts`,
  `${imApps}/flare-im-android-app/app/src/main/kotlin/com/flare/im/app/UiHelpers.kt`,
  // 应用自带的嵌套导航抽屉已由 kit 的 FlareDrawer.show / showAdaptive 取代。
  `${imApps}/flare-im-flutter-app/lib/host/detail_drawer.dart`,
]) {
  if (existsSync(resolve(root, path))) { console.error(`FAIL obsolete local UI: ${path}`); failures++; }
}
if (failures) process.exitCode = 1;
else console.log(`ui reuse passed: ${checked} migrated app surfaces compose kit components`);
