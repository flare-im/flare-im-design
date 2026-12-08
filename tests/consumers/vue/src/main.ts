import { createApp, h } from "vue";
import { FlareButton } from "@flareim/design-vue";
import "@flareim/design-vue/style.css";

createApp({ render: () => h(FlareButton, { label: "Consumer ready" }) }).mount("#app");
