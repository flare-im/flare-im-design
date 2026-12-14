import { inject, type InjectionKey } from "vue";

/** Only controls rendered inside the kit's auth shell opt into its input semantics. */
export const authShellKey: InjectionKey<boolean> = Symbol("FlareAuthShell");
export const useAuthShell = () => inject(authShellKey, false);
