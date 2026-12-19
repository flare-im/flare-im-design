# Cross-platform Component Contract

`spec/components.json` owns two complementary contracts:

- `components`: executable public signatures, states, events, platform symbols, and accessibility metadata.
- `componentContracts`: visual, behavior, state, accessibility, content, responsive, focus, keyboard, and platform-difference policy for the priority General and IM vocabulary.

An alias is intentional vocabulary convergence, not a duplicate implementation. Examples include `Search -> SearchBar`, `ConversationItem -> ConversationRow`, `ReplyPreview -> ComposerReplyStrip`, and `Reaction -> ReactionSummary`. A planned entry documents the target contract but is not counted as a shipped component.

## Rules

Parity means a user sees and operates the same UI on every platform: the same structure, order, copy, icons, token values, states and interactions. Behavior uses controlled values and intent callbacks; protocol, persistence, upload, and routing stay in Core or the host. Loading must preserve geometry. Disabled controls suppress intent. Error and empty states remain distinct. Long text and large text reflow without overlap.

Every interactive component exposes a role, accessible name, state/value, visible focus, keyboard path, 48 logical-pixel minimum target where applicable, and reduced-motion behavior.

The kit draws dialogs, drawers, bottom sheets, menus, context menus, navigation bars, date and time pickers and refresh indicators on every platform. Platforms differ only where the operating system draws the surface or lacks the capability:

- system permission prompts and the system photo, file, camera and save-location pickers; the kit draws the explanation shown before a permission prompt, and cancelling a picker lands in the same place everywhere;
- handing content to another app through the system share surface (iOS share sheet, Android share intent, browser `navigator.share`); the entry and copy are the same, and where the platform cannot share the app saves instead and says so in the same words;
- the keyboard, input method, selection handles and system edit menu;
- status bars, safe areas, window chrome and launch frames;
- system notifications and app icon badges;
- how back is triggered (edge swipe, back key, browser back, Escape), not where it lands;
- system fonts, scroll physics and system accessibility services such as VoiceOver, TalkBack and font scaling;
- a capability the platform does not have, which shows the same unavailable message everywhere.

`platformDifferences` records how each platform implements a contract today. A difference outside the list above is a defect to fix, not a policy. When the kits disagree, the Flutter kit as used by the Flutter reference app decides, and the decision is recorded in a shared vector or in `spec/cross-platform-visual-contract.json`.

Flutter and Vue test [phone send behavior](composer-cross-platform-composition.md#sending-on-phones) against [composer-send-vectors.json](../spec/composer-send-vectors.json). The SwiftUI and Compose kits do not yet run these cases.

## Image copy in Vue and Flutter

The message menu, quoted-image thumbnail menu and original viewer use the same target. `CopyImageTarget` (`FlareCopyImageTarget` in Flutter) carries a canonical message ID, the part (`body` or `quote`) and a zero-based index inside that part. A gallery resolves each page from the picture's own message and index. A quote uses the reply carrying the image for copy, and its original-message ID for the one-line locate control. The host supplies the thumbnail projection and omits it when the quoted image can no longer be shown.

`ImageCopySource` / `FlareImageCopySource` resolves timeline row IDs to exact body targets, exposes current availability and accepts a copy intent. `available` allows the action, `preparing` shows it disabled, and `unavailable` omits it. The Vue viewer accepts `copyAction` and emits `copy-image`. The Flutter viewer takes `copyTarget` and `copySource`, with `copyTargetAt` supplying page targets for `presentGallery`. Keep the Flutter source stable while the viewer is open and use its optional `updates` listenable for availability changes. Replacing the source dismisses the timeline gallery. Keyboard copy in the viewer leaves text editing or selection to the platform. Album menus opened without a target keep their ordinary message actions.

For a Core quote envelope, the reply's `currentContent` supplies the body images and their zero-based indices. A separate thumbnail projection supplies the quote target. The menu retains the exact target captured at opening, re-reads its availability at dispatch and retires if that target changes. Pointer menus and the quoted thumbnail follow live availability. A Flutter message sheet closes when its action list changes, so reopening reads the current entries. For the quoted-image viewer, the host passes the same quote target to the Kit viewer's toolbar and keyboard action.

The host owns authorization, media resolution, image conversion, clipboard writing and result feedback. App host wiring and the Kit API ship together.

The completeness gate is `node tooling/check-component-contracts.mjs`. Public signature drift remains independently enforced by `node spec/signature-report.mjs --json`.
