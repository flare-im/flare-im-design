// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { expect, it } from "vitest";
import FlareProjectedMessageCard from "./FlareProjectedMessageCard.vue";

it("exposes progress and shows one segment per task participant", () => {
  const card = mount(FlareProjectedMessageCard, {
    props: {
      messageId: "task-1",
      card: {
        kind: "task",
        label: "Task",
        title: "Share notes",
        progress: { completed: 2, total: 3, label: "2 / 3 done" },
      },
    },
  });
  const progress = card.get('[role="progressbar"]');
  expect(progress.attributes("aria-valuenow")).toBe("2");
  expect(progress.findAll("span")).toHaveLength(3);
  expect(card.text()).toContain("2 / 3 done");
  card.unmount();
});
