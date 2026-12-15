import type { InjectionKey, Ref } from "vue";

/** Height already removed from the mobile shell by the system keyboard. */
export const flareKeyboardInset: InjectionKey<Readonly<Ref<number>>> = Symbol("flareKeyboardInset");
