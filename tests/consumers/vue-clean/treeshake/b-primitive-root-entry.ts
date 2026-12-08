import { createApp, h } from "vue";
import { FlareButton } from "@flareim/design-vue";
createApp({ render: () => h(FlareButton, { label: "B" }) }).mount("#app");
