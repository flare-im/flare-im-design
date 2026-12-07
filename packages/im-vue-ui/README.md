# IM Vue UI

The `@flare-im/im-vue-ui/composables` entry exports `createMeMenuState` and `createFlareErrorText` for Web and Tauri hosts. Supply the SDK feature port and platform to the menu holder, and reset it at sign-out to invalidate pending reads. Supply the application translator to the error mapper; UI composition, routing and application copy stay in the host.

`ContactList` writes each contact's `name` (the `DisplayName` the IM SDK gives) with the kit's `flareDisplayNameText` and never shows the friend's user id in its place, so the host provides `@flare-im/design-vue` (the Web and Tauri apps already do).
