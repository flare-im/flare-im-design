import { createApp, h } from "vue";
import { FlareButton } from "@flare-im/design-vue";
createApp({ render: () => h(FlareButton, { label: "B" }) }).mount("#app");
