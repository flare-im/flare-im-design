/**
 * FlareDatePicker's value rules, kept apart from the component so they are plain functions.
 * A day is "YYYY-MM-DD" and a time "HH:mm", always in local time; a timestamp is milliseconds.
 */

/** What FlareDatePicker's v-model holds. */
export type FlareDatePickerValue = string | number | null | [string, string] | [number, number];
export type FlareDatePickerMode = "date" | "datetime";
export type FlareDatePickerValueType = "string" | "timestamp";

export interface FlareDateParts {
  day: string;
  time: string;
}

const pad = (n: number) => String(n).padStart(2, "0");

export function dayOf(date: Date): string {
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

/** Local midnight of a "YYYY-MM-DD" day, in ms. */
export function dayStart(day: string): number {
  return new Date(`${day}T00:00:00`).getTime();
}

/** One end of a value: a string "YYYY-MM-DD" or "YYYY-MM-DD HH:mm", or a timestamp. Anything else is empty. */
export function partsOf(value: unknown): FlareDateParts | null {
  if (typeof value === "number" && Number.isFinite(value)) {
    const date = new Date(value);
    return { day: dayOf(date), time: `${pad(date.getHours())}:${pad(date.getMinutes())}` };
  }
  if (typeof value !== "string") return null;
  const match = /^(\d{4}-\d{2}-\d{2})(?:[ T](\d{2}:\d{2}))?/.exec(value);
  return match ? { day: match[1], time: match[2] ?? "00:00" } : null;
}

/** Both ends of a value: one entry in single mode, two in range mode. */
export function rangeOf(value: unknown, range: boolean): (FlareDateParts | null)[] {
  if (!range) return [partsOf(value)];
  return Array.isArray(value) ? [partsOf(value[0]), partsOf(value[1])] : [null, null];
}

export function formatParts(parts: FlareDateParts, mode: FlareDatePickerMode, valueType: FlareDatePickerValueType): string | number {
  if (valueType === "timestamp") return new Date(`${parts.day}T${mode === "datetime" ? parts.time : "00:00"}:00`).getTime();
  return mode === "datetime" ? `${parts.day} ${parts.time}` : parts.day;
}

/** The text a person reads for one end. */
export function displayParts(parts: FlareDateParts | null, mode: FlareDatePickerMode): string {
  if (!parts) return "";
  return mode === "datetime" ? `${parts.day} ${parts.time}` : parts.day;
}
