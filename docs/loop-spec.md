# Loop spec — locked minimal slice (one week)

Locked: 2026-12-02. This is the smallest loop that counts as the game,
and the only thing the greybox prototype has to prove. Nothing outside
this page is built until this slice plays end to end on the playtest
phone.

## The loop, in one line

Customer order → Buy scrap → Press it → Melt it → Cast product → Sell it
→ Earn coins → Next order

## The minimal slice — one of everything

- **One press action:** a single tap on PRESS. (A hold is the same action
  held down; the greybox uses the tap — one action, not two controls.)
- **One crushable item:** Scrap Iron.
- **One material output:** Crushed Iron.
- **One smelt:** Crushed Iron → Molten Iron in the furnace.
- **One sale:** cast Molten Iron into 1× Iron Ingot and sell it to the
  named customer on the order, for 25 coins.

## Exact numbers (from data/content.csv — do not retune without updating this file)

| Step | What | Cost / time |
| --- | --- | --- |
| Start | 100 coins, press level 1, furnace level 1, empty inventory | — |
| Order | Customer (e.g. Mara) wants 1× Iron Ingot | Pays 25 coins |
| Buy | 1× Scrap Iron in the Scrap Market | 10 coins |
| Press | Tap PRESS — Scrap Iron → Crushed Iron | 4 s, visible progress bar |
| Melt | Tap MELT — Crushed Iron → Molten Iron | 6 s, visible progress bar |
| Cast | Tap CAST — Molten Iron → 1× Iron Ingot | Instant, only if the molten metal matches the order |
| Sell | Tap SELL — Iron Ingot → customer | +25 coins, order completes, next order appears |

First sale lands at about 1:15 from a cold start (read the order, buy,
press 4 s, melt 6 s, cast, sell): 100 → 90 → 115 coins. Repeating the
iron cycle is the whole game until the slice is proven.

## What is out of scope until the slice plays end to end

- The other 13 materials/products in data/content.csv (they unlock later,
  two orders at a time — see docs/shop-systems.md).
- Extra machines, modes, automation, and factory features.
- Art, sound, particles, and shaders — greybox panels, progress bars, and
  the completion flash only.
- Monetization — no ads, no IAP, no price. Decided only after this loop
  retains in playtesting.

## Acceptance — the slice is done when

- A first-time player completes the first sale in under 2 minutes with no
  help, on the low-end Android playtest phone.
- No tap fails and no stall lasts longer than 10 seconds at any step
  (recorded in docs/playtest-log.md).
- Coins, inventory, the active order, and upgrade levels survive closing
  and reopening the app.
