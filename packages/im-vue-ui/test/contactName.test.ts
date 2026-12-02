import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import type { Contact, DisplayName } from "@flare-im/im-typescript-sdk";
import { contactNameText } from "../src/components/contactName";

/** The contacts of the business list names vectors (sdk-spec/golden/im-list-names.json). */
const vectors = JSON.parse(
  readFileSync(join(__dirname, "..", "..", "..", "..", "flare-im-sdk", "sdk-spec", "golden", "im-list-names.json"), "utf8"),
) as { contacts: Array<{ id: string; contact: Pick<Contact, "friendUserId" | "remark">; expected: DisplayName }> };

describe("contact rows", () => {
  it("read the name the IM SDK gives, written by the kit", () => {
    expect(vectors.contacts.length).toBeGreaterThanOrEqual(13);
    for (const { id, contact, expected } of vectors.contacts) {
      const text = contactNameText({ ...contact, name: expected });
      expect(text, id).toBe(
        expected.kind === "named" ? expected.text : expected.kind === "unnamed" ? `用户 ${expected.idTail}` : "",
      );
      expect(text, id).not.toBe(contact.friendUserId);
    }
  });

  it("never fall back to the friend's user id or a remark of their own", () => {
    expect(contactNameText({ friendUserId: "u_1234569876", remark: "" } as Contact)).toBe("未知用户");
    expect(contactNameText({ friendUserId: "u_1234569876", remark: "Boss" } as Contact)).toBe("未知用户");
    expect(contactNameText({ name: { kind: "robot" } } as unknown as Contact)).toBe("未知用户");
  });
});
