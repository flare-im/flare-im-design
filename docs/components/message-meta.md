# MessageMeta

## Purpose

MessageMeta owns the low-emphasis metadata region of a message:

- preformatted timestamp
- edited state
- ephemeral/read-once state
- the outgoing receipt (the SDK's `MessageReceiptView.status`), or the group read summary
- optional failed/retry control

Reaction remains a separate interaction region.

## Contract

Timestamp, edited, status, lifecycle, ephemeral, density, `placement` and `readSummary` are presentational inputs. When a lifecycle is supplied, it remains orthogonal and takes precedence for mutation, ephemeral, and receipt projection. The receipt has five states — pending, sending, sent, read, failed — and no delivered state (`spec/message-receipt-vectors.json`).

Compact is the default bubble density; normal adds spacing without changing semantic order. Incoming messages omit status, so they never expose an outgoing receipt.

## Placement

Where the row sits follows the message's surface (`spec/message-surface-vectors.json`, `spec/message-meta-placement-vectors.json`):

| Surface | Placement | Where |
| --- | --- | --- |
| bubble with text | `inline` | Inside the bubble at the trailing end of the text's last line, bottom-aligned, never over the text; when it cannot fit beside the text it drops to its own trailing row (bubbleFooter). |
| bubble with anything else | `bubbleFooter` | Inside the bubble, its own row under the content, at the trailing edge. |
| bareMedia, card | `below` | Under the surface with `spacing.xs` between them, at the trailing edge for incoming and outgoing messages alike. |
| centered (system, recall, delete) | `none` | No time, no status. |

Nothing is drawn over a picture or a card: there is no overlay pill. The row reserves a stable icon-height box so sent, read and failed transitions do not move surrounding content.

### Below a picture or a card

- Stickers, standalone emoji (including a single emoji in a text payload), photos, uncaptioned videos, plugin cards, red packets, locations, contact cards and the other card contents use an unframed footer under the surface.
- Leave `spacing.xs` between the surface and the metadata. Incoming and outgoing footers both align to the trailing edge (inline-end), the same edge as the time inside a bubble, so the time is read in one place down the whole timeline. These rules are identical on phones, tablets, and desktop.
- Use `message.metaForeground` for the time and the default receipt palette: pending and sent stay neutral, read uses the brand semantic. Do not use the light `onOutgoing` palette on the chat background.
- A failed outgoing message shows a red round exclamation badge outside the bubble or media, never inside the metadata and never a text retry (`spec/message-meta-placement-vectors.json` `failed`). The bubble is the failure surface: `message.failed.background` with its text in `message.failed.foreground` and a 1px `message.failed.border` edge (`spec/message-surface-vectors.json` `palette`). The badge's hit area is at least `layout.touchTarget`; tapping it resends in place, and without a resend listener it is not tappable. Offline the badge stays, retry is disabled and the reason shows on hover or tap.
- Keep timestamps visible without hover. Edited and ephemeral labels can wrap on narrow media; the status must remain visible. Video duration stays with the video, separate from the message timestamp below it.
- Quoted media and captioned video are bubbles. Upload/download state remains independent from delivery/read state.

### Group read summary

On the viewer's own messages in a group, a valid `readSummary` replaces the check glyph once the message is sent with a 17 read ring (`sizes.component.readReceiptRingSize`) after the time: an empty ring while nobody has read it, a sector growing clockwise from 12 o'clock while some have, a solid circle with a check when all have (white inside an outgoing bubble, the brand accent on surfaces). Hover or focus shows "2 人已读，3 人未读" / "2 read, 3 unread", or "全部已读" / "Read by all". With a `readReceiptOpen` listener the ring is a button that emits `readReceiptOpen(messageId)`, the host fills ReadReceiptSheet, and the sheet opens on the unread tab while anyone is unread; without one it is an image named by the same words (`spec/message-receipt-vectors.json` `markRules`). The host opens ReadReceiptSheet in a BottomSheet with `fill`, passes the same summary as `readCount` / `unreadCount` (the tab numbers), starts with `state: "loading"` and appends each column's pages from the SDK's `readReceiptMembers` on `loadMore(column)`; `unavailable` covers NOT_FOUND and `available:false`, `error` offers `retry` (spec/read-receipt-vectors.json). The kit keeps that paging for the host (spec/read-receipt-list-vectors.json: Vue `useFlareReadReceiptList(key, page)`, Compose `rememberFlareReadReceiptListState(key, page)` with the `ReadReceiptSheet(list, …)` overload): the host gives one loader that reads a page of a column, names its user ids and answers null when the list is not offered. Pending (dots), sending (a static clock) and failed keep their glyph. Single chats show a single check for sent and a double check for read, named "已发送" / "对方已读" on hover and to screen readers. Big groups (the SDK leaves the summary empty) and summaries that are missing or contradictory show a single check with no list entry — never a made-up number.

Vue implements this in `MessageBubble` + `MessageMeta`. Hosts must not add their own overlay or stylesheet override.

## Accessibility

Visible metadata remains readable text in visual order. MessageStatus contributes one localized status semantic. Only the failure badge and the read ring button are focusable; passive metadata stays out of the focus order. The message row's accessible name is sender, content summary, time and status (or the read ring's words), in that order.
