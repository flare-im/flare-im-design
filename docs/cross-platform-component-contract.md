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

The completeness gate is `node tooling/check-component-contracts.mjs`. Public signature drift remains independently enforced by `node spec/signature-report.mjs --json`.
