import { flareDisplayNameFrom } from "@flare-im/design-vue/contracts";
import { flareDisplayNameText } from "@flare-im/design-vue/utils";
import type { Contact } from "@flare-im/im-typescript-sdk";

/**
 * What a contact row reads: the IM SDK's `contact.name` (the core names the friend by the remark, else the profile
 * name, never by an id) written by the kit's `flareDisplayNameText`. A contact without a name reads as the kit reads an
 * absent name, 「未知用户」; the row never falls back to the friend's user id.
 */
export function contactNameText(contact: Pick<Contact, "name">): string {
  return flareDisplayNameText(flareDisplayNameFrom(contact.name));
}
