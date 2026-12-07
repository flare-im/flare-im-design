import { createApp, h } from "vue";
import { FlareButton } from "@flare-im/design-vue/components";
createApp({ render: () => h(FlareButton, { label: "A" }) }).mount("#app");
