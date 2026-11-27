/** 群目录数据源：缓存首屏 + 增量刷新 + 事件流更新；入群申请角标绝对计数。 */

import { onBeforeUnmount, onMounted, ref, type Ref } from "vue";
import type { GroupInfo, Unsubscribe } from "@flare-im/im-typescript-sdk";
import { useFlareSdk } from "./useFlareSdk";

export interface UseGroups {
  groups: Ref<GroupInfo[]>;
  joinRequestBadge: Ref<number>;
  loading: Ref<boolean>;
  error: Ref<string | null>;
  refresh: () => Promise<void>;
}

function upsertGroup(list: GroupInfo[], group: GroupInfo): GroupInfo[] {
  const idx = list.findIndex((g) => g.groupId === group.groupId);
  if (idx >= 0) {
    const current = list[idx];
    // 版本守卫（与 Rust store 同规则）：两个版本都严格更旧的更新丢弃
    if (
      group.memberVersion < current.memberVersion &&
      (group.profileVersion ?? 0) < (current.profileVersion ?? 0)
    ) {
      return list;
    }
    const copy = list.slice();
    copy[idx] = group;
    return copy;
  }
  return [...list, group];
}

export function useGroups(): UseGroups {
  const sdk = useFlareSdk();
  const groups = ref<GroupInfo[]>([]);
  const joinRequestBadge = ref(0);
  const loading = ref(true);
  const error = ref<string | null>(null);
  const subs: Unsubscribe[] = [];

  async function refresh(): Promise<void> {
    try {
      groups.value = await sdk.group.refreshGroups();
      error.value = null;
    } catch (e) {
      error.value = String(e);
    }
  }

  onMounted(async () => {
    try {
      groups.value = await sdk.group.listMyGroups();
    } catch (e) {
      error.value = String(e);
    } finally {
      loading.value = false;
    }
    void refresh();
    subs.push(
      await sdk.events.onGroupChanged((payload, eventType) => {
        if (
          eventType === "im.group.removed" &&
          typeof payload === "string"
        ) {
          groups.value = groups.value.filter((g) => g.groupId !== payload);
          return;
        }
        if (typeof payload === "object") {
          groups.value = upsertGroup(groups.value, payload);
        }
      }),
    );
    subs.push(
      await sdk.events.onBadgeChanged((badge) => {
        if (badge.key === "group.join_request") {
          joinRequestBadge.value = badge.count;
        }
      }),
    );
  });

  onBeforeUnmount(() => {
    for (const off of subs.splice(0)) off();
  });

  return { groups, joinRequestBadge, loading, error, refresh };
}
