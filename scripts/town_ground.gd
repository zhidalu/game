extends RefCounted

const Land = preload("res://scripts/settlement_land.gd")
const SIZE = 384
const EXTENT = 132.0


static func terrain_mask(city: Dictionary) -> ImageTexture:
	var image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	image.fill(Color.BLACK)
	for job in city.get("jobs", []):
		if job["kind"] == "clearing":
			var point = Vector2(job["position"][0], job["position"][1])
			paint(image, point, point, 8, false, false)
	for lot in city["lots"]:
		var type: String = lot.get("planned_type", lot["type"])
		if type == "empty":
			continue
		var center = Vector2(lot["position"][0], lot["position"][1])
		var radius = Land.radius(type) * .94
		paint(image, center, center, radius, false, type in ["market", "hall"])
		var nearest = nearest_street(city, center)
		if nearest.is_finite() and center.distance_to(nearest) < radius + 12:
			paint(image, center, nearest, .55, true, Land.district(center) == "内城")
	for road in city.get("roads", []):
		for index in range(1, road.size()):
			var a = Vector2(road[index - 1][0], road[index - 1][1])
			var b = Vector2(road[index][0], road[index][1])
			paint(image, a, b, 1.6, true, Land.district((a + b) * .5) == "内城")
	return ImageTexture.create_from_image(image)


static func nearest_street(city: Dictionary, center: Vector2) -> Vector2:
	var nearest = Vector2.INF
	var distance = INF
	for road in city.get("roads", []):
		for index in range(1, road.size()):
			var a = Vector2(road[index - 1][0], road[index - 1][1])
			var b = Vector2(road[index][0], road[index][1])
			var candidate = Geometry2D.get_closest_point_to_segment(center, a, b)
			if Land.district(candidate) != Land.district(center):
				continue
			if center.distance_squared_to(candidate) < distance:
				nearest = candidate
				distance = center.distance_squared_to(candidate)
	return nearest


static func paint(
	image: Image, a: Vector2, b: Vector2, radius: float, road: bool, paved: bool
) -> void:
	var scale_value = SIZE / (EXTENT * 2.0)
	var padding = radius + 1.5
	var minimum = ((a.min(b) - Vector2.ONE * padding + Vector2.ONE * EXTENT) * scale_value).floor()
	var maximum = ((a.max(b) + Vector2.ONE * padding + Vector2.ONE * EXTENT) * scale_value).ceil()
	for y in range(maxi(0, int(minimum.y)), mini(SIZE, int(maximum.y) + 1)):
		for x in range(maxi(0, int(minimum.x)), mini(SIZE, int(maximum.x) + 1)):
			var point = Vector2(x + .5, y + .5) / scale_value - Vector2.ONE * EXTENT
			var nearest = Geometry2D.get_closest_point_to_segment(point, a, b) if road else a
			var distance = point.distance_to(nearest)
			var irregularity = sin(point.x * 1.2 + sin(point.y * .7)) * .18
			var weight = 1.0 - smoothstep(radius * .65, radius + .8, distance + irregularity)
			if weight <= 0:
				continue
			var value = image.get_pixel(x, y)
			if road:
				value.g = maxf(value.g, weight)
			else:
				value.r = maxf(value.r, weight * .8)
			if paved:
				value.b = maxf(value.b, weight)
			image.set_pixel(x, y, value)
