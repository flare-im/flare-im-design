/** Keep Kotlin palette construction and resource overrides on the same field layout. */
export function composePalette(fields) {
  const base = [];
  const auth = [];
  for (const field of fields) {
    if (/^auth[A-Z]/.test(field)) {
      auth.push({ field, key: field[4].toLowerCase() + field.slice(5) });
    } else {
      base.push(field);
    }
  }
  // JVM methods allow 255 parameter slots. Color is an inline long (two slots).
  // Kotlin's copy$default adds a receiver, a mask per 32 properties and a marker.
  const copySlots = (colors, groups) => 2 * colors + groups + Math.ceil((colors + groups) / 32) + 2;
  if (copySlots(base.length, 1) > 255 || copySlots(auth.length, 0) > 255) {
    throw new Error("Compose palette exceeds the JVM method limit. Group another color family.");
  }
  return { base, auth };
}
