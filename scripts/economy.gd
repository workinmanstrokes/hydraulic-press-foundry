class_name Economy
extends RefCounted
## Economy logic: costs, sell prices, timers, coins, progressive tiers, upgrades.

const CONTENT_PATH := "res://data/content.csv"
const START_COINS := 100
const PRESS_UPGRADE_COSTS := {2: 75, 3: 150, 4: 300, 5: 600, 6: 1200}
const FURNACE_UPGRADE_COSTS := {2: 100, 3: 200, 4: 400, 5: 800, 6: 1600}
const AUTO_UPGRADE_COSTS := {1: 250, 2: 650, 3: 1500}
const PRESS_TIME_FACTOR := 0.85
const FURNACE_TIME_FACTOR := 0.88
const FURNACE_SELL_BONUS := 0.12

var coins: int = START_COINS
var press_level: int = 1
var furnace_level: int = 1
var auto_level: int = 0
var content: Dictionary = {}

const TIER_1: Array[String] = [
	"Scrap Iron", "Scrap Copper", "Scrap Aluminum", "Scrap Steel", "Scrap Brass"
]
const TIER_2: Array[String] = [
	"Scrap Tin", "Scrap Zinc", "Scrap Lead", "Scrap Wire", "Scrap Bronze"
]
const TIER_3: Array[String] = [
	"Scrap Nickel", "Scrap Titanium", "Scrap Silver", "Scrap Gold"
]


# The five materials on the workshop shelf.
var starter_materials: Array[String] = TIER_1.duplicate()


func _init() -> void:
	load_content()


func load_content() -> void:
	var file := FileAccess.open(CONTENT_PATH, FileAccess.READ)
	if file == null:
		push_error("Economy: could not open " + CONTENT_PATH)
		return
	file.get_line()
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var parts := line.split(",")
		if parts.size() < 6:
			continue
		content[parts[0]] = {
			"cost": int(parts[1]),
			"press_time_s": float(parts[2]),
			"foundry_time_s": float(parts[3]),
			"product": parts[4],
			"sell_price": int(parts[5]),
		}


func get_unlocked_materials() -> Array[String]:
	var list: Array[String] = []
	list.append_array(TIER_1)
	var workshop_rank := press_level + furnace_level
	if workshop_rank >= 3:
		list.append_array(TIER_2)
	if workshop_rank >= 5:
		list.append_array(TIER_3)
	return list


func all_materials() -> Array[String]:
	# Material names in locked v1 order (the order of data/content.csv).
	# Dictionary keeps insertion order, so this matches the spreadsheet.
	var names: Array[String] = []
	for key in content:
		names.append(String(key))
	return names


func material_cost(material: String) -> int:
	if not content.has(material):
		return -1
	return int(content[material]["cost"])


func product_for(material: String) -> String:
	if not content.has(material):
		return ""
	return String(content[material]["product"])


func sell_price_for(product: String) -> int:
	for key in content:
		if String(content[key]["product"]) == product:
			var base := int(content[key]["sell_price"])
			var bonus := 1.0 + FURNACE_SELL_BONUS * float(furnace_level - 1)
			return int(round(base * bonus))
	return -1


func press_time_for(material: String) -> float:
	if not content.has(material):
		return -1.0
	var base := float(content[material]["press_time_s"])
	return maxf(0.8, base * pow(PRESS_TIME_FACTOR, float(press_level - 1)))


func foundry_time_for(material: String) -> float:
	if not content.has(material):
		return -1.0
	var base := float(content[material]["foundry_time_s"])
	return maxf(1.0, base * pow(FURNACE_TIME_FACTOR, float(furnace_level - 1)))


func can_afford(amount: int) -> bool:
	return coins >= amount


func spend(amount: int) -> bool:
	if amount < 0 or not can_afford(amount):
		return false
	coins -= amount
	return true


func earn(amount: int) -> void:
	if amount > 0:
		coins += amount


func press_upgrade_cost() -> int:
	return int(PRESS_UPGRADE_COSTS.get(press_level + 1, -1))


func furnace_upgrade_cost() -> int:
	return int(FURNACE_UPGRADE_COSTS.get(furnace_level + 1, -1))


func auto_upgrade_cost() -> int:
	return int(AUTO_UPGRADE_COSTS.get(auto_level + 1, -1))


func upgrade_press() -> bool:
	var cost := press_upgrade_cost()
	if cost < 0 or not spend(cost):
		return false
	press_level += 1
	return true


func upgrade_furnace() -> bool:
	var cost := furnace_upgrade_cost()
	if cost < 0 or not spend(cost):
		return false
	furnace_level += 1
	return true


func upgrade_auto() -> bool:
	var cost := auto_upgrade_cost()
	if cost < 0 or not spend(cost):
		return false
	auto_level += 1
	return true
