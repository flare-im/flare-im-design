/** 群目录数据源：缓存首屏 + 增量刷新 + 事件流更新；入群申请角标绝对计数。 */

import { onBeforeUnmount, onMounted, ref, type Ref } from "vue";
import type { EventSubscription } from "@flare-im/core-sdk";
import type { GroupInfo } from "@flare-im/im-typescript-sdk";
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
  const subs: EventSubscription[] = [];

  async function refresh(): Promise<void> {
    try {
      await sdk.im.group.refreshGroups();
      groups.value = await sdk.im.group.listMyGroups();
      error.value = null;
    } catch (e) {
      error.value = String(e);
    }
  }

  onMounted(async () => {
    try {
      groups.value = await sdk.im.group.listMyGroups();
    } catch (e) {
      error.value = String(e);
    } finally {
      loading.value = false;
    }
    void refresh();
    subs.push(
      sdk.im.on("im.group.removed", ({ data }) => {
        groups.value = groups.value.filter((g) => g.groupId !== data.groupId);
      }),
      sdk.im.on("im.group.changed", ({ data }) => {
        groups.value = upsertGroup(groups.value, data.group);
      }),
      sdk.im.on("im.group.badge_changed", ({ data }) => {
        if (data.key === "group.join_requests_pending") {
          joinRequestBadge.value = data.count;
        }
      }),
    );
  });

  onBeforeUnmount(() => {
    for (const sub of subs.splice(0)) sub.unsubscribe();
  });

  return { groups, joinRequestBadge, loading, error, refresh };
}
