# flare-im-ui-compose

Native Jetpack Compose implementation of the Flare IM component contract. Composables receive host-owned presentation state and emit callbacks. The package owns no session, transport, persistence, navigation, or business authorization.

`IMAppKit` is the public adaptive application shell. Its primary pane is
optional for full-width workspaces, and `hideMobileNavigation` removes the
bottom bar while a phone-sized conversation route is open.

- Maven coordinates: `com.flare.im:im-ui-compose:1.0.0`
- Namespace: `com.flare.im.ui`
- Minimum Android SDK: 26
- Compile SDK: 35
- JDK: 17

## Install

For repository development, include the self-contained package:

```kotlin
include(":im-ui-compose")
project(":im-ui-compose").projectDir = file("vendor/flare-im-design/packages/android-im-ui")
```

Published Maven metadata carries Compose dependencies. For a raw AAR workflow, follow [`../../docs/MANUAL-INSTALL-ANDROID-IOS.md`](../../docs/MANUAL-INSTALL-ANDROID-IOS.md).

```kotlin
import com.flare.im.ui.*
```

## Components

The package implements the General UI, IM UI, form, layout, media, contacts, call, profile, and pattern symbols declared in [`../../spec/components.json`](../../spec/components.json). The generated cross-platform symbol index is [`../../spec/public-export-map.json`](../../spec/public-export-map.json).

## Usage

```kotlin
FlareThemeProvider(brand = FlareBrandTheme.Ocean) {
    Column {
        MessageList(
            modifier = Modifier.weight(1f),
            messages = timeline,
            currentUserId = currentUserId,
            onMessageLongPress = ::openMessageActions,
        )
        Composer(onSend = ::sendText)
    }
}
```

On tablets and wider windows, `Composer` measures the native editor's single-line text and the
visible buttons. When they no longer fit, the same editor uses the whole first row. The emoji
and action panels open above their buttons. Escape and outside taps return focus to the opener.
Arrow keys move among enabled actions and Enter chooses the focused action.

Feed controlled edits back into `value` immediately, including whitespace. Persist drafts separately.
Bind the current application's and user's history with `emojiRecents = FlareEmojiRecents(keys, onUse)`.
In `onUse`, store `flareRecordEmojiUse(previousKeys, key)`. The panel snapshots those keys when opened and
uses `flareVisibleRecentEmoji` to hide unavailable resources. A standalone `FlareEmojiStickerPicker`
expects its host to supply this opening snapshot. A null `onSendSticker` disables sticker sends.

Pass the same `FlareMessageListState` to `MessageList(state = …)` and `Composer(messageListState = …)`.
This coordinates the timeline's `VoicePlayer` with recording and preview playback. A listener can
seek within the waveform and cycle through 1×, 1.5× and 2×. The composer confirms discard inline,
prompts for a longer recording when needed and submits once at the capture limit through `onVoiceSend`.
A blocked or failed submission leaves the clip paused. Standalone `InlineVoiceComposer` callers opt
into automatic submission with `autoSendAtLimit`.

`MessageList` opens a photo at its original album index. The gallery shows the sender and
time from each message and lets people choose a thumbnail below the picture. Left and Right
page through the gallery. While zoomed, dragging pans the picture. Escape closes the viewer.
Hosts composing `ImagePreview`
directly can place controls outside the zoom surface in its optional `footer` slot.

`FlareMessageMediaSaves` shares save state between the message, its menu and the open viewer.
The host does I/O through `FlareMessageMediaSaveHost`. Return false from `reveal` when the file
has moved. Throw from `save` if the download fails. Each state offers its own inline retry.

```kotlin
val saves = rememberFlareMessageMediaSaves(timeline, mediaHost)
MessageList(
    messages = timeline,
    currentUserId = currentUserId,
    mediaDownloadStates = saves.states(timeline),
    onMediaDownload = saves::download,
    onMediaReveal = saves::reveal,
)
```

Both `onMessageLongPress` and `messageMenu` expose `imageIndex` through `FlareMessageMenuScope`.
Pass the index and `compact = flareCompactOverlays()` to `messageMenuActions`. Use the selected
picture for `isSaved`, `download` and `reveal`. An album without a specific tile has no Save action.

Pass a custom `FlareColors` value to `FlareThemeProvider(colors = ...)` for semantic overrides. Components do not consume raw palette constants.

`FlareThemeProvider` also supplies the corresponding Material color scheme and
token-based typography. Page composition can read `MaterialTheme.typography`
without maintaining another app type scale. Pass the matching `dark` value for
custom color sets; the provider remains the theme owner.

## Locale

Times, date pills and file sizes the kit formats follow the kit's locale, never the device's. Provide the locale of
the app's language next to its strings:

```kotlin
CompositionLocalProvider(
    LocalFlareStrings provides flareStringsEnglish(),
    LocalFlareLocale provides Locale.forLanguageTag("en-US"),
) { App() }
```

Without `LocalFlareLocale` the kit reads the app configuration's locale (the per-app language when one is set).

## Startup and the first conversation list

Use `@color/flare_bg_primary` for the launch window. The library builds its day and night values from
`colors.bg.primary` and `dark.colors.bg.primary`. Android owns the splash icon and exit transition.

Pass the host's `FlareRestoreState` and elapsed milliseconds to `flareResolveRestoreScreen`.
Only `Restoring` uses `FLARE_RESTORE_SLOW_AFTER_MS`. Draw `RestoreProgress(product, status)` while waiting.
For a terminal error, compose `FlareScreen` and `EmptyState(focusTitle = true, actions = …)`.
The host owns retry and sign-in. Return to the destination as soon as the account is ready.

`ConversationListContainer` accepts an `empty` slot for filtered results and confirmed empty accounts.
Set `focusErrorTitle` only for the active list. A failed refresh with trusted rows uses `stale = true`.
Loading uses static conversation placeholders excluded from accessibility.

## Sheets, choices and refresh

`BottomSheet` uses the same handle, top corners and maximum height for regular and message sheets.
`Auto` remains a centered `Modal` on wide layouts. Use `Sheet` to keep a picker at the bottom on a
tablet. Give long content a bounded scrolling child and keep the actions outside that child.
`Select`, `DatePicker` and `TimePicker` handle dismissal and return focus to the field. Choosing a
date or option applies it immediately. Time changes stay in the sheet until confirmation.

Place `ActionMenu` alongside its trigger. Inside the `CallControls` devices slot, pass the groups to
`CallDevicePicker` and call the slot's close callback when the user selects a device. Back and Escape
dismiss the current layer. Use `LocalFlareDialog.current.confirm` inside a `FlareToastHost` for
destructive actions. Cancellation comes first, and pending work disables both actions and dismissal.

For pull refresh, supply `onRefresh` and the current `refreshing` value to `ConversationListContainer`
or `FlarePluginPage`. Keep the scrollable content mounted during the read. The kit requests a refresh
only when the user releases a sufficient pull at the top of the list.

## Message surfaces

A timeline row draws its content on one surface (`FlareMessageSurface`): a bubble, bare media, a card (plugin cards,
red packets, locations, contact and link cards: the component's own shell, no bubble around it) or a centred notice.
Every custom and plugin body is a card by default; register a surface in `FlareContentScope(surfaces = ...)` only for
a new content type.

For contact cards, set `FlareCardContent.kind` or `ContactMessage(kind = …)` to `FlareCardKind.Personal` or
`Group`. A personal card needs a resolved `userId` and a handler to show its disclosure arrow. Groups only display
their read-only footer. Leave unrelated cards `Generic`. The optional localized `sourceLabel` takes the secondary
line on a message. Use `ContactDetail(contextLines = …)` for profile context without overwriting a signature.

## Ownership

The package owns native rendering, focus, semantics, adaptive composition, and deterministic UI state projection. The host maps authoritative conversation/message data into package models and owns commands, media loading, permissions, and side effects.

## Develop

```bash
./gradlew test lint assembleRelease
```

Generated tokens live in `src/main/kotlin/com/flare/im/ui/FlareTokens.kt`. Edit `../../tokens/tokens.json` or `../../tokens/themes.json` and run the repository generator instead of editing that file.
