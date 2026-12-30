extends SceneTree

const WORLD = preload("res://scripts/world_data.gd").DATA

func _initialize() -> void:
	assert(WORLD["continents"].size() == 5)
	assert(WORLD["factions"].size() == 78)
	assert(WORLD["regions"].size() > 144)
	assert(WORLD["capitals"].size() == 78)
	var names := {}
	var capitals := {}
	for region in WORLD["regions"]:
		assert(not names.has(region["name"]), "duplicate city name")
		names[region["name"]] = true
		if region["type"] == "capital":
			capitals[region["owner"]] = int(capitals.get(region["owner"], 0)) + 1
	for faction in WORLD["factions"]:
		assert(int(capitals.get(faction["id"], 0)) == 1, "capital count mismatch")
	var city_counts := {}
	for region in WORLD["regions"]:
		city_counts[region["owner"]] = int(city_counts.get(region["owner"], 0)) + 1
	assert(city_counts.size() == 78)
	assert(city_counts.values().min() < city_counts.values().max(), "countries should have different sizes")
	for route in WORLD["routes"]:
		assert(int(route["a"]) >= 0 and int(route["a"]) < WORLD["regions"].size())
		assert(int(route["b"]) >= 0 and int(route["b"]) < WORLD["regions"].size())
	print("world scale ok: 5 continents, 78 factions, %d cities with varied country sizes" % WORLD["regions"].size())
	quit()
