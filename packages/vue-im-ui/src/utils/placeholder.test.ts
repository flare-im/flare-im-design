import { expect, it } from "vitest";
import { flareForwardPreviewLine } from "./forwardRecord";
import { displayTextFromStoredPreview, getContentDecodedPreview } from "./messagePreview";
import { resolveFlareMessage } from "../shared/i18n/messages";

it.each([
  ["e2e_placeholder", "placeholderEncrypted"], ["e2e_ciphertext", "placeholderEncrypted"],
  ["decrypt_failed", "placeholderDecryptFailed"], ["external", "placeholderExternal"],
  ["imported", "placeholderImported"], ["migration", "placeholderMigration"],
  ["unknown", "placeholderUnrecognizedMessage"], ["fallback", "placeholderUnsupportedMessage"],
])("never reveals sender fallback or forwarded snapshots for %s", (reason, key) => {
  const content = { contentType: "placeholder", reason, fallbackText: "secret" };
  const expected = resolveFlareMessage("en-US", key);
  expect(getContentDecodedPreview(content, "en-US")).toBe(expected);
  expect(flareForwardPreviewLine({ content, plainText: "secret" }, "en-US")).toBe(expected);
});
it("does not infer a placeholder reason from a stored preview token", () => {
  expect(displayTextFromStoredPreview(JSON.stringify({ k: "im.preview.placeholder", a: { t: "secret" } }), "en-US")).toBe("[Placeholder]");
});
