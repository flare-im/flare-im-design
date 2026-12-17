import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { flareMessagesEnUS, flareMessagesZhCN } from "../shared/i18n/messages.generated";
import {
  FLARE_REACH_ACTIONS,
  FLARE_REACH_CHECK_IDS,
  flareNotificationDiagnostics,
  flareNotificationDiagnosticsTextKey,
  flareReachCheckText,
  flareReachLevel,
  flareReachStatusIcon,
  flareReachStatusTone,
  type FlareReachDiagnosis,
} from "./notificationDiagnostics";

/**
 * The shared notification check table (`spec/notification-diagnostics-vectors.json`): the engine's diagnosis and the
 * host's actions in, the page's tone, level and rows out. The Flutter kit runs the same file.
 */
const table = JSON.parse(readFileSync(resolve(__dirname, "../../../../spec/notification-diagnostics-vectors.json"), "utf8")) as {
  statuses: { status: string; tone: string; icon: string }[];
  levels: { level: string | null; expect: string }[];
  texts: { id: string; status: string; value: string | null; text: string }[];
  cases: { name: string; diagnosis: FlareReachDiagnosis; actions: string[]; expect: Record<string, unknown> }[];
};

describe("notification diagnostics vectors", () => {
  it("statuses have the shared tones and icons", () => {
    for (const row of table.statuses) {
      expect(flareReachStatusTone(row.status)).toBe(row.tone);
      expect(flareReachStatusIcon(row.status)).toBe(row.icon);
    }
    expect(flareReachStatusTone("critical")).toBeNull();
    expect(flareReachStatusTone("toString")).toBeNull();
  });

  it("levels", () => {
    for (const row of table.levels) expect(flareReachLevel(row.level)).toBe(row.expect);
  });

  it("texts", () => {
    for (const row of table.texts) expect(flareReachCheckText(row.id, row.status, row.value), JSON.stringify(row)).toBe(row.text);
  });

  for (const vector of table.cases) {
    it(vector.name, () => {
      expect(flareNotificationDiagnostics(vector.diagnosis, vector.actions)).toEqual(
        expect.objectContaining({
          tone: vector.expect.tone,
          level: vector.expect.level,
          rows: (vector.expect.rows as object[]).map((row) => expect.objectContaining(row)),
        }),
      );
    });
  }
});

describe("notification diagnostics words", () => {
  const read = (messages: Record<string, unknown>, key: string) =>
    key.split(".").reduce<unknown>((node, part) => (node as Record<string, unknown> | undefined)?.[part], messages);
  const keys = [
    ...table.texts.map((row) => flareNotificationDiagnosticsTextKey(row.text)),
    ...FLARE_REACH_CHECK_IDS.map((id) => `notificationDiagnostics.${id}`),
    ...FLARE_REACH_ACTIONS.map((action) => `notificationDiagnostics.${action}`),
    ...["Push", "Link", "Periodic", "Foreground"].map((level) => `notificationDiagnostics.level${level}`),
  ];

  it("every row, title, action and level has words in both languages", () => {
    for (const key of keys) {
      expect(read(flareMessagesZhCN, key), key).toEqual(expect.any(String));
      expect(read(flareMessagesEnUS, key), key).toEqual(expect.any(String));
    }
  });

  it("the shared link states read the connection notice's words", () => {
    expect(flareNotificationDiagnosticsTextKey("connectionWaitingForNetwork")).toBe("connection.waitingForNetwork");
    expect(flareNotificationDiagnosticsTextKey("pushReady")).toBe("notificationDiagnostics.pushReady");
  });
});
