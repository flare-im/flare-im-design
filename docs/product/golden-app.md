# Golden Reference Application

The Flutter app is the golden reference. The five reference apps do what `flare-im-flutter-app` does, in the same order and with the same words. The other four apps match it, and so does this kit.

## Decision

| Role | App | Platform / kit package |
|---|---|---|
| Golden reference | `flare-im-examples/apps/flare-im-flutter-app` (XIM) | Flutter on phones and desktop, `flare_im_design`, IM core through the C ABI |
| Same standard | `flare-im-web-app`, `flare-im-tauri-app` (wide layout only; it reuses the Web pages), `flare-im-ios-app` (iPhone; iPad for the wide layout), `flare-im-android-app` | Vue 3 with `@flareim/design-vue`; SwiftUI with `FlareIMUI`; Compose with `com.flare.im.ui` |
| Browser validation host | `flare-im-web-app` | Playwright on an in-memory fixture core (`tests/app-visual`) |

**Same standard** means two things:

- **Same interactions.** A user does the same things the same way in all five apps. Every app column counts toward Result in [the feature matrix](im-feature-matrix.md).
- **Few differences.** Only the system parts in [the cross-platform contract](../cross-platform-component-contract.md) may differ: permission prompts, system pickers, the share sheet, the keyboard and the like.

## Why Flutter

- **It is the product.** XIM is the app that is actually installed and used: an Android release build and the macOS desktop app. Both are built from it, and product decisions are tried there first.
- **One codebase covers phone and desktop.** Both form factors are defined in one place. The other four apps map that behaviour onto their own kit.
- **Web as golden was not chosen.** Web is the easiest app to validate headlessly, but it is not what users run, and its layout decisions did not reach phones first. It keeps that strength as the browser validation host and no longer decides behaviour.

## Rules

1. **Flutter sets business behaviour first.** That covers entries, their order, copy, states and flows. A difference in another app is a defect in that app. When Flutter itself is wrong, fix Flutter first, then the others.
2. **A rule all five apps follow is written once and tested on every kit.** The sources are:
   - interaction and placement vectors in `spec/*-vectors.json` and `spec/interaction-contracts.json`;
   - visual slots in `spec/cross-platform-visual-contract.json`;
   - app copy in `strings/app/common.json`.

   The Flutter implementation is the reference these sources are taken from.
3. **The kit draws the visible UI on every platform.** That includes dialogs, sheets, menus and navigation bars. iOS and Android do not substitute system controls.
4. **The golden app is a consumer.** No kit code checks for it, and no kit API exists only for it.
5. **Generic IM UI does not stay in an app.** When a reference app has it, classify it (APP, DESIGN_SYSTEM, SDK, PLATFORM). Move kit-shaped UI into the kit and delete the app copy in the same change.

## Validation

| Check | How |
|---|---|
| Golden app | `flutter analyze` and `flutter test` in `flare-im-examples/apps/flare-im-flutter-app` |
| Kit consumers | `node flare-im-design/tooling/check-reference-app-consumers.mjs`, which resolves all five apps against the kit |
| Shared rules | each kit's vector tests: `flutter test`, `npx vitest run`, `swift test`, `./gradlew testDebugUnitTest` |
| Browser pass | `npx playwright test -c tests/app-visual/playwright.config.ts` in `flare-im-web-app`: widths 320 to 1440, light and dark, on the fixture core |
| Feature matrix | `node flare-im-design/tooling/check-feature-matrix.mjs` |

The fixture runs do not cover device-only behaviour, such as iOS edge-swipe back, the launch first frame and opening a conversation from a system notification. Check those on a device or simulator.
