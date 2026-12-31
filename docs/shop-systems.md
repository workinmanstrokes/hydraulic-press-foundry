# Shop sim systems

How the shop works, as implemented in scripts/workshop.gd and
scripts/economy.gd. Every rule here matches the code; if the code and
this file disagree, the code is wrong until one of them is updated.

## Customers

- Every order belongs to a named customer (Mara, Dale, Priya, Sam, Rosa,
  Tom, June, Omar — cycling in order). The Orders panel shows the
  customer's name, the product they want, and the payout before any work
  starts. The sale completes the order for that customer by name.
- One active order at a time in the prototype. The customer is part of
  the saved order, so a saved order still names its customer after a
  restart.

## Orders

- Orders cycle through the products of the materials unlocked so far, in
  the locked v1 order of data/content.csv. The first five are Iron Ingot,
  Copper Ingot, Aluminum Ingot, Steel Beam, Brass Gear — the README
  first-10-minutes timeline.
- Accepting is automatic: the active order is the goal. Selling the exact
  product the customer ordered completes the order and the next order
  appears immediately.
- Casting only produces the product of the molten material; selling only
  works when the finished product matches the active order.

## Pricing

- Scrap costs and product sell prices are fixed in data/content.csv.
  Starter five: Scrap Iron 10 → Iron Ingot 25; Scrap Copper 15 → Copper
  Ingot 35; Scrap Aluminum 12 → Aluminum Ingot 28; Scrap Steel 20 →
  Steel Beam 50; Scrap Brass 18 → Brass Gear 45.
- The payout shown on the order is the sell price of the ordered product,
  including the furnace bonus (see Upgrades). Buying scrap costs coins
  immediately; selling pays out immediately.
- The player starts with 100 coins. The first 10 minutes net about +68
  coins (100 → 168) — see the README timeline.

## Inventory

- Inventory holds counts by item name: raw scrap (e.g. Scrap Iron),
  crushed scrap (Crushed Iron), finished products (Iron Ingot), plus the
  in-progress molten material shown separately as ready to cast.
- Press takes 1 raw scrap and produces 1 crushed scrap. Melt takes 1
  crushed scrap and produces molten metal. Cast turns molten metal into
  1 finished product. Sell removes 1 finished product and pays coins.
- Inventory, coins, the active order, and upgrade levels persist in
  user://save.json between sessions.

## Upgrades

- Press (levels 1–4): each level multiplies press time by 0.85.
  Costs: level 2 = 75, level 3 = 150, level 4 = 300 coins.
- Furnace (levels 1–4): each level adds +10% to the sell price of cast
  products. Costs: level 2 = 100, level 3 = 200, level 4 = 400 coins.
- Upgrades are bought in the Upgrades panel, apply to every later job,
  and persist in the save.

## Shop progression

- The market starts with the five starter materials. Every 2 completed
  orders unlocks the next material from the locked v1 list (14 total),
  and newly unlocked products can become the next customer order, so
  payouts grow as the shop grows (Gold Bar sells for 180 against Iron
  Ingot's 25).
- Progress is the unlock ladder plus the four press/furnace tiers — no
  second currency, no timers that run while the app is closed, no
  automation.
