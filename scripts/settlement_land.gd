extends RefCounted

const LIMIT = 67.0
const INNER_BOUNDARY = [
	Vector2(-25, -17),
	Vector2(-17, -30),
	Vector2(10, -29),
	Vector2(24, -17),
	Vector2(25, 8),
	Vector2(14, 23),
	Vector2(-11, 24),
	Vector2(-27, 10)
]
const GATES = [Vector2(-6.4, 23.8), Vector2(23.5, 10), Vector2(-25.6, -9)]
const INITIAL_POSITIONS = [
	[-4, -11],
	[-11, 2],
	[-5, 8],
	[-19, 38],
	[6, 3],
	[12, -8],
	[-36, -7],
	[38, -21],
	[18, 10],
	[-19, -18],
	[25, 21],
	[6, 33]
]


static func river_center(z: float) -> float:
	return 39.0 + sin(z * .045) * 5.0 + sin(z * .11) * 1.3


static func shore_z(x: float) -> float:
	return 42.0 + sin(x * .065) * 3.4 + sin(x * .17) * .9


static func water_distance(city: Dictionary, point: Vector2) -> float:
	var distance = 1000.0
	if city.get("coastal", false):
		distance = shore_z(point.x) - point.y
	if city.get("river_access", false):
		distance = minf(distance, absf(point.x - river_center(point.y)) - 6.0)
	return distance


static func height(city: Dictionary, point: Vector2) -> float:
	var seed_value = float(city["position"][0]) * .002
	var broad = sin(point.x * .048 + seed_value) * 1.35 + cos(point.y * .058) * 1.1
	var ridge = 13.0 * exp(-pow((point.x + 35) / 17.0, 2) - pow((point.y + 37) / 25.0, 2))
	ridge += 10.0 * exp(-pow((point.x - 35) / 21.0, 2) - pow((point.y + 41) / 15.0, 2))
	var center = 1.0 - exp(-point.length_squared() / 300.0)
	var elevation = (
		1.65 + broad * center + ridge + sin(point.x * .19) * sin(point.y * .14) * .2 * center
	)
	var bank = water_distance(city, point)
	var distant = smoothstep(76.0, 155.0, maxf(absf(point.x), absf(point.y)))
	elevation += (
		distant
		* (
			14.0
			+ sin(point.x * .025 + seed_value) * cos(point.y * .029) * 10.0
			+ sin(point.x * .05) * 4.0
		)
	)
	if bank < 10.0:
		elevation = lerpf(-1.5, elevation, smoothstep(-2.0, 10.0, bank))
	return elevation


static func radius(type: String) -> float:
	return (
		{
			"hall": 4.8,
			"chapel": 4.5, "tavern": 5.0, "smithy": 4.5, "windmill": 4.8,
			"watermill": 4.5, "archery": 5.5, "watchtower": 3.8, "granary": 4.8,
			"housing": 5.8,
			"village": 7.8,
			"farm": 7.0,
			"market": 6.2,
			"lumber": 3.7,
			"mine": 4.0,
			"barracks": 6.4,
			"walls": 3.4,
			"shipyard": 5.8,
			"road": .6
		}
		. get(type, 3.5)
	)


static func district(point: Vector2) -> String:
	return (
		"内城" if Geometry2D.is_point_in_polygon(point, PackedVector2Array(INNER_BOUNDARY)) else "外城"
	)


static func wall_distance(point: Vector2, city: Dictionary = {}) -> float:
	var distance = INF
	for boundary in boundaries(city, true):
		for i in range(boundary.size()):
			var a: Vector2 = boundary[i]
			var b: Vector2 = boundary[(i + 1) % boundary.size()]
			var closest = Geometry2D.get_closest_point_to_segment(point, a, b)
			if not city.is_empty() and water_distance(city, closest) < 2:
				continue
			distance = minf(distance, point.distance_to(closest))
	return distance


static func prepare(city: Dictionary) -> void:
	city["expansion_stage"] = int(city.get("expansion_stage", 0))
	if not city.has("river_access"):
		city["river_access"] = false
	for i in range(city["lots"].size()):
		var lot: Dictionary = city["lots"][i]
		if not lot.has("position"):
			lot["position"] = INITIAL_POSITIONS[i % INITIAL_POSITIONS.size()].duplicate()
			lot["rotation"] = float([0, -.18, .22, .15, -.12, .1][i % 6])
			if lot["type"] == "shipyard":
				lot["position"] = [5, shore_z(5) - 4]
	if city.get("free_layout", false):
		prepare_districts(city)
		return
	city["free_layout"] = true
	city["roads"] = [
		[[0, -14], [1, 0], [-2, 15], [-9, 29], [-22, 39]],
		[[1, 0], [17, 4], [30, 18], [34, 30]],
		[[-2, 15], [-19, 20], [-31, 26]],
		[[1, 0], [-17, -8], [-30, -10]]
	]
	city["lots"].append({"type": "village", "level": 1, "position": [-31, 28], "rotation": .26})
	city["lots"].append({"type": "farm", "level": 1, "position": [-43, 16], "rotation": -.28})
	city["lots"].append({"type": "housing", "level": 1, "position": [15, 10], "rotation": -.3})
	for point in [[7, 14], [4, -22], [14, -17], [-17, -16], [-15, 12]]:
		city["lots"].append(
			{"type": "housing", "level": 1, "position": point, "rotation": float(point[0]) * .025}
		)
	prepare_districts(city)


static func prepare_districts(city: Dictionary) -> void:
	if city.get("district_layout", false):
		return
	# Larger functional districts keep their lot indices, levels and construction jobs.
	for index in range(city["lots"].size()):
		var lot: Dictionary = city["lots"][index]
		var type: String = lot.get("planned_type", lot["type"])
		if type == "empty":
			continue
		var origin = Vector2(lot["position"][0], lot["position"][1])
		if placement_error(city, type, origin, index).is_empty():
			continue
		var best = Vector2.INF
		var best_distance = INF
		for z in range(-58, 59, 3):
			for x in range(-58, 59, 3):
				var candidate = Vector2(x, z)
				var distance = origin.distance_squared_to(candidate)
				if (
					distance < best_distance
					and placement_error(city, type, candidate, index).is_empty()
				):
					best = candidate
					best_distance = distance
		if best != Vector2.INF:
			lot["position"] = [best.x, best.y]
	city["district_layout"] = true


static func placement_error(
	city: Dictionary, type: String, point: Vector2, ignored: int = -1
) -> String:
	var footprint = radius(type)
	if absf(point.x) + footprint > limit(city) or absf(point.y) + footprint > limit(city):
		return "已超出本城辖区。"
	var bank = water_distance(city, point)
	if wall_distance(point, city) < footprint + 1.0:
		return "建筑占地压到城墙，请移到内城或外城的空地。"
	if bank < 1.0:
		return "建筑需要放在陆地上。"
	if type == "watermill":
		if not city.get("river_access", false) or absf(point.x - river_center(point.y)) - 6.0 > 8.0:
			return "水磨坊需要建在大河岸边。"
	elif type == "shipyard":
		if not city.get("coastal", false) and not city.get("river_access", false):
			return "港口只能建在海岸或可通航的大河岸边。"
		if bank > 7.0:
			return "请将港口移到岸边，绿色预览表示可以建设。"
	elif bank < footprint * .75:
		return "建筑占地与水域重叠。"
	var elevation = height(city, point)
	for offset in [
		Vector2(footprint, 0), Vector2(-footprint, 0), Vector2(0, footprint), Vector2(0, -footprint)
	]:
		if absf(height(city, point + offset) - elevation) > 2.0:
			return "这里的坡度过大，请选择较平缓的位置。"
	for i in range(city["lots"].size()):
		if i == ignored:
			continue
		var lot: Dictionary = city["lots"][i]
		if (
			lot["type"] == "empty"
			and not city["jobs"].any(
				func(job): return job["kind"] == "building" and int(job["lot"]) == i
			)
		):
			continue
		var other = Vector2(lot["position"][0], lot["position"][1])
		if point.distance_to(other) < footprint + radius(lot.get("planned_type", lot["type"])) + .8:
			return "建筑占地与现有建筑或工地重叠。"
	return ""


static func limit(city: Dictionary) -> float:
	return [67.0, 91.0, 115.0][clampi(int(city.get("expansion_stage", 0)), 0, 2)]


static func boundaries(city: Dictionary, pending: bool = false) -> Array:
	var result: Array = [INNER_BOUNDARY]
	var stage = int(city.get("expansion_stage", 0))
	if pending:
		for job in city.get("jobs", []):
			if job["kind"] == "expansion":
				stage = maxi(stage, int(job["stage"]))
	for i in range(stage):
		var r = 73.0 + i * 24.0
		result.append(
			[
				Vector2(-r + 5, -r),
				Vector2(r - 5, -r),
				Vector2(r, -r + 5),
				Vector2(r, r - 5),
				Vector2(r - 5, r),
				Vector2(-r + 5, r),
				Vector2(-r, r - 5),
				Vector2(-r, -r + 5)
			]
		)
	return result


static func gates(city: Dictionary, pending: bool = false) -> Array:
	var result: Array = GATES.duplicate()
	for boundary in boundaries(city, pending).slice(1):
		var r = absf(boundary[0].y)
		result.append_array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])
	return result


static var forest_cache: Dictionary = {}


static func forest(city: Dictionary) -> Array:
	var key = str(city["position"])
	if forest_cache.has(key):
		return forest_cache[key]
	var rng = RandomNumberGenerator.new()
	rng.seed = int(city["position"][0]) * 913 + int(city["position"][1])
	var result: Array = []
	var spacing = 6.5 if city["terrain"] == "森林" else 8.5
	for z in range(-15, 16):
		for x in range(-15, 16):
			var point = Vector2(
				x * spacing + rng.randf_range(-2, 2), z * spacing + rng.randf_range(-2, 2)
			)
			if point.length() < 19 or water_distance(city, point) < 3:
				continue
			if city["terrain"] == "沙漠" and rng.randf() < .85:
				continue
			result.append(
				{
					"id": "%d_%d" % [x, z],
					"point": point,
					"scale": rng.randf_range(1.8, 3.0),
					"rotation": rng.randf_range(-PI, PI)
				}
			)
	forest_cache[key] = result
	return result


static func prepare_forest(city: Dictionary) -> void:
	if city.has("cleared_trees"):
		return
	city["cleared_trees"] = []
	for tree in forest(city):
		var point: Vector2 = tree["point"]
		var clear = wall_distance(point, city) < 2.5
		for lot in city["lots"]:
			if lot["type"] == "empty" and not lot.has("planned_type"):
				continue
			var center = Vector2(lot["position"][0], lot["position"][1])
			if point.distance_to(center) < radius(lot.get("planned_type", lot["type"])) + 2:
				clear = true
		for road in city.get("roads", []):
			for i in range(1, road.size()):
				var a = Vector2(road[i - 1][0], road[i - 1][1])
				var b = Vector2(road[i][0], road[i][1])
				if point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < 3:
					clear = true
		if clear:
			city["cleared_trees"].append(tree["id"])


static func trees_in(city: Dictionary, point: Vector2, footprint: float) -> Array:
	var result: Array = []
	var cleared = {}
	for id in city.get("cleared_trees", []):
		cleared[id] = true
	for tree in forest(city):
		if not cleared.has(tree["id"]) and point.distance_to(tree["point"]) < footprint + 1.2:
			result.append(tree["id"])
	return result


static func construction_error(
	city: Dictionary, type: String, point: Vector2, ignored: int = -1
) -> String:
	var error = placement_error(city, type, point, ignored)
	if not error.is_empty():
		return error
	var count = trees_in(city, point, radius(type)).size()
	if count > 0:
		return "占地内有 %d 棵树，请先选择伐木开荒，清理完成后再建设。" % count
	return ""
