<script setup lang="ts">
import { computed, onBeforeUnmount, provide, ref, useId, watch } from "vue";
import FlareScreen from "./FlareScreen.vue";
import FlareBrandLogo from "../general/FlareBrandLogo.vue";
import { useFlareVisibleViewport } from "../../shared/useVisibleViewport";
import { authShellKey } from "../../shared/auth-shell";
import { vFlareMotion } from "../../composables/motion";
import { useFlareAdaptiveSafe } from "../../composables/useAdaptiveMode";

const { isH5 } = useFlareAdaptiveSafe();
const props = defineProps<{
  product: string;
  title: string;
  registering?: boolean;
  subtitle?: string;
  tagline?: string;
  headline?: string;
  description?: string;
  eyebrow?: string;
  footer?: string;
  backLabel?: string;
}>();
const emit = defineEmits<{ (event: "back"): void }>();
provide(authShellKey, true);
const headingId = `flare-auth-heading-${useId()}`;
const heading = ref<HTMLHeadingElement>();
const lines = computed(() => props.headline?.split("\n") ?? []);

const region = ref<HTMLElement>();
const { style: viewport } = useFlareVisibleViewport(true);
let observer: ResizeObserver | undefined;

// Resize can reveal a keyboard or add a validation line. Keep the active field and its feedback together.
function revealField() {
  const active = document.activeElement;
  if (!active || !region.value?.contains(active)) return;
  const field = active.closest(".flare-form-field");
  if (!field) return;
  const target = field.clientHeight <= region.value.clientHeight ? field : active;
  target.scrollIntoView?.({ block: "nearest" });
  // A form-level credentials error can describe the password without making it a field validation error.
  for (const id of active.getAttribute("aria-describedby")?.split(/\s+/) ?? []) {
    const feedback = document.getElementById(id);
    if (!feedback || field.contains(feedback) || !region.value.contains(feedback)) continue;
    const bounds = feedback.getBoundingClientRect();
    const input = active.getBoundingClientRect();
    const height = Math.max(bounds.bottom, input.bottom) - Math.min(bounds.top, input.top);
    if (height <= region.value.clientHeight) feedback.scrollIntoView?.({ block: "nearest" });
  }
}

function trackField(event: FocusEvent) {
  observer?.disconnect();
  const field = (event.target as HTMLElement).closest(".flare-form-field");
  if (!field || !region.value) return;
  revealField();
  if (typeof ResizeObserver === "undefined") return;
  observer = new ResizeObserver(revealField);
  observer.observe(region.value);
  observer.observe(field);
}
onBeforeUnmount(() => observer?.disconnect());

watch(() => props.registering, () => {
  heading.value?.focus({ preventScroll: true });
  region.value?.scrollTo?.(0, 0);
}, { flush: "post" });
</script>

<template>
  <FlareScreen class="flare-auth-shell" surface="surface" :scroll="false"
    :style="{ maxHeight: viewport?.height, top: viewport?.top }">
    <div class="flare-auth-shell__stage">
      <div class="flare-auth-shell__frame" :class="{ 'is-registering': registering }">
        <aside class="flare-auth-shell__brand" :aria-label="product">
          <div class="flare-auth-shell__lockup">
            <FlareBrandLogo :size="44" aria-hidden="true" />
            <div>{{ product }}<p v-if="tagline" class="flare-auth-shell__tagline">{{ tagline }}</p></div>
          </div>
          <div v-if="headline || description" class="flare-auth-shell__story">
            <p v-if="headline" class="flare-auth-shell__headline">
              <span v-for="(line, i) in lines" :key="i">{{ line }}</span>
            </p>
            <p v-if="description" class="flare-auth-shell__description">{{ description }}</p>
            <div class="flare-auth-shell__motif" aria-hidden="true">
              <svg class="flare-auth-shell__orbit" viewBox="0 0 700 380" fill="none">
                <g transform="rotate(-18 350 190)" stroke="currentColor" stroke-width="1.2">
                  <ellipse cx="350" cy="190" rx="258" ry="113"/>
                  <ellipse cx="350" cy="190" rx="318" ry="142"/>
                  <ellipse cx="350" cy="190" rx="384" ry="172"/>
                  <circle cx="555" cy="121.4" r="5" fill="var(--flare-color-primary-text)" stroke="none" opacity=".6"/>
                  <circle cx="138" cy="296" r="4" fill="var(--flare-color-primary-text)" stroke="none" opacity=".55"/>
                </g>
              </svg>
              <svg class="flare-auth-shell__bubbles" viewBox="0 0 320 200" fill="none">
                <g transform="rotate(-7 117 84)">
                  <path d="M55 13H183Q215 13 215 45V91Q215 123 183 123H87L57 143Q51 147 51 140V123Q22 122 22 91V45Q22 13 55 13Z" fill="var(--flare-color-bg-primary)" stroke="var(--flare-color-auth-orbit)" stroke-width="1.5"/>
                  <path d="M54 50h112M54 73h72" stroke="var(--flare-color-primary-text)" stroke-opacity=".26" stroke-linecap="round" stroke-width="9"/>
                </g>
                <g transform="rotate(6 211 132)">
                  <path d="M151 75H260Q291 75 291 106V139Q291 170 264 170V188Q264 195 257 191L224 170H151Q120 170 120 139V106Q120 75 151 75Z" fill="var(--flare-color-primary)"/>
                  <g fill="var(--flare-color-message-outgoing-foreground)"><circle cx="174" cy="122" r="7"/><circle cx="205" cy="122" r="7"/><circle cx="236" cy="122" r="7"/></g>
                </g>
                <path d="M253 3Q255 24 275 26Q255 28 253 49Q251 28 231 26Q251 24 253 3Z" fill="var(--flare-color-primary-text)"/>
                <path d="M281 33Q282 43 291 44Q282 45 281 55Q280 45 271 44Q280 43 281 33Z" fill="var(--flare-color-primary-text)" opacity=".48"/>
              </svg></div>
          </div>
        </aside>
        <main ref="region" class="flare-auth-shell__form-region" @focusin="trackField">
          <div v-if="$slots.utility" class="flare-auth-shell__utility"><slot name="utility" /></div>
          <section class="flare-auth-shell__panel" :aria-labelledby="headingId">
            <div class="flare-auth-shell__mobile-brand">
              <FlareBrandLogo :size="40" aria-hidden="true" />
              <div>{{ product }}<p v-if="tagline" class="flare-auth-shell__tagline">{{ tagline }}</p></div>
            </div>
            <button v-if="backLabel" type="button" class="flare-auth-shell__back" :aria-label="backLabel" @click="emit('back')">
              <span aria-hidden="true" :class="{ 'is-phone': isH5 }">←</span><span>{{ backLabel }}</span>
            </button>
            <header class="flare-auth-shell__heading">
              <p v-if="eyebrow" class="flare-auth-shell__eyebrow">{{ eyebrow }}</p>
              <h1 :id="headingId" ref="heading" tabindex="-1" class="flare-auth-shell__title">{{ title }}</h1>
              <p v-if="subtitle" class="flare-auth-shell__subtitle">{{ subtitle }}</p>
            </header>
            <slot name="notice" />
            <div
              class="flare-auth-shell__content"
              v-flare-motion="{ key: !!registering, kind: registering ? 'register' : 'login' }"
            ><slot /></div>
            <footer v-if="footer || $slots.footer" class="flare-auth-shell__footer"><slot name="footer">{{ footer }}</slot></footer>
          </section>
        </main>
      </div>
    </div>
  </FlareScreen>
</template>

<style scoped>
.flare-auth-shell__stage {
  container: auth / size;
  -webkit-font-smoothing: antialiased;
  text-rendering: optimizeLegibility;
  height: 100%;
  font-size: 1rem;
  line-height: 1.45;
  overflow-wrap: anywhere;
}
.flare-auth-shell__frame {
  --auth-fields-top: 30px;
  --auth-field-gap: var(--flare-size-spacing-xl);
  --auth-label-gap: 7px;
  --auth-submit-gap: 26px;
  --auth-footer-gap: 13px;
  --auth-logo-gap: clamp(28px, 7cqh, 58px);
  --auth-input-size: 1.0625rem;
  --auth-gutter: clamp(var(--flare-size-spacing-xl), 6.2cqw, 36px);
  --auth-top: clamp(18px, 5cqw, 36px);
  --auth-bottom: var(--flare-size-spacing-xl);
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  height: 100%;
}
.flare-auth-shell__frame.is-registering {
  --auth-logo-gap: clamp(16px, 3.2cqh, 30px);
  --auth-fields-top: 22px;
  --auth-field-gap: var(--flare-size-spacing-2md);
  --auth-submit-gap: 22px;
}
.flare-auth-shell__brand { display: none; }
.flare-auth-shell__lockup, .flare-auth-shell__mobile-brand {
  display: flex;
  gap: var(--flare-size-spacing-2sm);
  align-items: center;
  font-size: 1.25rem;
  font-weight: 700;
  line-height: 1.25;
  letter-spacing: -.04em;
}
.flare-auth-shell__mobile-brand { margin-bottom: var(--auth-logo-gap); }
.flare-auth-shell__stage :deep(.flare-brand-logo) { flex: none; box-shadow: none; }
.flare-auth-shell__tagline, .flare-auth-shell__eyebrow {
  font-size: .875rem;
  color: var(--flare-color-text-secondary);
  letter-spacing: normal;
  margin: var(--flare-size-spacing-xs) 0;
}
.flare-auth-shell__form-region {
  min-width: 0;
  min-height: 0;
  overflow: auto;
  overscroll-behavior: contain;
  scroll-padding-block: 22px;
  display: flex;
  flex-direction: column;
  padding-top: calc(var(--auth-top) + env(safe-area-inset-top));
  padding-bottom: calc(var(--auth-bottom) + env(safe-area-inset-bottom));
  padding-inline: max(var(--auth-gutter), env(safe-area-inset-left), env(safe-area-inset-right));
}
.flare-auth-shell__panel {
  flex: none;
  width: min(100%, var(--flare-size-layout-auth-form-max-width));
  margin-inline: auto;
}
.flare-auth-shell__utility { display: flex; flex: none; align-self: flex-end; padding-bottom: var(--flare-size-spacing-lg); }
.flare-auth-shell__back {
  display: inline-flex;
  align-items: center;
  min-height: var(--flare-size-layout-touch-target);
  padding: 0;
  gap: var(--flare-size-spacing-sm);
  border: 0;
  background: transparent;
  color: var(--flare-color-text-link);
  cursor: pointer;
  font: inherit;
}
.flare-auth-shell__back .is-phone { font-size: var(--flare-size-icon-size-lg); }
.flare-auth-shell__title {
  margin: 0;
  color: inherit;
  font-size: 1.75rem;
  line-height: 1.25;
  font-weight: 700;
  letter-spacing: -.035em;
  outline: none;
}
.flare-auth-shell__subtitle {
  margin: var(--flare-size-spacing-sm) 0 0;
  font-size: .98rem;
  color: var(--flare-color-text-secondary);
  line-height: 1.55;
}
.flare-auth-shell__content { margin-top: var(--auth-fields-top); }
.flare-auth-shell__content :deep(form) { display: flex; flex-direction: column; min-width: 0; }
.flare-auth-shell__content :deep(.flare-form-field + .flare-form-field) { margin-top: var(--auth-field-gap); }
.flare-auth-shell__footer {
  display: flex;
  align-items: center;
  justify-content: center;
  flex-wrap: wrap;
  gap: 0 var(--flare-size-spacing-3xs);
  font-size: .94rem;
  color: var(--flare-color-text-secondary);
  margin-top: var(--auth-footer-gap);
}
.flare-auth-shell__footer:empty { display: none; }
@container auth (min-width: 520px) {
  .flare-auth-shell__panel { margin-block: auto; }
  .flare-auth-shell__frame { --auth-logo-gap: 34px; }
}
@container auth (min-width: 56.25rem) {
  .flare-auth-shell__frame {
    grid-template-columns: minmax(0, 44fr) minmax(0, 56fr);
    --auth-gutter: 36px;
    --auth-top: 32px;
    --auth-bottom: 32px;
    --auth-input-size: 1rem;
  }
  .flare-auth-shell__mobile-brand { display: none; }
  .flare-auth-shell__brand {
    position: relative;
    display: flex;
    flex-direction: column;
    justify-content: center;
    isolation: isolate;
    background: var(--flare-color-auth-hero);
    padding: clamp(28px, 4cqw, 80px);
    overflow: hidden;
    min-height: 0;
  }
  .flare-auth-shell__lockup {
    position: absolute;
    inset-block-start: clamp(24px, 5.2cqh, 60px);
    inset-inline-start: clamp(28px, 4cqw, 80px);
    font-size: 1.375rem;
  }
  .flare-auth-shell__story { margin: var(--flare-size-layout-auth-brand-logo-size) auto 0; max-width: 480px; width: 100%; }
  .flare-auth-shell__headline { margin: 0; font-size: 2.25rem; font-weight: 680; line-height: 1.3; letter-spacing: -.04em; }
  .flare-auth-shell__headline span { display: block; }
  .flare-auth-shell__headline span + span { color: var(--flare-color-primary-text); }
  .flare-auth-shell__description {
    margin: var(--flare-size-spacing-2md) 0 0;
    color: var(--flare-color-text-secondary);
    line-height: 1.65;
    font-size: 1.0625rem;
    max-width: 20em;
  }
  .flare-auth-shell__motif {
    position: relative;
    width: min(100%, var(--flare-size-layout-auth-artwork-width), 54cqh);
    margin: clamp(var(--flare-size-spacing-xl), 6cqh, 68px) auto 0;
  }
  .flare-auth-shell__bubbles { width: 100%; height: auto; display: block; overflow: visible; }
  .flare-auth-shell__orbit {
    position: absolute;
    top: 58%;
    left: 50%;
    width: 207%;
    overflow: visible;
    transform: translate(-50%, -46%);
    z-index: -1;
    color: var(--flare-color-auth-orbit);
    mask-image: linear-gradient(to bottom, transparent 2%, currentColor 30%, currentColor 78%, transparent 100%);
  }
}
@container auth (max-height: 35rem) {
  .flare-auth-shell__motif { display: none; }
  .flare-auth-shell__story { margin-top: 76px; }
}
@container auth (max-height: 21rem) { .flare-auth-shell__story { display: none; } }
@container auth (max-width: 32.5rem) and (max-height: 50rem) {
  .flare-auth-shell__frame.is-registering {
    --auth-logo-gap: 18px;
    --auth-field-gap: var(--flare-size-spacing-md);
    --auth-fields-top: 18px;
    --auth-label-gap: 5px;
    --auth-footer-gap: var(--flare-size-spacing-2xs);
    --auth-submit-gap: 18px;
  }
}
@container auth (max-height: 36rem) {
  .flare-auth-shell__frame, .flare-auth-shell__frame.is-registering {
    --auth-logo-gap: 18px;
    --auth-top: var(--flare-size-spacing-2md);
    --auth-bottom: var(--flare-size-spacing-2md);
    --auth-fields-top: 18px;
    --auth-field-gap: var(--flare-size-spacing-md);
    --auth-submit-gap: var(--flare-size-spacing-lg);
    --auth-footer-gap: var(--flare-size-spacing-2xs);
  }
}
@container auth (max-width: 20rem) {
  .flare-auth-shell__frame { --auth-gutter: var(--flare-size-spacing-lg); }
}
@container auth (min-width: 56.25rem) and (max-height: 46rem) {
  .flare-auth-shell__frame { --auth-top: var(--flare-size-spacing-xl); --auth-bottom: var(--flare-size-spacing-xl); }
  .flare-auth-shell__frame.is-registering {
    --auth-fields-top: 17px;
    --auth-field-gap: 11px;
    --auth-footer-gap: var(--flare-size-spacing-2xs);
    --auth-submit-gap: 18px;
    --auth-label-gap: 5px;
  }
}
</style>
