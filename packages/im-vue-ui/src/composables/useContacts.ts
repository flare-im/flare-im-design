/**
 * 通讯录数据源：缓存首屏（<200ms）→ 后台增量刷新 → 事件流增量更新。
 * 卸载自动退订（有界）。
 */

import { onBeforeUnmount, onMounted, ref, type Ref } from "vue";
import type {
  BlockEntry,
  Contact,
  Unsubscribe,
} from "@flare-im/im-typescript-sdk";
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

function isContact(payload: Contact | BlockEntry | string): payload is Contact {
  return typeof payload === "object" && "friendUserId" in payload;
}

export function useContacts(): UseContacts {
  const sdk = useFlareSdk();
  const contacts = ref<Contact[]>([]);
  const loading = ref(true);
  const error = ref<string | null>(null);
  let unsubscribe: Unsubscribe | null = null;

  async function refresh(): Promise<void> {
    try {
      contacts.value = await sdk.relation.refreshContacts();
      error.value = null;
    } catch (e) {
      error.value = String(e);
    }
  }

  onMounted(async () => {
    try {
      // 缓存先出图，网络刷新流式并入（不阻塞首屏）
      contacts.value = await sdk.relation.listFriends();
    } catch (e) {
      error.value = String(e);
    } finally {
      loading.value = false;
    }
    void refresh();
    unsubscribe = await sdk.events.onContactChanged((payload, eventType) => {
      if (eventType === "im.relation.contact_removed") {
        const removedId = payload as string;
        contacts.value = contacts.value.filter(
          (c) => c.friendUserId !== removedId,
        );
        return;
      }
      if (isContact(payload)) {
        contacts.value = upsertContact(contacts.value, payload);
      }
    });
  });

  onBeforeUnmount(() => {
    unsubscribe?.();
    unsubscribe = null;
  });

  return { contacts, loading, error, refresh };
}
