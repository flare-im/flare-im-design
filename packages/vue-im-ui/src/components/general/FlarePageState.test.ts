// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { expect, it } from "vitest";
import FlarePageState from "./FlarePageState.vue";

it("renders separate retry and return actions for offline and lost sign-in", async () => {
  const wrapper = mount(FlarePageState, { props: { loading: true, loadingLabel: "Loading" } });
  expect(wrapper.get('[aria-label="Loading"]').attributes("aria-busy")).toBe("true");
  await wrapper.setProps({ loading: false, error: "You’re offline", retryLabel: "Retry" });
  expect(wrapper.get('[role="status"]').text()).toBe("You’re offline");
  expect(wrapper.get("button").text()).toBe("Retry");
  await wrapper.get("button").trigger("click");
  expect(wrapper.emitted("retry")).toHaveLength(1);
  await wrapper.setProps({ error: "Sign in to reopen", retryLabel: undefined, backLabel: "Back" });
  expect(wrapper.get('[role="status"]').text()).toBe("Sign in to reopen");
  expect(wrapper.get("button").text()).toBe("Back");
  await wrapper.get("button").trigger("click");
  expect(wrapper.emitted("back")).toHaveLength(1);
  wrapper.unmount();
});
