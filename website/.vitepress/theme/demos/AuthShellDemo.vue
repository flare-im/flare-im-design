<script setup>
import { computed, nextTick, ref } from "vue";
import { useRoute } from "vitepress";
import { FlareAuthShell, FlareButton, FlareFormField, FlareInput, FlareStatusBanner } from "@flareim/design-vue/components";
import { flareAppMessagesEnUS, flareAppMessagesZhCN } from "@flareim/design-vue/i18n";
import DemoStage from "./DemoStage.vue";

const route = useRoute();
const en = computed(() => route.path.startsWith("/en"));
const auth = computed(() => (en.value ? flareAppMessagesEnUS : flareAppMessagesZhCN).app.auth);
const form = ref();
const registering = ref(false);
const mode = computed(() => registering.value ? "register" : "login");
const account = ref("");
const nickname = ref("");
const password = ref("");
const confirmation = ref("");
const created = ref(false);
const preview = ref(false);
const range = computed(() => auth.value.password.range.replace("{min}", "6").replace("{max}", "128"));
const ready = computed(() => account.value.trim() && password.value && (!registering.value ||
  (Array.from(password.value).length >= 6 && Array.from(password.value).length <= 128 && password.value === confirmation.value)));

function changeTask() {
  registering.value = !registering.value;
  password.value = confirmation.value = nickname.value = "";
  preview.value = created.value = false;
}
function advance() {
  const fields = Array.from(form.value.querySelectorAll("input"));
  fields[fields.indexOf(document.activeElement) + 1]?.focus();
}
async function submit() {
  if (!ready.value) return;
  if (registering.value) {
    changeTask();
    created.value = true;
    await nextTick();
    form.value.elements.namedItem("password").focus();
    return;
  }
  created.value = false;
  password.value = "";
  preview.value = true;
}
</script>

<template>
  <DemoStage>
    <div class="auth-shell-demo">
      <FlareAuthShell
        :product="auth.brand.product" :headline="auth.brand.headline" :description="auth.brand.description"
        :title="auth.title[mode]" :subtitle="auth.subtitle[mode]" :registering="registering"
      >
        <template #notice>
          <FlareStatusBanner v-if="created" tone="success" icon="success" :text="auth.registerSuccess" />
          <FlareStatusBanner v-if="preview" :text="en ? 'Local preview only. No sign-in request was sent.' : '本地预览，未发起登录请求。'" />
        </template>
        <form ref="form" autocomplete="off" @submit.prevent="submit">
          <FlareFormField :label="auth.account.label" required>
            <FlareInput v-model="account" :placeholder="auth.account.placeholder" enterkeyhint="next" @submit="advance" />
          </FlareFormField>
          <FlareFormField v-if="registering" :label="auth.nickname.label" :optional-label="auth.optional">
            <FlareInput v-model="nickname" :placeholder="auth.nickname.placeholder" enterkeyhint="next" @submit="advance" />
          </FlareFormField>
          <FlareFormField :label="registering ? auth.password.newLabel : auth.password.label" required>
            <FlareInput :key="mode" v-model="password" name="password" autocomplete="off" secure revealable
              :placeholder="registering ? range : auth.passwordPlaceholder" @submit="registering ? advance() : submit()" />
          </FlareFormField>
          <FlareFormField v-if="registering" :label="auth.password.confirmLabel" required>
            <FlareInput v-model="confirmation" secure revealable autocomplete="off" :placeholder="auth.password.confirmPlaceholder" @submit="submit" />
          </FlareFormField>
          <FlareButton type="submit" block :label="auth.submit[mode]" :disabled="!ready" />
        </form>
        <template #footer>
          <span>{{ registering ? auth.haveAccountPrompt : auth.createAccountPrompt }}</span>
          <FlareButton variant="text" :label="registering ? auth.signInNow : auth.createAccount" @click="changeTask" />
        </template>
      </FlareAuthShell>
    </div>
  </DemoStage>
</template>

<style scoped>
.auth-shell-demo { width: 100%; height: 680px; min-width: 0; }
</style>
