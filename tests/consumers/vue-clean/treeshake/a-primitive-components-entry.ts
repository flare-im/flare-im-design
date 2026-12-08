import { createApp, h } from "vue";
import { FlareButton } from "@flareim/design-vue/components";
createApp({ render: () => h(FlareButton, { label: "A" }) }).mount("#app");
