extends SceneTree

const Sim = preload("res://scripts/kingdom_sim.gd")
const Dev = preload("res://scripts/city_development.gd")
const Land = preload("res://scripts/settlement_land.gd")
var failures: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _initialize() -> void:
	var sim = Sim.new()
	sim.state = sim.initial_state()
	var player_id = int(Sim.WORLD["start"])
	var player_lots = sim.state["cities"][player_id]["lots"].duplicate(true)
	var empire_id = -1
	for i in range(sim.state["cities"].size()):
		var city = sim.state["cities"][i]
		if city["owner"] in Dev.EMPIRES:
			var expected = 38 if city["type"] == "capital" else 26
			check(city["lots"].size() >= expected, "Empire density " + city["name"] + " " + str(city["lots"].size()))
			if city["type"] == "capital":
				empire_id = i
		for lot_id in range(city["lots"].size()):
			var lot = city["lots"][lot_id]
			if not lot.get("initial", false):
				continue
			check(Land.placement_error(city, lot["type"], Vector2(lot["position"][0], lot["position"][1]), lot_id).is_empty(), "Initial district placement " + city["name"] + " " + lot["type"])
	var once = JSON.stringify(sim.state["cities"])
	sim.prepare_development(sim.state)
	check(once == JSON.stringify(sim.state["cities"]), "Migration idempotent")
	check(player_lots == sim.state["cities"][player_id]["lots"], "Player lots preserved")
	var legacy = sim.state.duplicate(true)
	legacy["cities"][empire_id].erase("urban_profile_v1")
	legacy["cities"][empire_id]["lots"] = legacy["cities"][empire_id]["lots"].slice(0, 12)
	var migrated = sim.normalize_state(legacy, sim.initial_state())
	check(migrated["cities"][empire_id]["lots"].size() >= 38, "Old AI city upgraded")
	check(migrated["cities"][player_id]["lots"] == player_lots, "Old player construction preserved")
	var city = sim.state["cities"][player_id]
	city["lots"].append({"type": "tavern", "level": 2, "position": [0, 0]})
	city["lots"].append({"type": "chapel", "level": 1, "position": [0, 0]})
	city["lots"].append({"type": "smithy", "level": 3, "position": [0, 0]})
	sim.state["resources"]["wood"] = 3
	var production = Dev.income(sim, player_id, {"gold": 0, "food": 0, "wood": 0, "iron": 0})
	check(production["gold"] == 14, "Tavern revenue and chapel upkeep")
	check(production["wood"] == -3 and production["iron"] == 3, "Smithy cannot consume unavailable wood")
	var second_id = (player_id + 1) % sim.state["cities"].size()
	sim.state["cities"][second_id]["owner"] = "player"
	sim.state["cities"][second_id]["lots"].append({"type": "smithy", "level": 3})
	var consumed = 0
	for i in range(sim.state["cities"].size()):
		if sim.owned(i):
			consumed += Dev.income(sim, i, {"gold": 0, "food": 0, "wood": 0, "iron": 0})["iron"]
	check(consumed <= 3, "National smithy processing budget shared")
	for type in Dev.BUILDINGS:
		check(Sim.BUILDINGS.has(type), "Buildable " + type)
		check(FileAccess.file_exists("res://assets/models/kaykit-medieval/building_%s_blue.gltf" % {"chapel":"church", "tavern":"tavern", "smithy":"blacksmith", "windmill":"windmill", "watermill":"watermill", "archery":"archeryrange", "watchtower":"tower_B", "granary":"home_B"}[type]), "Model exists " + type)
	# Complete each new district through the same construction and demolition paths as the UI.
	sim.state = sim.initial_state()
	sim.active_save_slot = 0
	sim.state["resources"] = {"gold": 100000, "food": 100000, "wood": 100000, "iron": 100000}
	city = sim.state["cities"][player_id]
	city["coastal"] = false
	city["river_access"] = true
	city["lots"] = [{"type": "hall", "level": 3, "position": [0, 0]}]
	city["jobs"] = []
	city["cleared_trees"] = Land.forest(city).map(func(tree): return tree["id"])
	var other_before = JSON.stringify(sim.state["cities"][(player_id + 1) % sim.state["cities"].size()]["lots"])
	for type in Dev.BUILDINGS:
		var point = Vector2.INF
		for z in range(-56, 57, 3):
			for x in range(-56, 57, 3):
				if Land.construction_error(city, type, Vector2(x, z)).is_empty():
					point = Vector2(x, z)
					break
			if point != Vector2.INF:
				break
		check(point != Vector2.INF, "Valid construction site " + type)
		if point == Vector2.INF:
			continue
		var lot_id = city["lots"].size()
		city["lots"].append({"type": "empty", "level": 0, "position": [point.x, point.y]})
		var gold_before = int(sim.state["resources"]["gold"])
		check(sim.construct(player_id, lot_id, type).is_empty(), "Construction starts " + type)
		check(sim.state["resources"]["gold"] == gold_before - int(Dev.BUILDINGS[type]["gold"]), "Construction charges resources " + type)
		for level in range(1, 4):
			if level > 1:
				check(sim.construct(player_id, lot_id, type).is_empty(), "Upgrade starts " + type)
			for job in city["jobs"]:
				job["remaining"] = 0
			sim.tick(.01)
			check(city["lots"][lot_id]["type"] == type and city["lots"][lot_id]["level"] == level, "Construction completes " + type)
		check(sim.demolish_building(player_id, lot_id).is_empty(), "Demolition " + type)
		check(city["lots"][lot_id]["type"] == "empty", "Demolition clears lot " + type)
	check(other_before == JSON.stringify(sim.state["cities"][(player_id + 1) % sim.state["cities"].size()]["lots"]), "City buildings remain independent")
	print("CITY_DEVELOPMENT ", "PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)
