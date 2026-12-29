extends SceneTree

const Simulation = preload("res://scripts/kingdom_sim.gd")

var failures: Array[String] = []


func _initialize() -> void:
	clear_test_slots()
	check_fresh_world_defaults()
	check_world_names_and_capitals()
	check_tax_rules()
	check_save_slots()
	clear_test_slots()
	if failures.is_empty():
		print("Tax, capital, and eight-slot save tests passed.")
		quit()
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func check_world_names_and_capitals() -> void:
	var seen_names: Dictionary = {}
	var cities: Array = Simulation.WORLD["regions"]
	for city in cities:
		var name = str(city["name"])
		check(not seen_names.has(name), "Duplicate city name: %s" % name)
		seen_names[name] = true
	for faction in Simulation.WORLD["factions"]:
		var capitals = cities.filter(
			func(city): return city["owner"] == faction["id"] and city["type"] == "capital"
		)
		check(capitals.size() == 1, "%s must start with exactly one capital." % faction["name"])


func check_tax_rules() -> void:
	var sim = Simulation.new()
	var city_id = int(Simulation.WORLD["start"])
	var city: Dictionary = sim.state["cities"][city_id]
	city["population"] = mini(1000, sim.population_capacity(city_id) - 100)
	var original_population = int(city["population"])
	city["loyalty"] = 100
	sim.state["tax"]["rate"] = 0
	var tax_free_income = sim.city_income(city_id)
	check(int(tax_free_income["tax"]) == 0, "Zero resident tax must collect no city tax.")
	sim.state["tax"]["rate"] = 20
	var normal_income = sim.city_income(city_id)
	check(int(normal_income["tax"]) > 0, "The default resident tax must collect revenue.")
	sim.state["tax"]["rate"] = 30
	var high_income = sim.city_income(city_id)
	check(int(high_income["tax"]) > int(normal_income["tax"]), "Higher tax must increase tax revenue.")
	var original_loyalty = int(city["loyalty"])
	sim.advance_day()
	check(int(city["population"]) - original_population == 2, "At 30% tax, population growth should be reduced to 2 per day.")
	check(int(city["loyalty"]) == original_loyalty - 1, "At 30% tax, city loyalty should fall by 1 per day.")
	var old_save: Dictionary = sim.generate_initial_state()
	old_save.erase("tax")
	var migrated = sim.normalize_state(old_save, sim.generate_initial_state())
	check(int(migrated["tax"]["rate"]) == 20, "An older save should receive the default resident tax rate.")


func check_save_slots() -> void:
	var sim = Simulation.new()
	for slot in range(1, Simulation.SAVE_SLOT_COUNT + 1):
		sim.state["day"] = slot + 20
		check(sim.save_slot(slot), "Saving slot %d should succeed." % slot)
	check(not sim.save_slot(9), "Slot 9 must be rejected.")
	var saved = sim.list_save_slots()
	check(saved.size() == 8, "The manager should expose exactly eight slots.")
	check(saved.filter(func(entry): return entry["exists"]).size() == 8, "All eight saved slots should be listed.")
	sim.state["day"] = 999
	check(sim.load_slot(8), "Slot 8 should load.")
	check(int(sim.state["day"]) == 28, "Loading a slot should restore its saved game day.")
	check(sim.delete_slot(8), "Slot 8 should delete.")
	check(sim.active_save_slot == 0, "Deleting the active slot should detach autosave.")
	sim.save()
	check(not FileAccess.file_exists(sim.save_slot_path(8)), "Autosave must not recreate a deleted active slot.")
	for slot in range(1, 8):
		sim.delete_slot(slot)
	check(sim.list_save_slots().filter(func(entry): return entry["exists"]).is_empty(), "Deleting all slots should leave an empty save list.")


func clear_test_slots() -> void:
	var sim = Simulation.new()
	var root = ProjectSettings.globalize_path(sim.save_root())
	for slot in range(1, Simulation.SAVE_SLOT_COUNT + 1):
		for suffix in [".json", ".json.bak", ".json.tmp", ".json.previous"]:
			var path = root.path_join("slot_%d%s" % [slot, suffix])
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(root):
		DirAccess.remove_absolute(root)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_fresh_world_defaults() -> void:
	var fresh = Simulation.new().initial_state()
	for key in ["objectives", "diplomacy", "trade_routes", "policy"]:
		check(fresh.has(key), "Fresh baked world must include " + key)
	for city in fresh["cities"]:
		check(city.has("specialization"), "Fresh city must include specialization")
		check(city.has("general"), "Fresh city must include a general slot")
