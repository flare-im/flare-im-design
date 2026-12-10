# Resolved wallet and red packet presentation

All four Kits compose existing AccountView, RedPacketCard, RedPacketComposer,
RedPacketOpenSheet and RedPacketDetail components. Web and
Tauri share Vue. Apps retain their existing generic plugin hosts and SDK callbacks.

The plugin protocol owns `UiDocument.presentation`: `renderer`, translated `labels`,
bounded JSON-pointer `bindings` and callback-name to declared-action-ID `actions`.
Rust resolves these to `presentation: {renderer, props, actions}`. Display props are
limited to 64 KiB; hidden/unauthorized action references are omitted. Read-only
copies have no presentation callbacks; unavailable views have no presentation.
Unknown renderers and oversized projections retain the generic document path.
The extension cannot load code, call URLs, infer permissions or bypass SDK validation.

| Renderer | Kit composition | Semantic callbacks |
| --- | --- | --- |
| `account` | AccountView inside PluginPage | Existing row/page actions |
| `redPacket.card` | RedPacketCard | `open` |
| `redPacket.composer` | Existing funding form then RedPacketComposer | `submit` |
| `redPacket.detail` | RedPacketDetail and OpenSheet | `open` |
| `redPacket.pay`, `payment.confirm` | Retired: drawn as the plain document | — |

Funding choices remain strict `{value,label}` records. Display currency metadata
travels separately; it does not add keys to SDK choices. Amounts use integer strings
and a 0–12 currency exponent. The server remains authoritative for limits, funding
eligibility, recipient visibility, expiration, fees, authorization and settlement.
No cross-currency balance is added. Claims contain only server-projected visible
records; the Kit never guesses a winner or reveals hidden amounts.

Ordinary SDK actions retain their form handling and operation journal. A sealed
operation whose outcome is unknown returns its original command ID for reconciliation.
Busy, error, read-only and offline signals remain visible. Existing `resolveUser`
callbacks supply names and avatars with the standard ID fallback.

Regression sources are `spec/financial-presentation-vectors.json` and
`spec/red-packet-vectors.json`. Component tests are distinct from deployed UI acceptance.

## Shared interaction rules

A payment starts the configured provider’s checkout flow. The declared checkout action
asks the host for sealed input. The panel clears the PIN before replying to the engine.

`redPacket.detail` shows details first. Its declared claim action opens the
envelope; only the explicit envelope action requests the original server action.
Viewing, closing or reopening details does not claim a packet.

Wallet payout choices come from the resolved `payoutProfileKindChoices` source.
The Kit does not invent a default or reintroduce a disabled kind. A changed choice
set invalidates a stale form selection. An empty set removes new-entry submission
while existing profile rows retain their declared management actions. The six
current-contract Chinese/English cases in `spec/wallet-payout-kind-vectors.json`
cover all four kinds, Alipay only and no available kinds; the older fixtures remain
historical regression inputs.

`redPacket.card` reads its footer from `presentation.props.brandName`, bound by the
plugin to the packet's immutable `cardBrandName` snapshot. Missing or blank values
use the Kit's localized brand for historical packets. Current settings and shared
state must not replace a message's snapshot. The footer remains a single line
with truncation at the existing card width.
