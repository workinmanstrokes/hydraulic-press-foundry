extends Control
## Workshop controller: order -> buy scrap -> press -> melt -> cast -> sell.
## One press, one furnace, five starter materials, one active order.
## Greybox only: every station is a labelled panel with a large button
## and a progress bar. No extra machines, modes, or automation.
##
## Core loop, minute to minute (Game Test Lab fix): the StepLabel always
## names the one next action — Step 1/5 BUY, 2/5 PRESS, 3/5 MELT,
## 4/5 CAST, 5/5 SELL — and only the buttons that can do useful work
## right now are enabled, so a first-time player is never guessing.
## Success is a completed sale: coins up, orders_completed up, and
## every 2 orders a new material unlocks. Failure is running out of
## coins with nothing sellable in the chain; check_soft_lock() then
## fronts supplier credit so the save can never dead-end. The playable
## slice itself is proven headlessly by tests/test_loop.gd.
##
## Progression: every 2 completed orders unlocks the next material from
## the locked v1 list (data/content.csv), so the market and the order
## queue grow from the starter five toward all 14 materials. That is the
## replay hook — new scrap, new products, and higher payouts to come back
## for — on top of the press/furnace upgrade tiers.
##
## Customers: every order belongs to a named customer (see CUSTOMER_NAMES).
## The order label shows the customer, the product they want, the scrap
## it is made from, and the payout before any work starts, so the sale
## is a sale to someone.
##
## Feedback: each finished press/melt cycle flashes its progress bar
## bright and fades back, so the crush and the melt read as an event
## even in greybox, before any art or sound is added.

const SAVE_PATH := "user://save.json"
# Every N completed orders unlocks the next material from the v1 list.
const UNLOCK_EVERY_ORDERS := 2
# Coins fronted when the player is broke with nothing sellable, so a
# wrong purchase can never soft-lock the save (greybox failure state).
const SUPPLIER_CREDIT := 25
# Named customers for the order queue: one customer per order, cycling
# in order so the shop feels like it serves people, not a faceless queue.
const CUSTOMER_NAMES: Array[String] = [
	"Mara", "Dale", "Priya", "Sam", "Rosa", "Tom", "June", "Omar",
]

var economy: Economy
var inventory: Dictionary = {}  # item name -> count
var active_order: Dictionary = {}  # {product, payout, customer}
var order_index: int = 0
var orders_completed: int = 0
var unlocked_materials: Array[String] = []
var press_material: String = ""
var press_progress: float = 0.0
var press_running: bool = false
var melt_material: String = ""
var melt_progress: float = 0.0
var melt_running: bool = false
var molten_material: String = ""
var status_text: String = "Welcome! Check the order, then buy scrap."

@onready var coins_label: Label = $TopBar/HBoxContainer/CoinsLabel
@onready var order_label: Label = $OrdersPanel/OrderLabel
@onready var status_label: Label = $StatusLabel
@onready var step_label: Label = $StepLabel
@onready var press_bar: ProgressBar = $WorkshopPanel/VBoxContainer/PressBar
@onready var melt_bar: ProgressBar = $WorkshopPanel/VBoxContainer/MeltBar
@onready var inventory_label: Label = $WorkshopPanel/VBoxContainer/InventoryLabel
@onready var market_list: ItemList = $MarketPanel/MarketList
@onready var press_button: Button = $WorkshopPanel/VBoxContainer/PressButton
@onready var melt_button: Button = $WorkshopPanel/VBoxContainer/MeltButton
@onready var cast_button: Button = $WorkshopPanel/VBoxContainer/CastButton
@onready var sell_button: Button = $WorkshopPanel/VBoxContainer/SellButton


func _ready() -> void:
	economy = Economy.new()
	load_save()
	refresh_unlocks()
	if active_order.is_empty():
		next_order()
	build_market()
	check_soft_lock()
	refresh_ui()
	market_list.item_selected.connect(_on_market_selected)
	press_button.pressed.connect(_on_press_pressed)
	melt_button.pressed.connect(_on_melt_pressed)
	cast_button.pressed.connect(_on_cast_pressed)
	sell_button.pressed.connect(_on_sell_pressed)
	$UpgradesPanel/VBoxContainer/PressUpgradeButton.pressed.connect(_on_press_upgrade_pressed)
	$UpgradesPanel/VBoxContainer/FurnaceUpgradeButton.pressed.connect(_on_furnace_upgrade_pressed)


func _process(delta: float) -> void:
	if press_running:
		press_progress += delta / economy.press_time_for(press_material)
		press_bar.value = press_progress * 100.0
		if press_progress >= 1.0:
			press_running = false
			add_item("Crushed " + press_material, 1)
			status_text = "Pressed! Crushed %s is ready for the furnace." % press_material
			press_material = ""
			pulse_bar(press_bar)
			save_game()
			refresh_ui()
	if melt_running:
		melt_progress += delta / economy.foundry_time_for(melt_material)
		melt_bar.value = melt_progress * 100.0
		if melt_progress >= 1.0:
			melt_running = false
			molten_material = melt_material
			status_text = "Melted! Molten %s is ready to cast." % melt_material
			melt_material = ""
			pulse_bar(melt_bar)
			save_game()
			refresh_ui()


func pulse_bar(bar: ProgressBar) -> void:
	# Crush/melt feedback: the finished station's bar flashes bright,
	# then fades back to normal. Greybox only — no art or audio needed.
	bar.modulate = Color(1.8, 1.8, 1.8)
	var tween := create_tween()
	tween.tween_property(bar, "modulate", Color.WHITE, 0.5)


func refresh_unlocks() -> Array[String]:
	# Rebuild the unlocked-materials list from completed orders and
	# return the materials added by this call. _ready() ignores the
	# return value; the seller uses it to announce a fresh unlock.
	var all := economy.all_materials()
	var count := mini(economy.starter_materials.size() + orders_completed / UNLOCK_EVERY_ORDERS, all.size())
	var newly: Array[String] = []
	for i in range(unlocked_materials.size(), count):
		newly.append(all[i])
	unlocked_materials.clear()
	for i in range(count):
		unlocked_materials.append(all[i])
	return newly


func build_market() -> void:
	market_list.clear()
	for material in unlocked_materials:
		var cost := economy.material_cost(material)
		market_list.add_item("%s — %d coins" % [material, cost])


func next_order() -> void:
	# Orders cycle through the products of unlocked materials, so the
	# order queue grows as the player unlocks new scrap. The first five
	# match the README timeline: iron, copper, aluminum, steel, brass.
	# Each order also names a customer, cycling through CUSTOMER_NAMES.
	var products: Array[String] = []
	for material in unlocked_materials:
		products.append(economy.product_for(material))
	if products.is_empty():
		products = ["Iron Ingot"]
	var product: String = products[order_index % products.size()]
	var customer: String = CUSTOMER_NAMES[order_index % CUSTOMER_NAMES.size()]
	order_index += 1
	active_order = {"product": product, "payout": economy.sell_price_for(product), "customer": customer}


func ordered_material() -> String:
	# The scrap the active order's product is made from, or "".
	if active_order.is_empty():
		return ""
	for material in economy.all_materials():
		if economy.product_for(material) == String(active_order["product"]):
			return material
	return ""


func has_item(item: String) -> bool:
	return int(inventory.get(item, 0)) > 0


func current_step() -> String:
	# The one next action in the loop, derived from live state. This is
	# the minute-to-minute answer to "what do I do now?".
	if press_running:
		return "Step 2/5: PRESSING %s — wait for the bar, then MELT." % press_material
	if melt_running:
		return "Step 3/5: MELTING %s — wait for the bar, then CAST." % melt_material
	var product := String(active_order.get("product", ""))
	if product != "" and has_item(product):
		return "Step 5/5: SELL the %s to complete the order." % product
	if molten_material != "":
		return "Step 4/5: CAST the molten %s into %s." % [molten_material, economy.product_for(molten_material)]
	for material in unlocked_materials:
		if has_item("Crushed " + material):
			return "Step 3/5: MELT the crushed %s in the furnace." % material
	for material in unlocked_materials:
		if has_item(material):
			return "Step 2/5: PRESS the %s." % material
	var needed := ordered_material()
	if needed != "":
		return "Step 1/5: BUY 1x %s (%d coins) in the Scrap Market." % [needed, economy.material_cost(needed)]
	return "Step 1/5: BUY scrap in the Scrap Market."


func check_soft_lock() -> void:
	# Failure state: too few coins to buy the ordered scrap and nothing
	# in the buy -> press -> melt -> cast chain that could become a
	# sale. Front supplier credit instead of dead-ending the save.
	if press_running or melt_running or molten_material != "":
		return
	var needed := ordered_material()
	if needed == "" or economy.coins >= economy.material_cost(needed):
		return
	var product := String(active_order.get("product", ""))
	if has_item(needed) or has_item("Crushed " + needed) or (product != "" and has_item(product)):
		return
	economy.earn(SUPPLIER_CREDIT)
	status_text = "Out of coins with nothing to sell — your supplier fronted you %d coins. Buy %s and finish the order." % [SUPPLIER_CREDIT, needed]
	save_game()


func add_item(item: String, amount: int) -> void:
	inventory[item] = int(inventory.get(item, 0)) + amount


func take_item(item: String, amount: int) -> bool:
	if int(inventory.get(item, 0)) < amount:
		return false
	inventory[item] = int(inventory[item]) - amount
	if int(inventory[item]) <= 0:
		inventory.erase(item)
	return true


func prioritized_materials() -> Array[String]:
	# Unlocked materials with the ordered one first, so PRESS/MELT work
	# on the scrap the customer wants before any spare stock.
	var ordered := ordered_material()
	var result: Array[String] = []
	if ordered != "" and unlocked_materials.has(ordered):
		result.append(ordered)
	for material in unlocked_materials:
		if material != ordered:
			result.append(material)
	return result


func _on_market_selected(index: int) -> void:
	var material: String = unlocked_materials[index]
	var cost := economy.material_cost(material)
	if not economy.spend(cost):
		status_text = "Not enough coins for %s (%d coins)." % [material, cost]
		refresh_ui()
		return
	add_item(material, 1)
	var needed := ordered_material()
	if needed != "" and material != needed:
		status_text = "Bought 1x %s — note the order needs %s. Press what you have, or buy %s next." % [material, needed, needed]
	else:
		status_text = "Bought 1x %s. Load it into the press." % material
	check_soft_lock()
	save_game()
	refresh_ui()


func _on_press_pressed() -> void:
	if press_running:
		return
	for material in prioritized_materials():
		if int(inventory.get(material, 0)) > 0:
			take_item(material, 1)
			press_material = material
			press_progress = 0.0
			press_running = true
			status_text = "Pressing %s..." % material
			save_game()
			refresh_ui()
			return
	status_text = "No scrap in inventory. Buy scrap in the market first."
	refresh_ui()


func _on_melt_pressed() -> void:
	if melt_running or molten_material != "":
		return
	for material in prioritized_materials():
		var crushed := "Crushed " + material
		if int(inventory.get(crushed, 0)) > 0:
			take_item(crushed, 1)
			melt_material = material
			melt_progress = 0.0
			melt_running = true
			status_text = "Melting crushed %s..." % material
			save_game()
			refresh_ui()
			return
	status_text = "No crushed scrap. Press scrap first."
	refresh_ui()


func _on_cast_pressed() -> void:
	if molten_material.is_empty():
		status_text = "Nothing molten. Melt crushed scrap first."
		refresh_ui()
		return
	var product := economy.product_for(molten_material)
	add_item(product, 1)
	if product == String(active_order.get("product", "")):
		status_text = "Cast 1x %s. Sell it in the shop!" % product
	else:
		status_text = "Cast 1x %s — the order wants %s, so keep it for a later order and cast the right metal." % [product, String(active_order.get("product", ""))]
	molten_material = ""
	save_game()
	refresh_ui()


func _on_sell_pressed() -> void:
	if active_order.is_empty():
		return
	var product: String = active_order["product"]
	if not take_item(product, 1):
		status_text = "You don't have %s yet. Cast it first." % product
		refresh_ui()
		return
	var payout := int(active_order["payout"])
	var customer: String = String(active_order.get("customer", "the customer"))
	economy.earn(payout)
	orders_completed += 1
	var newly := refresh_unlocks()
	status_text = "Sold %s to %s for %d coins! Order complete (%d done)." % [product, customer, payout, orders_completed]
	if not newly.is_empty():
		status_text += " New scrap unlocked: %s." % ", ".join(newly)
		build_market()
	next_order()
	save_game()
	refresh_ui()


func _on_press_upgrade_pressed() -> void:
	if economy.upgrade_press():
		status_text = "Press upgraded to level %d. Press time reduced." % economy.press_level
	else:
		status_text = "Cannot upgrade press (cost %d coins)." % economy.press_upgrade_cost()
	save_game()
	refresh_ui()


func _on_furnace_upgrade_pressed() -> void:
	if economy.upgrade_furnace():
		status_text = "Furnace upgraded to level %d. Sell prices up 10%%." % economy.furnace_level
	else:
		status_text = "Cannot upgrade furnace (cost %d coins)." % economy.furnace_upgrade_cost()
	save_game()
	refresh_ui()


func refresh_ui() -> void:
	coins_label.text = "Coins: %d" % economy.coins
	if active_order.is_empty():
		order_label.text = "No order."
	else:
		var customer: String = String(active_order.get("customer", "A customer"))
		var needed := ordered_material()
		order_label.text = "%s wants 1x %s (from %s) — pays %d coins · %d orders done" % [customer, active_order["product"], needed, active_order["payout"], orders_completed]
	status_label.text = status_text
	step_label.text = current_step()
	press_bar.value = press_progress * 100.0
	melt_bar.value = melt_progress * 100.0
	var lines: Array[String] = []
	for item in inventory:
		lines.append("%s x%d" % [item, inventory[item]])
	if molten_material != "":
		lines.append("Molten %s (ready to cast)" % molten_material)
	inventory_label.text = "Inventory:\n" + ("\n".join(lines) if not lines.is_empty() else "empty")
	# Only enable stations that can do useful work right now, so the
	# next tap in the loop is always obvious and dead taps disappear.
	var any_scrap := false
	var any_crushed := false
	for material in unlocked_materials:
		any_scrap = any_scrap or has_item(material)
		any_crushed = any_crushed or has_item("Crushed " + material)
	press_button.disabled = press_running or not any_scrap
	melt_button.disabled = melt_running or molten_material != "" or not any_crushed
	cast_button.disabled = molten_material == ""
	sell_button.disabled = active_order.is_empty() or not has_item(String(active_order.get("product", "")))
	$UpgradesPanel/VBoxContainer/PressUpgradeButton.text = "Upgrade Press (Lv %d) — %d coins" % [economy.press_level, economy.press_upgrade_cost()]
	$UpgradesPanel/VBoxContainer/FurnaceUpgradeButton.text = "Upgrade Furnace (Lv %d) — %d coins" % [economy.furnace_level, economy.furnace_upgrade_cost()]


func save_game() -> void:
	var data := {
		"coins": economy.coins,
		"press_level": economy.press_level,
		"furnace_level": economy.furnace_level,
		"inventory": inventory,
		"active_order": active_order,
		"order_index": order_index,
		"orders_completed": orders_completed,
		"press_running": press_running,
		"press_material": press_material,
		"press_progress": press_progress,
		"melt_running": melt_running,
		"melt_material": melt_material,
		"melt_progress": melt_progress,
		"molten_material": molten_material,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary) or parsed.is_empty():
		return
	var data: Dictionary = parsed
	economy.coins = int(data.get("coins", Economy.START_COINS))
	economy.press_level = int(data.get("press_level", 1))
	economy.furnace_level = int(data.get("furnace_level", 1))
	var saved_inventory: Variant = data.get("inventory", {})
	inventory = saved_inventory if saved_inventory is Dictionary else {}
	var saved_order: Variant = data.get("active_order", {})
	active_order = saved_order if saved_order is Dictionary else {}
	order_index = int(data.get("order_index", 0))
	orders_completed = int(data.get("orders_completed", 0))
	press_running = bool(data.get("press_running", false))
	press_material = str(data.get("press_material", ""))
	press_progress = float(data.get("press_progress", 0.0))
	melt_running = bool(data.get("melt_running", false))
	melt_material = str(data.get("melt_material", ""))
	melt_progress = float(data.get("melt_progress", 0.0))
	molten_material = str(data.get("molten_material", ""))
