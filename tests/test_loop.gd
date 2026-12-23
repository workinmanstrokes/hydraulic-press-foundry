extends SceneTree
## Headless vertical-slice test: proves the one documented loop
## (order -> buy scrap -> press -> melt -> cast -> sell -> earn)
## is playable and profitable with the locked numbers in
## data/content.csv, without needing the Android phone.
##
## Run: godot --headless --path . --script tests/test_loop.gd
## Exit code 0 = slice passes, 1 = a step broke. This is the
## regression check for the Game Test Lab finding that there was
## "nothing to test": if this fails, the loop does not play.

const EconomyScript := preload("res://scripts/economy.gd")

var failures: Array[String] = []


func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures.append(label)
		printerr("FAIL: ", label)


func _init() -> void:
	var economy = EconomyScript.new()

	# Content is locked: 14 materials, five of them starters.
	check(economy.all_materials().size() == 14, "v1 content has 14 materials")
	check(economy.starter_materials.size() == 5, "greybox starts with 5 materials")
	for material in economy.starter_materials:
		check(economy.all_materials().has(material), "starter in content: " + material)

	# Every row must be profitable, or the loop can only lose coins.
	for material in economy.all_materials():
		var product: String = economy.product_for(material)
		check(economy.sell_price_for(product) > economy.material_cost(material),
			"profitable: %s -> %s" % [material, product])
		check(economy.press_time_for(material) > 0.0, "press time set: " + material)
		check(economy.foundry_time_for(material) > 0.0, "foundry time set: " + material)

	# The minimal slice, exactly as docs/loop-spec.md numbers it:
	# start 100, buy Scrap Iron for 10, press 4 s, melt 6 s,
	# cast Iron Ingot, sell for 25 -> 115 coins.
	check(economy.coins == 100, "slice starts at 100 coins")
	check(economy.spend(economy.material_cost("Scrap Iron")), "buy Scrap Iron")
	check(economy.coins == 90, "100 -> 90 after buying scrap")
	check(is_equal_approx(economy.press_time_for("Scrap Iron"), 4.0), "press Scrap Iron takes 4 s")
	check(is_equal_approx(economy.foundry_time_for("Scrap Iron"), 6.0), "melt crushed iron takes 6 s")
	check(economy.product_for("Scrap Iron") == "Iron Ingot", "molten iron casts Iron Ingot")
	economy.earn(economy.sell_price_for("Iron Ingot"))
	check(economy.coins == 115, "90 -> 115 after first sale")

	# Upgrades are reachable from loop earnings and do what they say.
	economy.coins = 75
	check(economy.upgrade_press(), "press level 2 costs 75")
	check(economy.press_level == 2, "press is level 2")
	check(economy.press_time_for("Scrap Iron") < 4.0, "press upgrade cuts cycle time")
	economy.coins = 100
	check(economy.upgrade_furnace(), "furnace level 2 costs 100")
	check(economy.sell_price_for("Iron Ingot") > 25, "furnace upgrade raises sell price")

	if failures.is_empty():
		print("VERTICAL SLICE OK: order -> buy -> press -> melt -> cast -> sell -> upgrade")
		quit(0)
	else:
		printerr("VERTICAL SLICE BROKEN: %d check(s) failed" % failures.size())
		quit(1)
