<script setup lang="ts">
import { computed, useId, watch } from "vue";
import {
  NButton,
  NFormItem,
  NInput,
  NInputNumber,
  NSelect,
  NSwitch,
} from "naive-ui";
import {
  schemaFields,
  schemaFieldValue,
  schemaLocalized,
  updateSchemaField,
  type SchemaField,
  type SchemaHint,
  type SchemaLocalized,
  type SchemaPresentation,
} from "./schema-fields";
import FlareAdminEntitySelect from "./FlareAdminEntitySelect.vue";
import FlareFieldHelp from "./FlareFieldHelp.vue";
import {
  schemaFieldPath,
  type SchemaSelection,
  type SchemaSelectionLabels,
} from "./schema-selections";
import {
  flarePluginReferenceParents,
  type FlarePluginReferenceRequest,
} from "../../shared/contracts/plugin-ui";
import { useFlareLocaleOptional } from "../../shared/i18n/useFlareI18n";
const props = defineProps<{
  selections?: Record<string, SchemaSelection>;
  selectionLabels?: SchemaSelectionLabels;
  path?: string;
  schema: Record<string, unknown>;
  modelValue: Record<string, unknown>;
  disabled?: boolean;
  uiHints?: Record<string, SchemaHint>;
  presentation?: Record<string, SchemaPresentation>;
  /** Headings by group key: already in the reader's language, or by locale as a manifest declares them. */
  groupLabels?: Record<string, string | SchemaLocalized>;
  /** The language of the manifest's texts; the kit's when absent. */
  locale?: string;
  resetLabel?: string;
  /** Two columns only when the form itself has enough room; defaults to one. */
  columns?: 1 | 2;
  /** Bounded nested object / object-array editing over a local schema. */
  depth?: number;
  addLabel?: string;
  removeLabel?: string;
  /** Keep short hints inline and move long schema descriptions into an accessible help popover. */
  descriptionMode?: "inline" | "compact";
  /** Accessible prefix for the per-field help button in compact description mode. */
  helpLabel?: string;
  /** Optional heading for the leading ungrouped scalar card when a compact form has multiple sections. */
  defaultGroupLabel?: string;
}>();
const emit = defineEmits<{
  "update:modelValue": [value: Record<string, unknown>];
  "selection-search": [path: string, search: string];
  "selection-more": [path: string];
  "selection-retry": [path: string];
  /** A reference request or selected-value update; hosts may retain the same directory's options. */
  "reference-load": [request: FlarePluginReferenceRequest];
}>();
const fieldPrefix = useId();
const kitLocale = useFlareLocaleOptional();
const textLocale = computed(() => props.locale ?? kitLocale.value);
const fields = computed(() =>
  schemaFields(
    props.schema,
    props.uiHints,
    props.presentation,
    textLocale.value,
  ),
);
const groupHeading = (group: string) => {
  const label = props.groupLabels?.[group];
  return (
    (typeof label === "string"
      ? label
      : schemaLocalized(label, textLocale.value)) ?? group
  );
};
const groups = computed(() => [
  ...new Set(fields.value.map((field) => field.group ?? "")),
]);
const isCompositeField = (field: SchemaField) =>
  Boolean(field.childSchema || field.itemSchema);
const isRootCompact = computed(
  () => props.descriptionMode === "compact" && (props.depth ?? 0) === 0,
);
type FormSection = {
  key: string;
  heading?: string;
  compositeField?: SchemaField;
  fields: SchemaField[];
};
const sections = computed<FormSection[]>(() => {
  if (!isRootCompact.value) {
    return groups.value.map((group) => ({
      key: group || "__default",
      heading: group ? groupHeading(group) : undefined,
      fields: fields.value.filter((item) => (item.group ?? "") === group),
    }));
  }
  const result: FormSection[] = [];
  let scalarRunIndex = 0;
  for (const group of groups.value) {
    const groupFields = fields.value.filter(
      (item) => (item.group ?? "") === group,
    );
    if (group) {
      result.push({
        key: `group:${group}`,
        heading: groupHeading(group),
        fields: groupFields,
      });
      continue;
    }
    let buffer: SchemaField[] = [];
    const flushBuffer = () => {
      if (!buffer.length) return;
      result.push({
        key: `scalars:${scalarRunIndex}`,
        heading:
          scalarRunIndex === 0 && props.defaultGroupLabel
            ? props.defaultGroupLabel
            : undefined,
        fields: buffer,
      });
      scalarRunIndex += 1;
      buffer = [];
    };
    for (const field of groupFields) {
      if (isCompositeField(field)) {
        flushBuffer();
        result.push({
          key: `composite:${field.id}`,
          compositeField: field,
          fields: [field],
        });
      } else {
        buffer.push(field);
      }
    }
    flushBuffer();
  }
  // If the whole form is a single ungrouped scalar block, omit the synthetic default heading.
  if (result.length === 1 && result[0].key === "scalars:0") {
    result[0] = { ...result[0], heading: undefined };
  }
  return result;
});
const value = (field: SchemaField) => schemaFieldValue(props.modelValue, field);
// JSON Schema string lengths count Unicode scalar values, not UTF-16 code units.
const countCharacters = (text: string) => Array.from(text).length;
const COMPACT_INLINE_LIMIT = 24;
function isLongDescription(text: string): boolean {
  const trimmed = text.trim();
  return (
    trimmed.includes("\n") ||
    countCharacters(trimmed) > COMPACT_INLINE_LIMIT ||
    /[。！？.!?]\s*\S/.test(trimmed)
  );
}
function inlineDescription(field: SchemaField): string | undefined {
  const text = field.description?.trim();
  if (!text) return undefined;
  if (props.descriptionMode === "compact" && isLongDescription(text))
    return undefined;
  return field.description;
}
function popoverDescription(field: SchemaField): string | undefined {
  const text = field.description?.trim();
  if (!text || props.descriptionMode !== "compact") return undefined;
  return isLongDescription(text) ? field.description : undefined;
}
function fieldHelpLabel(field: SchemaField): string {
  return `${props.helpLabel ?? "Help"}: ${field.title}`;
}
const options = (field: SchemaField) =>
  (field.options ?? []).map((option) => ({
    label:
      props.presentation?.[field.id]?.options?.[option] ??
      field.optionLabels?.[option] ??
      option,
    value: option,
  }));
function set(field: SchemaField, next: unknown) {
  if (!props.disabled)
    emit("update:modelValue", updateSchemaField(props.modelValue, field, next));
}
const path = (field: SchemaField) =>
  schemaFieldPath(props.path ?? "", field.id);
// A reference field is closed until the host answers and the properties beside it hold its parents.
const CLOSED: SchemaSelection = { options: [], disabled: true };
const referenceParents = (field: SchemaField) =>
  field.reference
    ? flarePluginReferenceParents(field.reference, (id) => props.modelValue[id])
    : null;
const selection = (field: SchemaField) => {
  const state = props.selections?.[path(field)];
  if (!field.reference) return state;
  return referenceParents(field) ? (state ?? CLOSED) : CLOSED;
};
const childHints = (field: SchemaField) =>
  field.childHints ? { ...props.uiHints, ...field.childHints } : props.uiHints;
const referenceRequests = computed<FlarePluginReferenceRequest[]>(() =>
  fields.value.flatMap((field) => {
    const parents = referenceParents(field);
    if (!field.reference || !parents) return [];
    const current = value(field);
    return [
      {
        id: path(field),
        reference: field.reference,
        parents,
        selected: typeof current === "string" && current ? current : undefined,
      },
    ];
  }),
);
const askedFor = new Map<string, string>();
// Keep the host's selected value current for search/hydration; it decides when options need a read.
watch(
  referenceRequests,
  (requests) => {
    for (const request of requests) {
      const key = JSON.stringify([
        request.reference,
        request.parents,
        request.selected,
      ]);
      if (askedFor.get(request.id) === key) continue;
      askedFor.set(request.id, key);
      emit("reference-load", request);
    }
  },
  { immediate: true },
);
function selectionOptions(field: SchemaField) {
  const state = selection(field)!;
  const list = [...state.options];
  if (state.emptyOptionLabel && !field.required)
    list.unshift({ value: "", label: state.emptyOptionLabel });
  const current = value(field);
  if (
    typeof current === "string" &&
    current &&
    !list.some((o) => o.value === current)
  )
    list.unshift({
      value: current,
      // Unavailable only once a read has answered without it; loading or failed, that is not known.
      label:
        state.loading || state.error
          ? ((state.loading ? props.selectionLabels?.loading : undefined) ??
            props.selectionLabels?.placeholder ??
            field.title)
          : (props.selectionLabels?.unavailable ?? "Unavailable selection"),
      disabled: true,
    });
  return list;
}
function select(field: SchemaField, next: string) {
  const state = selection(field);
  if (!state || state.loading || state.error || state.disabled) return;
  if (next === "" && !field.required) set(field, undefined);
  else if (state.options.some((o) => o.value === next && !o.disabled))
    set(field, next);
}
function canResetField(field: SchemaField): boolean {
  return Boolean(
    props.resetLabel &&
      !field.required &&
      !selection(field)?.emptyOptionLabel &&
      Object.hasOwn(props.modelValue, field.id),
  );
}
const rows = (field: SchemaField) =>
  Array.isArray(value(field))
    ? (value(field) as Record<string, unknown>[]).slice(0, 32)
    : [];
function add(field: SchemaField) {
  set(field, [...rows(field), {}]);
}
function changeRow(
  field: SchemaField,
  index: number,
  row: Record<string, unknown>,
) {
  set(
    field,
    rows(field).map((v, i) => (i === index ? row : v)),
  );
}
function removeRow(field: SchemaField, index: number) {
  set(
    field,
    rows(field).filter((_, i) => i !== index),
  );
}
</script>
<template>
  <div
    class="flare-schema-form"
    :class="{
      'flare-schema-form--adaptive': columns === 2,
      'flare-schema-form--compact': descriptionMode === 'compact',
      'flare-schema-form--nested': (depth ?? 0) > 0,
    }"
  >
    <section
      v-for="section in sections"
      :key="section.key"
      class="flare-schema-form-group"
      :class="{
        'flare-schema-form-group--card': isRootCompact,
        'flare-schema-form-group--composite': Boolean(section.compositeField),
      }"
    >
      <div
        v-if="section.compositeField"
        class="flare-schema-form-group__header"
      >
        <h3 class="flare-schema-form-heading">
          {{ section.compositeField.title
          }}<span
            v-if="section.compositeField.required"
            class="flare-schema-form-req"
            aria-hidden="true"
            >&nbsp;*</span
          >
        </h3>
        <FlareFieldHelp
          v-if="popoverDescription(section.compositeField)"
          :label="fieldHelpLabel(section.compositeField)"
          :text="popoverDescription(section.compositeField)!"
        />
        <NButton
          v-if="canResetField(section.compositeField)"
          class="flare-schema-form-reset"
          text
          size="tiny"
          :disabled="disabled"
          :aria-label="`${resetLabel}: ${section.compositeField.title}`"
          @click="set(section.compositeField, undefined)"
          >{{ resetLabel }}</NButton
        >
      </div>
      <div
        v-else-if="section.heading"
        class="flare-schema-form-group__header"
      >
        <h3 class="flare-schema-form-heading">
          {{ section.heading }}
        </h3>
      </div>
      <div class="flare-schema-form-fields">
        <NFormItem
          v-for="field in section.fields"
          :key="field.id"
          :class="{
            'flare-schema-form-field--wide':
              !!field.childSchema || !!field.itemSchema,
          }"
          :show-label="descriptionMode !== 'compact'"
          :label="field.title"
          :label-for="`${fieldPrefix}-${field.id}`"
          :required="field.required"
          :show-feedback="
            descriptionMode === 'compact'
              ? Boolean(inlineDescription(field))
              : undefined
          "
          :feedback="inlineDescription(field)"
        >
          <div class="flare-schema-form-control">
            <div
              v-if="
                descriptionMode === 'compact' &&
                section.compositeField?.id !== field.id
              "
              class="flare-schema-form-header"
            >
              <label
                class="flare-schema-form-label"
                :for="`${fieldPrefix}-${field.id}`"
              >
                {{ field.title
                }}<span
                  v-if="field.required"
                  class="flare-schema-form-req"
                  aria-hidden="true"
                  >&nbsp;*</span
                >
              </label>
              <FlareFieldHelp
                v-if="popoverDescription(field)"
                :label="fieldHelpLabel(field)"
                :text="popoverDescription(field)!"
              />
              <NButton
                v-if="canResetField(field)"
                class="flare-schema-form-reset"
                text
                size="tiny"
                :disabled="disabled"
                :aria-label="`${resetLabel}: ${field.title}`"
                @click="set(field, undefined)"
                >{{ resetLabel }}</NButton
              >
            </div>
            <FlareSchemaForm
              v-if="field.childSchema && (depth ?? 0) < 4"
              :schema="field.childSchema"
              :model-value="(value(field) ?? {}) as Record<string, unknown>"
              :path="path(field)"
              :selections="selections"
              :selection-labels="selectionLabels"
              :ui-hints="childHints(field)"
              :group-labels="groupLabels"
              :locale="locale"
              @selection-search="(p, q) => emit('selection-search', p, q)"
              @selection-more="emit('selection-more', $event)"
              @selection-retry="emit('selection-retry', $event)"
              @reference-load="emit('reference-load', $event)"
              :columns="columns"
              :depth="(depth ?? 0) + 1"
              :disabled="disabled"
              :presentation="presentation"
              :add-label="addLabel"
              :remove-label="removeLabel"
              :reset-label="resetLabel"
              :description-mode="descriptionMode"
              :help-label="helpLabel"
              @update:model-value="set(field, $event)"
            />
            <div
              v-else-if="field.itemSchema && (depth ?? 0) < 4"
              class="flare-schema-form-array"
            >
              <div
                v-for="(row, index) in rows(field)"
                :key="index"
                class="flare-schema-form-array-item"
              >
                <div
                  v-if="descriptionMode === 'compact'"
                  class="flare-schema-form-array-item__head"
                >
                  <span class="flare-schema-form-array-item__index"
                    >#{{ index + 1 }}</span
                  >
                  <NButton
                    size="tiny"
                    quaternary
                    type="error"
                    :disabled="
                      disabled || rows(field).length <= (field.minItems ?? 0)
                    "
                    @click="removeRow(field, index)"
                    >{{ removeLabel ?? "−" }}</NButton
                  >
                </div>
                <FlareSchemaForm
                  :schema="field.itemSchema"
                  :model-value="row"
                  :columns="columns"
                  :depth="(depth ?? 0) + 1"
                  :disabled="disabled"
                  :presentation="presentation"
                  :reset-label="resetLabel"
                  :add-label="addLabel"
                  :remove-label="removeLabel"
                  :description-mode="descriptionMode"
                  :help-label="helpLabel"
                  :path="schemaFieldPath(path(field), index)"
                  :selections="selections"
                  :selection-labels="selectionLabels"
                  :ui-hints="childHints(field)"
                  :group-labels="groupLabels"
                  :locale="locale"
                  @selection-search="(p, q) => emit('selection-search', p, q)"
                  @selection-more="emit('selection-more', $event)"
                  @selection-retry="emit('selection-retry', $event)"
                  @reference-load="emit('reference-load', $event)"
                  @update:model-value="changeRow(field, index, $event)"
                />
                <NButton
                  v-if="descriptionMode !== 'compact'"
                  :disabled="
                    disabled || rows(field).length <= (field.minItems ?? 0)
                  "
                  @click="removeRow(field, index)"
                  >{{ removeLabel ?? "−" }} {{ index + 1 }}</NButton
                >
              </div>
              <div class="flare-schema-form-array__actions">
                <NButton
                  :size="descriptionMode === 'compact' ? 'small' : undefined"
                  :dashed="descriptionMode === 'compact'"
                  :disabled="
                    disabled || rows(field).length >= (field.maxItems ?? 32)
                  "
                  @click="add(field)"
                  >{{ addLabel ?? "+" }}</NButton
                >
              </div>
            </div>
            <FlareAdminEntitySelect
              v-else-if="selection(field)"
              :label="field.title"
              :clearable="!field.required"
              :value="
                typeof value(field) === 'string' ? (value(field) as string) : ''
              "
              :options="selectionOptions(field)"
              :loading="selection(field)?.loading"
              :disabled="disabled || selection(field)?.disabled"
              :error="selection(field)?.error ?? selection(field)?.invalid"
              :has-more="selection(field)?.hasMore"
              :placeholder="
                selection(field)?.emptyOptionLabel ??
                selectionLabels?.placeholder ??
                field.title
              "
              :empty-text="selectionLabels?.empty ?? ''"
              :more-text="selectionLabels?.more ?? ''"
              :retry-text="selectionLabels?.retry ?? ''"
              @update:value="select(field, $event)"
              @search="emit('selection-search', path(field), $event)"
              @more="emit('selection-more', path(field))"
              @retry="emit('selection-retry', path(field))"
            />
            <NSelect
              v-else-if="field.options"
              :aria-label="field.title"
              :multiple="field.type === 'array'"
              :value="
                (value(field) ?? (field.type === 'array' ? [] : null)) as
                  string | string[] | null
              "
              :options="options(field)"
              :clearable="!field.required"
              :disabled="disabled"
              @update:value="set(field, $event)"
            />
            <!-- No step buttons: naive-ui draws them as unlabeled, unfocusable <button>s (axe button-name,
                 critical). The field is still a spinbutton; the arrow keys step it within minimum and maximum. -->
            <NInputNumber
              v-else-if="field.type === 'integer'"
              :show-button="false"
              :input-props="{
                id: `${fieldPrefix}-${field.id}`,
                'aria-label': field.title,
              }"
              :value="
                typeof value(field) === 'number'
                  ? (value(field) as number)
                  : null
              "
              :min="field.minimum"
              :max="field.maximum"
              :precision="0"
              :disabled="disabled"
              @update:value="set(field, $event)"
            />
            <NSwitch
              v-else-if="field.type === 'boolean'"
              :aria-label="field.title"
              :value="value(field) === true"
              :disabled="disabled"
              @update:value="set(field, $event)"
            />
            <NInput
              v-else
              :input-props="{
                id: `${fieldPrefix}-${field.id}`,
                'aria-label': field.title,
                ...(field.secret ? { autocomplete: 'off' } : {}),
              }"
              :type="field.secret ? 'password' : 'text'"
              :value="
                typeof value(field) === 'string' ? (value(field) as string) : ''
              "
              :disabled="disabled"
              :maxlength="field.maxLength ?? 4096"
              :count-graphemes="countCharacters"
              @update:value="set(field, $event)"
            />
            <NButton
              v-if="descriptionMode !== 'compact' && canResetField(field)"
              text
              size="small"
              :disabled="disabled"
              :aria-label="`${resetLabel}: ${field.title}`"
              @click="set(field, undefined)"
              >{{ resetLabel }}</NButton
            >
          </div>
        </NFormItem>
      </div>
    </section>
  </div>
</template>
<style scoped>
.flare-schema-form,
.flare-schema-form-group,
.flare-schema-form-fields {
  display: grid;
  gap: var(--flare-size-spacing-sm);
  min-width: 0;
}
.flare-schema-form {
  container: flare-schema-form / inline-size;
}
.flare-schema-form--adaptive .flare-schema-form-fields {
  column-gap: var(--flare-size-spacing-xl);
}
@container flare-schema-form (min-width: 600px) {
  .flare-schema-form--adaptive .flare-schema-form-fields {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
.flare-schema-form-fields {
  align-items: start;
}
.flare-schema-form-field--wide {
  grid-column: 1 / -1;
}
.flare-schema-form-group__header {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-2xs);
  min-width: 0;
}
.flare-schema-form-heading {
  margin: 0;
  font-size: var(--flare-size-font-size-md);
  font-weight: 600;
  color: var(--flare-color-text-primary);
}
.flare-schema-form-group--card {
  gap: var(--flare-size-spacing-md);
  padding: var(--flare-size-spacing-md) var(--flare-size-spacing-lg);
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-primary);
}
.flare-schema-form-group--card > .flare-schema-form-group__header {
  padding-bottom: var(--flare-size-spacing-sm);
  border-bottom: 1px solid var(--flare-color-border-secondary);
}
.flare-schema-form--nested.flare-schema-form--compact {
  gap: var(--flare-size-spacing-md);
}
.flare-schema-form--nested.flare-schema-form--compact
  > .flare-schema-form-group
  + .flare-schema-form-group {
  padding-top: var(--flare-size-spacing-md);
  border-top: 1px dashed var(--flare-color-border-secondary);
}
.flare-schema-form--nested.flare-schema-form--compact .flare-schema-form-heading {
  font-size: var(--flare-size-font-size-sm);
  color: var(--flare-color-text-secondary);
  padding-inline-start: var(--flare-size-spacing-xs);
  border-inline-start: 2px solid var(--flare-color-primary-border, var(--flare-color-border-primary));
}
.flare-schema-form-control {
  display: grid;
  gap: var(--flare-size-spacing-xs);
  width: 100%;
  min-width: 0;
  justify-items: start;
}
.flare-schema-form-array {
  display: grid;
  width: 100%;
  gap: var(--flare-size-spacing-md);
}
.flare-schema-form-array-item {
  display: grid;
  gap: var(--flare-size-spacing-sm);
  padding: var(--flare-size-spacing-md);
  border: 1px solid var(--flare-color-border-secondary);
  border-radius: var(--flare-size-radius-md);
  background: var(--flare-color-bg-secondary);
}
.flare-schema-form-array-item__head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--flare-size-spacing-sm);
  padding-bottom: var(--flare-size-spacing-xs);
  border-bottom: 1px solid var(--flare-color-border-secondary);
}
.flare-schema-form-array-item__index {
  font-size: var(--flare-size-font-size-xs);
  font-weight: 600;
  color: var(--flare-color-text-secondary);
}
.flare-schema-form-array__actions {
  display: flex;
  justify-content: flex-start;
}
.flare-schema-form-control > :first-child:not(.n-switch) {
  width: 100%;
}
.flare-schema-form--compact {
  gap: var(--flare-size-spacing-md);
}
.flare-schema-form--compact .flare-schema-form-fields {
  row-gap: var(--flare-size-spacing-md);
}
.flare-schema-form--compact .flare-schema-form-control > :not(.n-switch):not(.n-button) {
  width: 100%;
}
.flare-schema-form-header {
  display: flex;
  align-items: center;
  gap: var(--flare-size-spacing-2xs);
  min-width: 0;
  width: 100%;
}
.flare-schema-form-reset {
  margin-inline-start: auto;
  flex: none;
  font-size: var(--flare-size-font-size-xs);
  color: var(--flare-color-text-secondary);
}
.flare-schema-form-label {
  font-size: var(--flare-component-form-label-size);
  font-weight: var(--flare-component-form-label-weight);
  color: var(--flare-component-form-label-color);
  line-height: var(--flare-size-line-height-normal);
  min-width: 0;
  overflow-wrap: anywhere;
}
.flare-schema-form-req {
  color: var(--flare-color-error-text);
}
</style>
