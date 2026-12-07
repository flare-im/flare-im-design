/**
 * Presentation only. The core SDK resolves declarations, leases, state layers and fallback into a
 * ResolvedPluginView (flare-im-plugin-sdk-protocol ui.rs / blocks.rs / inputs.rs); the kit draws that shape and
 * reads no paths. The pure rules the kit draws from (time and countdown copy, the form's light check and
 * submitted values, issue texts, the fallback name) live here so every kit can test them against
 * spec/plugin-view-vectors.json.
 */

export * from "./plugin-ui-model";
export * from "./plugin-ui-format";
export * from "./plugin-ui-rules";
