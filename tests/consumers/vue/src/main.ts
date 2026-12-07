import { createApp, h } from "vue";
import { FlareButton } from "@flare-im/design-vue";
import "@flare-im/design-vue/style.css";

createApp({ render: () => h(FlareButton, { label: "Consumer ready" }) }).mount("#app");
