import type { InjectionKey, Ref } from "vue";

/** A list's filters are part of its search interaction, even outside the input row. */
export const flareSearchFilters: InjectionKey<Readonly<Ref<HTMLElement | undefined>>> = Symbol("flareSearchFilters");
