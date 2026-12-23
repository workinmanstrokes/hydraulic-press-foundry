# Loop spec — locked minimal slice (one week)

Locked: 2026-12-02. This is the smallest loop that counts as the game,
and the only thing the greybox prototype has to prove. Nothing outside
this page is built until this slice plays end to end on the playtest
phone.

## The loop, in one line

Customer order → Buy scrap → Press it → Melt it → Cast product → Sell it
→ Earn coins → Next order

## Minute to minute — what the player actually does

There is exactly one active order and one next action at all times.
The workshop's step label names it, and only stations that can do
useful work are enabled:

| Step | Player action | Game response |
| --- | --- | --- |
| 1/5 BUY | Tap the ordered scrap in the Scrap Market | Coins down by the material cost, scrap in inventory |
| 2/5 PRESS | Tap PRESS | Timed cycle with progress bar; scrap becomes crushed scrap |
| 3/5 MELT | Tap MELT | Timed furnace cycle; crushed scrap becomes molten metal |
| 4/5 CAST | Tap CAST | Instant; molten metal becomes the finished product |
| 5/5 SELL | Tap SELL | Coins up by the payout, order completes, next customer appears |

Between orders the player may spend coins on press/furnace upgrades.
Every 2 completed orders unlocks the next material, so the market,
the order queue, and payouts grow toward all 14 v1 materials.

## Success and failure

- **Success:** a completed sale. Coins rise, the orders-done count
  rises, unlocks arrive every 2 orders, and upgrades get affordable
  (press level 2 at 75 coins, around minute 8 of the README timeline).
  There is no win screen in the prototype — success is a growing
  shop: more materials, faster cycles, higher payouts.
- **Failure:** running out of coins with nothing in the chain that can
  become a sale (for example, buying the wrong scrap until the ordered
  scrap is unaffordable). The game names this state and fronts 25
  coins of supplier credit so the save never dead-ends; buying the
  wrong material also warns immediately, and PRESS/MELT always work
  on the ordered material before spare stock. A cast product that
  does not match the order is kept for a later order, not destroyed.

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

## Proving the slice plays — automated check

`tests/test_loop.gd` runs the slice headlessly against the real
economy and `data/content.csv`: start 100 → buy Scrap Iron (90) →
press 4 s → melt 6 s → cast Iron Ingot → sell (115), plus every one
of the 14 materials being profitable and both first upgrades working.
Run it before any tuning change:

```
godot --headless --path . --script tests/test_loop.gd
```

Exit code 0 prints `VERTICAL SLICE OK`; any broken step exits 1 and
names the failing check. This is the iterate-on-it loop the tester
asked for: change a number, re-run, know in seconds whether the game
still plays — before the slower phone playtest in
`docs/playtest-log.md`.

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
- `tests/test_loop.gd` passes headlessly (exit 0).
