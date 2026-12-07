/**
 * 通讯录数据源：缓存首屏（<200ms）→ 后台增量刷新 → 事件流增量更新。
 * 卸载自动退订（有界）。
 */

import { onBeforeUnmount, onMounted, ref, type Ref } from "vue";
import type { EventSubscription } from "@flare-im/core-sdk";
import type { Contact } from "@flare-im/im-typescript-sdk";
import { useFlareSdk } from "./useFlareSdk";

export interface UseContacts {
  contacts: Ref<Contact[]>;
  loading: Ref<boolean>;
  error: Ref<string | null>;
  refresh: () => Promise<void>;
}

function upsertContact(list: Contact[], contact: Contact): Contact[] {
  const idx = list.findIndex((c) => c.friendUserId === contact.friendUserId);
  if (idx >= 0) {
    const copy = list.slice();
    copy[idx] = contact;
    return copy;
  }
  return [...list, contact];
}

export function useContacts(): UseContacts {
  const sdk = useFlareSdk();
  const contacts = ref<Contact[]>([]);
  const loading = ref(true);
  const error = ref<string | null>(null);
  const subs: EventSubscription[] = [];

  async function refresh(): Promise<void> {
    try {
      await sdk.im.relation.refreshContacts();
      contacts.value = await sdk.im.relation.listFriends({});
      error.value = null;
    } catch (e) {
      error.value = String(e);
    }
  }

  onMounted(async () => {
    try {
      // 缓存先出图，网络刷新流式并入（不阻塞首屏）
      contacts.value = await sdk.im.relation.listFriends({});
    } catch (e) {
      error.value = String(e);
    } finally {
      loading.value = false;
    }
    void refresh();
    subs.push(
      sdk.im.on("im.relation.contact_removed", ({ data }) => {
        contacts.value = contacts.value.filter((c) => c.friendUserId !== data.friendUserId);
      }),
      sdk.im.on("im.relation.contact_changed", ({ data }) => {
        contacts.value = upsertContact(contacts.value, data.contact);
      }),
    );
  });

  onBeforeUnmount(() => {
    for (const sub of subs.splice(0)) sub.unsubscribe();
  });

  return { contacts, loading, error, refresh };
}
