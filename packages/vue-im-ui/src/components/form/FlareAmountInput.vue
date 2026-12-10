<script setup lang="ts">
import FlareButton from "../general/FlareButton.vue";
import FlareInput from "../general/FlareInput.vue";

defineProps<{
  currencySymbol: string;
  actionLabel?: string;
  disabled?: boolean;
  actionDisabled?: boolean;
  maxLength?: number;
}>();
const model = defineModel<string>({ default: "" });
const emit = defineEmits<{ action: [] }>();
</script>

<template>
  <FlareInput v-model="model" inputmode="decimal" :show-count="false" tabular :disabled="disabled" :max-length="maxLength">
    <template #prefix>{{ currencySymbol }}</template>
    <template v-if="actionLabel" #action>
      <FlareButton variant="text" appearance="text" wrap :disabled="disabled || actionDisabled" @click="emit('action')">{{ actionLabel }}</FlareButton>
    </template>
  </FlareInput>
</template>
