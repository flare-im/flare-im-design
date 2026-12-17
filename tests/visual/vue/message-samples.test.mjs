import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

test('the prototype timeline preserves the seven sections and all 79 message positions', () => {
  const scenario = JSON.parse(readFileSync(new URL('../../../spec/scenarios/message-samples.json', import.meta.url)));
  assert.deepEqual(scenario.cases.slice(0, 7).map(({ label, rows }) => [label, rows.length]), [
    ['聊天 · 09:00', 12], ['媒体 · 10:00', 11], ['分享 · 11:15', 10],
    ['协作 · 13:00', 8], ['通话 · 15:00', 7], ['应用 · 16:00', 8], ['状态 · 18:00', 23],
  ]);
  const rows = scenario.cases.slice(0, 7).flatMap(({ rows }) => rows);
  assert.deepEqual(rows.map(({ id }) => id), Array.from({ length: 79 }, (_, index) => `all-${index}`));
  assert.equal(rows[0].content.system.text, '唐果邀请周屿加入了群聊');
  assert.deepEqual(rows[60].readSummary, { total: 4, readCount: 2, unreadCount: 2 });
  assert.equal(rows[38].kitSupport, 'missing');
  assert.equal(scenario.cases.length, 41);
  for (const { rows } of scenario.cases) {
    for (const row of rows) assert.ok(row.content[row.content.contentType], row.id);
  }
});
