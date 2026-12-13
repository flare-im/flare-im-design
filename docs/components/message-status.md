# MessageStatus

## Purpose

MessageStatus is the visual projection of the orthogonal message lifecycle, the receipt status the core SDK gives every message. It does not replace or collapse TransferState, SendState, DeliveryState, ReadState, MutationState, or EphemeralState.

## Visual Contract

Five states (`spec/message-receipt-vectors.json`):

- pending: three dots.
- sending: a static clock, never animated.
- sent: one rounded check path — the server has the message.
- read: the double-check in the messageStatusRead token — the peer read it.
- failed: a red round exclamation badge in the messageStatusFailed token, outside the bubble or media.

There is no delivered state: without real delivery data it differed from read only by colour, which fails WCAG 1.4.1. In groups the viewer's own sent and read messages with a valid summary show MessageMeta's read ring instead of a glyph; without one they show a single check.

The double-check uses one 16 x 16 drawing surface. Its two paths overlap horizontally and use 1.5 logical-pixel round strokes and joins. Implementations are SVG on Vue, CustomPainter on Flutter, Canvas on Compose, and Shape on SwiftUI.

## Behavior And Accessibility

The component is passive by default. A failed state becomes a retry control only when resend or onResend is supplied; its hit area is at least `layout.touchTarget`. Hover, focus and screen readers receive the localized state names (`messagePending` 等待发送, `messageSending` 发送中, `messageSent` 已发送, `messagePeerRead` 对方已读, `messageSendFailedRetry` 发送失败，重试; rows in `spec/message-receipt-vectors.json` `labels`); drawn paths are decorative and never announced as “check” or “blue check”.

MessageStatus keeps a fixed intrinsic box at both densities. Receipt changes do not bounce, scale, pulse, or resize message content.

## Theme And Responsive

Standalone read receipts use theme-specific read blue. Self-bubble receipts use messageStatusOnOutgoing, which preserves contrast on the brand-purple surface. Meaning and geometry do not change at responsive breakpoints.
