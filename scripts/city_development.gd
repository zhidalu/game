extends RefCounted

const Land = preload("res://scripts/settlement_land.gd")
const EMPIRES = ["faction_10", "faction_12", "faction_18", "faction_24"]
const BUILDINGS = {
	"chapel": {"name": "圣堂区", "gold": 110, "wood": 45, "iron": 20, "seconds": 32.0, "role": "每级每日民心恢复1，上限2；维护消耗2金、2粮"},
	"tavern": {"name": "驿站酒馆", "gold": 65, "wood": 45, "iron": 5, "seconds": 23.0, "role": "每级每日增加8金币，人口增长额外增加2"},
	"smithy": {"name": "锻造工坊", "gold": 100, "wood": 50, "iron": 30, "seconds": 30.0, "role": "每级每日将4木材转为4铁矿，并提高征兵速度4%"},
	"windmill": {"name": "风磨粮坊", "gold": 75, "wood": 55, "iron": 8, "seconds": 25.0, "role": "本城有农田时，每级每日额外加工8粮食"},
	"watermill": {"name": "河岸水磨坊", "gold": 95, "wood": 65, "iron": 15, "seconds": 28.0, "role": "仅可建设在通航河岸，每级每日额外产出12粮、3木"},
	"archery": {"name": "射箭训练场", "gold": 110, "wood": 75, "iron": 20, "seconds": 32.0, "role": "每级使本城弓兵训练速度提高15%"},
	"watchtower": {"name": "警戒塔区", "gold": 85, "wood": 35, "iron": 25, "seconds": 26.0, "role": "每级提高本城守军耐久6%，适合边境防御"},
	"granary": {"name": "粮仓区", "gold": 70, "wood": 60, "iron": 8, "seconds": 25.0, "role": "每级每日最多节省驻军粮耗2，并提高洪灾防护8"}
}
const CATEGORIES = {
	"living": ["hall", "housing", "village", "market", "chapel", "tavern", "granary"],
	"industry": ["farm", "lumber", "mine", "smithy", "windmill", "watermill"],
	"military": ["barracks", "walls", "shipyard", "archery", "watchtower"]
}


static func enrich(city: Dictionary, index: int, original_owner: String) -> void:
	if city.get("urban_profile_v1", false):
		return
	city["urban_profile_v1"] = true
	# Existing player construction and captured cities retain every lot and job.
	if city["owner"] == "player" or city["owner"] != original_owner:
		return
	var capital = city["type"] == "capital"
	var empire = city["owner"] in EMPIRES
	var remote = city["terrain"] == "沙漠" and not capital and not empire
	var target = (38 if capital else 26) if empire else (23 if capital else (8 if remote else 15))
	if empire or capital:
		city["expansion_stage"] = maxi(1, int(city.get("expansion_stage", 0)))
	var rng = RandomNumberGenerator.new()
	rng.seed = index * 7919 + 1789
	var types: Array = ["tavern", "granary", "smithy", "chapel", "archery", "watchtower", "windmill"]
	if empire:
		types.append_array(["housing", "market", "housing", "farm", "village", "housing", "barracks", "housing", "farm", "market"])
	else:
		types.append_array(["housing", "farm", "market", "village"])
	if city.get("river_access", false):
		types.push_front("watermill")
	if city.get("coastal", false) or city.get("river_access", false):
		types.push_front("shipyard")
	var candidates: Array[Vector2] = []
	var radius_value = int(Land.limit(city)) - 10
	for z in range(-radius_value, radius_value + 1, 5):
		for x in range(-radius_value, radius_value + 1, 5):
			candidates.append(Vector2(x + rng.randf_range(-1, 1), z + rng.randf_range(-1, 1)))
	candidates.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
	var added: Array = []
	var attempts = 0
	while city["lots"].size() < target and attempts < target * 2:
		var type = str(types[attempts % types.size()])
		attempts += 1
		if type not in ["housing", "farm", "market", "village"] and city["lots"].any(func(lot): return lot["type"] == type):
			continue
		for point in candidates:
			if type in ["farm", "village", "windmill"] and Land.district(point) == "内城":
				continue
			if not Land.placement_error(city, type, point).is_empty():
				continue
			var level = (3 if capital else 2) if empire else (2 if capital else 1)
			city["lots"].append({"type": type, "level": level, "position": [point.x, point.y], "rotation": rng.randf_range(-.12, .12), "initial": true})
			added.append(point)
			# Short lanes connect each new district to the existing road network.
			var nearest = Vector2.ZERO
			var distance = INF
			for road in city.get("roads", []):
				for segment in range(1, road.size()):
					var a = Vector2(road[segment - 1][0], road[segment - 1][1])
					var b = Vector2(road[segment][0], road[segment][1])
					var connection = Geometry2D.get_closest_point_to_segment(point, a, b)
					if point.distance_squared_to(connection) < distance:
						distance = point.distance_squared_to(connection)
						nearest = connection
			if distance < 25 * 25 and Land.district(nearest) == Land.district(point) and lane_is_dry(city, nearest, point):
				city["roads"].append([[nearest.x, nearest.y], [point.x, point.y]])
			break
	if added.is_empty():
		return
	# Only clear vegetation under the newly established initial districts and lanes.
	var cleared: Array = city.get("cleared_trees", []).duplicate()
	city.erase("cleared_trees")
	Land.prepare_forest(city)
	for id in cleared:
		if id not in city["cleared_trees"]:
			city["cleared_trees"].append(id)
	city["prosperity"] = ("帝国都会" if capital else "帝国重镇") if empire else ("繁华王都" if capital else ("荒漠城镇" if remote else "兴旺城镇"))
	var capacity = 800
	for lot in city["lots"]:
		if lot["type"] == "housing":
			capacity += 400 * int(lot["level"])
		elif lot["type"] == "village":
			capacity += 600 * int(lot["level"])
	city["population"] = mini(capacity, maxi(int(city["population"]), (7200 if capital else 4200) if empire else (3500 if capital else 1600)))


static func income(sim, city_id: int, result: Dictionary) -> Dictionary:
	var levels: Dictionary = {}
	for lot in sim.state["cities"][city_id]["lots"]:
		var type = str(lot["type"])
		levels[type] = int(levels.get(type, 0)) + int(lot["level"])
	result["gold"] += int(levels.get("tavern", 0)) * 8 - int(levels.get("chapel", 0)) * 2
	result["food"] -= int(levels.get("chapel", 0)) * 2
	if int(levels.get("farm", 0)) > 0:
		result["food"] += int(levels.get("windmill", 0)) * 8
	result["food"] += int(levels.get("watermill", 0)) * 12
	result["wood"] += int(levels.get("watermill", 0)) * 3
	var budget = maxi(0, int(sim.state["resources"]["wood"]))
	# Stable per-city allocation makes income previews and settlement use the same stock.
	for previous in range(city_id):
		if sim.state["cities"][previous]["owner"] == sim.state["cities"][city_id]["owner"]:
			budget = maxi(0, budget - total_level(sim, previous, "smithy") * 4)
	var processing = mini(int(levels.get("smithy", 0)) * 4, budget)
	result["wood"] -= processing
	result["iron"] += processing
	var upkeep = sim.unit_count(sim.state["cities"][city_id]["units"])
	if str(sim.state.get("policy", "")) == "military":
		upkeep = ceili(upkeep * 1.2)
	elif str(sim.state.get("policy", "")) == "garrison":
		upkeep -= floori(upkeep * .3)
	result["food"] += mini(int(levels.get("granary", 0)) * 2, upkeep)
	return result


static func defense(sim, city_id: int) -> float:
	return 1.0 + sim.building_level(city_id, "walls") * .15 + total_level(sim, city_id, "watchtower") * .06


static func total_level(sim, city_id: int, type: String) -> int:
	var total = 0
	for lot in sim.state["cities"][city_id]["lots"]:
		if lot["type"] == type:
			total += int(lot["level"])
	return total


static func effect(type: String, level: int) -> String:
	if not BUILDINGS.has(type):
		return ""
	return "%d级 · %s。" % [level, BUILDINGS[type]["role"]]


static func lane_is_dry(city: Dictionary, a: Vector2, b: Vector2) -> bool:
	for step in range(11):
		if Land.water_distance(city, a.lerp(b, step / 10.0)) < 1.0:
			return false
	return true
