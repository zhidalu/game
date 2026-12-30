extends Control
signal region_pressed(region_id: int)
const DATA = preload("res://scripts/world_data.gd").DATA
const WORLD = Vector2(4096, 2560)
var regions: Array = []
var selected_region := 0
var hovered_region := -1
var zoom := 1.0
var pan := Vector2.ZERO
var dragging := false
var political := true
var orders: Array = []
var preview: Array = []
var route_mode = false
var surface: TextureRect
var atlas: Image
var shader: ShaderMaterial
var font: Font
var regions_revision := 0
var country_label_cache_key := ""
var country_label_cache: Array[Dictionary] = []


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	font = ThemeDB.fallback_font
	atlas = load("res://assets/world/province_ids.png").get_image()
	surface = TextureRect.new()
	# The strategic overview uses a dedicated five-continent atlas. Province IDs
	# remain available as a detailed political overlay after zooming in.
	surface.texture = load("res://assets/world/terrain.svg")
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shader = ShaderMaterial.new()
	shader.shader = load("res://scripts/political_map.gdshader")
	shader.set_shader_parameter("province_ids", load("res://assets/world/province_ids.png"))
	surface.material = shader
	add_child(surface)
	surface.show_behind_parent = true
	# The old province texture was designed for a three-continent prototype.
	# Keep it loaded for compatibility, but render the strategic world with the
	# dedicated cartographic layer below.
	surface.visible = false
	resized.connect(_layout)
	_layout()


func set_regions(new_regions: Array, current_selection: int) -> void:
	regions = new_regions
	selected_region = current_selection
	regions_revision += 1
	country_label_cache_key = ""
	var colors := PackedColorArray([Color.TRANSPARENT])
	# The province texture contains 144 legacy color regions. New cities are
	# rendered as point settlements and must not overflow the shader palette.
	for region in regions.slice(0, 144):
		colors.append(owner_color(str(region["owner"])))
	while colors.size() < 145:
		colors.append(Color("#526b70"))
	shader.set_shader_parameter("palette", colors)
	shader.set_shader_parameter("selected_id", selected_region + 1)
	queue_redraw()


func owner_color(owner: String) -> Color:
	for faction in DATA["factions"]:
		if faction["id"] == owner:
			return Color(faction["color"])
	return Color("#aaa28a")


func owner_name(owner: String) -> String:
	for faction in DATA["factions"]:
		if faction["id"] == owner:
			return faction["name"]
	return "自由城邦"


func _factor() -> float:
	return minf(size.x / WORLD.x, size.y / WORLD.y) * zoom


func _origin() -> Vector2:
	return (size - WORLD * _factor()) * .5 + pan


func _layout() -> void:
	if surface == null:
		return
	if zoom <= 1.01:
		pan = Vector2.ZERO
	var extent := (WORLD * _factor() - size) * .5
	pan.x = clampf(pan.x, -maxf(0, extent.x), maxf(0, extent.x))
	pan.y = clampf(pan.y, -maxf(0, extent.y), maxf(0, extent.y))
	surface.position = _origin()
	surface.size = WORLD * _factor()
	shader.set_shader_parameter("border_pixels", 1.1 / _factor())
	shader.set_shader_parameter("detail_level", clampf((zoom - 1.0) * 2.2, 0.0, 1.0))
	shader.set_shader_parameter("political", political and zoom > 1.18)
	queue_redraw()


func _text(p: Vector2, text: String, sz: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := p - Vector2(w * .5, 0)
	draw_string_outline(font, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color("#182a2c"))
	draw_string(font, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, color)


func country_label_layout() -> Array[Dictionary]:
	var cache_key = "%d:%.3f:%.1f:%.1f:%.1f:%.1f" % [regions_revision, zoom, pan.x, pan.y, size.x, size.y]
	if cache_key == country_label_cache_key:
		return country_label_cache
	var labels: Array[Dictionary] = []
	if regions.is_empty() or zoom < 1.05 or size.x < 140 or size.y < 100:
		country_label_cache = labels
		country_label_cache_key = cache_key
		return labels
	var positions: Dictionary = {}
	for faction in DATA["factions"]:
		positions[str(faction["id"])] = {
			"name": str(faction["name"]),
			"sum": Vector2.ZERO,
			"count": 0,
			"nearest": Vector2.ZERO,
			"nearest_distance": INF
		}
	var visible_area = Rect2(Vector2.ZERO, size)
	var screen_center = size * .5
	var world_factor = _factor()
	var world_origin = _origin()
	for region in regions:
		var owner = str(region["owner"])
		if not positions.has(owner):
			continue
		positions[owner]["sum"] += Vector2(region["position"][0], region["position"][1])
		positions[owner]["count"] += 1
		var screen_position = world_origin + Vector2(region["position"][0], region["position"][1]) * world_factor
		if visible_area.has_point(screen_position):
			var distance_to_center = screen_position.distance_squared_to(screen_center)
			if distance_to_center < float(positions[owner]["nearest_distance"]):
				positions[owner]["nearest"] = screen_position
				positions[owner]["nearest_distance"] = distance_to_center
	var f = _factor()
	var origin = _origin()
	var font_size = 12 if zoom < 1.35 else (14 if zoom < 2.2 else 17)
	for info in positions.values():
		if int(info["count"]) == 0:
			continue
		# A world overview only shows major powers. Smaller states appear as the
		# player zooms in, which keeps the strategic map readable.
		var minimum_cities := 1
		if zoom < 1.3:
			minimum_cities = 10
		elif zoom < 1.65:
			minimum_cities = 7
		if int(info["count"]) < minimum_cities:
			continue
		var name = str(info["name"])
		var width = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 22
		var anchor: Vector2 = origin + info["sum"] / float(info["count"]) * f
		if zoom >= 1.55 or not visible_area.has_point(anchor):
			if is_inf(float(info["nearest_distance"])):
				continue
			anchor = info["nearest"]
		anchor += Vector2(0, -28)
		if not Rect2(Vector2(0, 40), size - Vector2(0, 80)).has_point(anchor):
			continue
		labels.append({
			"name": name,
			"center": anchor,
			"width": width,
			"height": font_size + 12,
			"font_size": font_size
		})
	var minimum = Vector2(14, 56)
	var maximum_y = maxf(minimum.y, size.y - 42)
	for label_info in labels:
		var half_width = float(label_info["width"]) * .5
		label_info["center"].x = (
			clampf(float(label_info["center"].x), minimum.x + half_width, size.x - minimum.x - half_width)
			if half_width <= (size.x - minimum.x * 2.0) * .5
			else size.x * .5
		)
		label_info["center"].y = clampf(float(label_info["center"].y), minimum.y, maximum_y)
	for iteration in range(28):
		var moved = false
		for i in range(labels.size()):
			for j in range(i + 1, labels.size()):
				var first: Dictionary = labels[i]
				var second: Dictionary = labels[j]
				var delta: Vector2 = first["center"] - second["center"]
				var overlap_x = (float(first["width"]) + float(second["width"])) * .5 + 8 - absf(delta.x)
				var overlap_y = (float(first["height"]) + float(second["height"])) * .5 + 7 - absf(delta.y)
				if overlap_x <= 0 or overlap_y <= 0:
					continue
				var sign_x = signf(delta.x) if not is_zero_approx(delta.x) else (1.0 if i % 2 == 0 else -1.0)
				var sign_y = signf(delta.y) if not is_zero_approx(delta.y) else -1.0
				if overlap_x < overlap_y:
					first["center"].x += sign_x * (overlap_x + 2) * .5
					second["center"].x -= sign_x * (overlap_x + 2) * .5
				else:
					first["center"].y += sign_y * (overlap_y + 2) * .5
					second["center"].y -= sign_y * (overlap_y + 2) * .5
				for label_info in [first, second]:
					var half_width = float(label_info["width"]) * .5
					label_info["center"].x = (
						clampf(float(label_info["center"].x), minimum.x + half_width, size.x - minimum.x - half_width)
						if half_width <= (size.x - minimum.x * 2.0) * .5
						else size.x * .5
					)
					label_info["center"].y = clampf(float(label_info["center"].y), minimum.y, maximum_y)
				moved = true
		if not moved:
			break
	var placed: Array[Dictionary] = []
	for info in labels:
		var rect = Rect2(info["center"] - Vector2(info["width"], info["height"]) * .5, Vector2(info["width"], info["height"]))
		var overlap = false
		for previous in placed:
			var previous_rect = Rect2(previous["center"] - Vector2(previous["width"], previous["height"]) * .5, Vector2(previous["width"], previous["height"]))
			if rect.grow(3).intersects(previous_rect):
				overlap = true
				break
		if not overlap and rect.position.y >= 40 and rect.end.y <= size.y - 32:
			placed.append(info)
	country_label_cache = placed
	country_label_cache_key = cache_key
	return country_label_cache


func _draw_country_labels() -> void:
	for info in country_label_layout():
		var rect = Rect2(
			Vector2(float(info["center"].x) - float(info["width"]) * .5, float(info["center"].y) - float(info["height"]) * .5),
			Vector2(float(info["width"]), float(info["height"]))
		)
		draw_rect(rect, Color("#14262bd9"))
		draw_rect(rect, Color("#ddc58c80"), false, 1.0)
		var baseline = Vector2(rect.position.x + 11, float(info["center"].y) + float(info["font_size"]) * .36)
		draw_string_outline(font, baseline, str(info["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(info["font_size"]), 3, Color("#10191b"))
		draw_string(font, baseline, str(info["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(info["font_size"]), Color("#f2e6c7"))


func _draw() -> void:
	if regions.is_empty():
		return
	var f := _factor()
	var o := _origin()
	_draw_strategic_world(o, f)
	_draw_country_labels()
	var places := [
		[Vector2(500, 610), "艾 瑟 兰"],
		[Vector2(1475, 620), "曙 光 大 陆"],
		[Vector2(2650, 650), "沙 海 大 陆"],
		[Vector2(900, 1860), "风 暴 群 岛"],
		[Vector2(3050, 1860), "翡 翠 南 陆"]
	]
	if zoom < 1.4:
		for place in places:
			_text(o + place[0] * f, place[1], 19, Color("#e3ddc3c9"))
	_draw_routes(o, f)
	for i in range(regions.size()):
		var region: Dictionary = regions[i]
		var capital: bool = region.get("type", "town") == "capital"
		# The strategic overview prioritizes capitals and major powers. Local
		# towns appear after zooming in, preventing hundreds of dots at once.
		if zoom < 1.28 and not capital and i != selected_region and i != hovered_region:
			continue
		if zoom < 1.55 and not capital and i % 2 == 1 and i != selected_region and i != hovered_region:
			continue
		var p := o + Vector2(region["position"][0], region["position"][1]) * f
		if not Rect2(Vector2(-30, -30), size + Vector2(60, 60)).has_point(p):
			continue
		var s := 5.5 if capital else 3.3
		if i == selected_region:
			draw_arc(p, s + 7, 0, TAU, 32, Color("#f7d580"), 2, true)
		draw_circle(p + Vector2(1, 2), s + 2, Color("#152d33"))
		draw_circle(p, s + 1, Color("#f4e0ae"))
		draw_circle(p, s, owner_color(region["owner"]).darkened(.32))
		if zoom > 1.55:
			draw_rect(Rect2(p + Vector2(-4, -5), Vector2(8, 5)), Color("#f5e0b2"))
			for battlement in [-4.0, 0.0, 4.0]:
				draw_line(
					p + Vector2(battlement, -6), p + Vector2(battlement, -3), Color("#f5e0b2"), 2
				)
		if capital:
			draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), Color("#fff0bd"), 2, true)
			draw_line(p + Vector2(0, -3), p + Vector2(0, 3), Color("#fff0bd"), 2, true)
		if zoom > 2.45 or i == selected_region or i == hovered_region:
			_text(p + Vector2(0, 18), region["name"], 13 if capital else 12, Color("#fff0d0"))
	draw_string(
		font,
		Vector2(size.x - 320, 25),
		"滚轮缩放  ·  右键拖动  ·  M 切换地形  ·  Home 全图",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		11,
		Color("#adbfba")
	)
	draw_rect(Rect2(0, size.y - 31, size.x, 31), Color("#14252aee"))
	draw_string(
		font,
		Vector2(16, size.y - 11),
		" %d大陆  ·  %d国  ·  %d城   |   %s" % [DATA["continents"].size(), DATA["factions"].size(), regions.size(), ("选择目标城池规划路线" if route_mode else "点击城池或辖区进入城市")],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		12,
		Color("#e4dbc7")
	)
	if hovered_region >= 0:
		var r: Dictionary = regions[hovered_region]
		var text := "%s  ·  %s  ·  %s" % [r["name"], owner_name(r["owner"]), r["terrain"]]
		draw_style_box(_tooltip_style(), Rect2(14, 48, 340, 34))
		draw_string(
			font, Vector2(26, 71), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f2e0b9")
		)


func _map_polygon(points: Array, origin: Vector2, factor: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(origin + Vector2(point[0], point[1]) * factor)
	return result


func _draw_strategic_world(origin: Vector2, factor: float) -> void:
	# A restrained parchment-and-sea palette gives the overview a clear visual
	# hierarchy. Each continent has a distinct silhouette and terrain bands.
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0b2b3b"))
	var continents := [
		[[[150,260],[270,170],[430,150],[570,190],[700,145],[850,230],[915,360],[870,490],[910,620],[825,740],[850,865],[760,980],[610,1060],[460,1035],[330,1090],[205,1010],[115,900],[145,760],[90,620],[140,485],[105,360]], Color("#7f9d78")],
		[[[1080,260],[1210,165],[1380,125],[1515,180],[1650,135],[1810,235],[1880,365],[1845,510],[1900,635],[1810,760],[1745,900],[1580,1015],[1400,980],[1250,1040],[1100,945],[1050,790],[1085,650],[1030,510]], Color("#8aa381")],
		[[[2190,255],[2340,165],[2505,180],[2665,130],[2820,210],[2995,190],[3140,310],[3185,455],[3115,590],[3155,720],[3035,825],[2965,980],[2795,1050],[2630,1020],[2490,1080],[2335,1010],[2220,900],[2150,760],[2190,620],[2130,475]], Color("#8b9b79")],
		[[[190,1515],[320,1415],[500,1380],[660,1420],[820,1360],[1010,1440],[1190,1400],[1360,1510],[1480,1660],[1450,1810],[1510,1950],[1400,2100],[1250,2210],[1090,2300],[920,2260],[760,2330],[585,2280],[430,2320],[270,2220],[175,2080],[210,1920],[120,1770]], Color("#829b76")],
		[[[2250,1510],[2390,1410],[2560,1380],[2710,1430],[2880,1370],[3040,1450],[3220,1410],[3420,1490],[3560,1600],[3700,1720],[3740,1880],[3680,2030],[3560,2120],[3460,2260],[3290,2290],[3130,2370],[2950,2320],[2780,2390],[2610,2300],[2450,2320],[2320,2210],[2240,2070],[2290,1910],[2220,1730]], Color("#879d78")]
	]
	for continent in continents:
		var poly := _map_polygon(continent[0], origin, factor)
		var shadow := PackedVector2Array()
		for point in poly:
			shadow.append(point + Vector2(0, 7))
		draw_colored_polygon(shadow, Color("#061c28aa"))
		draw_colored_polygon(poly, continent[1])
		draw_polyline(poly, Color("#c5c69e"), 2.2, true)
		# Subtle contour lines make the land feel geographic without adding noise.
		for y in range(230, 2350, 95):
			var line := PackedVector2Array([origin + Vector2(90, y) * factor, origin + Vector2(3850, y + 18) * factor])
			draw_polyline(line, Color("#d5d2a555"), 1.0, true)
	# Mountain chains and rivers are shared visual landmarks.
	var mountain_lines = [[[250,720],[360,650],[470,710],[590,625],[700,690]], [[1200,720],[1320,640],[1450,700],[1580,610],[1730,680]], [[2380,650],[2520,560],[2650,650],[2800,550],[2980,630]], [[400,1870],[560,1770],[720,1850],[900,1740],[1090,1840]], [[2500,1870],[2700,1770],[2900,1860],[3120,1750],[3400,1840]]]
	for chain in mountain_lines:
		draw_polyline(_map_polygon(chain, origin, factor), Color("#526b61aa"), 9.0 * factor, true)
		draw_polyline(_map_polygon(chain, origin + Vector2(0, -5), factor), Color("#d6d0ac88"), 2.0 * factor, true)
	var rivers = [[[300,300],[420,470],[380,650],[520,820],[610,1000]], [[1200,250],[1370,420],[1330,600],[1490,780],[1600,950]], [[2300,300],[2490,460],[2450,650],[2700,830],[2880,1010]], [[300,1500],[460,1700],[430,1900],[650,2150]], [[2400,1500],[2620,1680],[2580,1900],[2900,2200]]]
	for river in rivers:
		draw_polyline(_map_polygon(river, origin, factor), Color("#4b8ca0aa"), 5.0 * factor, true)


func _tooltip_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#182c32ef")
	return style


func _find_region(point: Vector2) -> int:
	var world: Vector2 = (point - _origin()) / _factor()
	if not Rect2(Vector2.ZERO, WORLD).has_point(world):
		return -1
	# Cities beyond the legacy province texture are selectable by their map
	# marker. Use screen-space distance so this remains reliable at every zoom.
	var nearest := -1
	var nearest_distance := INF
	var marker_radius := clampf(16.0 / maxf(zoom, 1.0), 7.0, 18.0)
	for i in range(regions.size()):
		var city_world := Vector2(regions[i]["position"][0], regions[i]["position"][1])
		var distance := city_world.distance_to(world)
		if distance < marker_radius and distance < nearest_distance:
			nearest = i
			nearest_distance = distance
	if nearest >= 144:
		return nearest
	if nearest >= 0 and nearest_distance < marker_radius * 0.72:
		return nearest
	return roundi(atlas.get_pixel(int(world.x), int(world.y)).r * 255) - 1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
			accept_event()
		elif (
			event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			var world: Vector2 = (event.position - _origin()) / _factor()
			zoom = clampf(
				zoom * (1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), 1, 4.5
			)
			pan = event.position - world * _factor() - (size - WORLD * _factor()) * .5
			_layout()
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var id := _find_region(event.position)
			if id >= 0:
				region_pressed.emit(id)
			accept_event()
	elif event is InputEventMouseMotion:
		if dragging:
			pan += event.relative
			_layout()
		hovered_region = _find_region(event.position)
		shader.set_shader_parameter("hover_id", hovered_region + 1)
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			political = not political
			shader.set_shader_parameter("political", political)
			queue_redraw()
		if event.keycode == KEY_HOME:
			zoom = 1
			pan = Vector2.ZERO
			_layout()


func set_orders(new_orders: Array, route: Array = []) -> void:
	orders = new_orders
	preview = route
	queue_redraw()


func _draw_route(
	points: Array, o: Vector2, f: float, color: Color, width: float
) -> PackedVector2Array:
	var line = _route_points(points, o, f)
	if line.size() > 1:
		draw_polyline(line, Color("#10262dc0"), width + 2, true)
		draw_polyline(line, color, width, true)
	return line


func _route_points(points: Array, o: Vector2, f: float) -> PackedVector2Array:
	var line = PackedVector2Array()
	for point in points:
		line.append(o + Vector2(point[0], point[1]) * f)
	return line


func _draw_dashed_route(line: PackedVector2Array, color: Color, width: float) -> void:
	var travelled = 0.0
	for index in range(1, line.size()):
		var start = line[index - 1]
		var finish = line[index]
		var length = start.distance_to(finish)
		if length < .1:
			continue
		var direction = (finish - start) / length
		var offset = 0.0
		while offset < length:
			var phase = fposmod(travelled + offset, 14.0)
			var drawing = phase < 8.0
			var dash_end = minf(length, offset + (8.0 - phase if drawing else 14.0 - phase))
			if drawing:
				var dash_start = start + direction * offset
				var dash_finish = start + direction * dash_end
				draw_line(dash_start, dash_finish, Color("#10262dc0"), width + 2, true)
				draw_line(dash_start, dash_finish, color, width, true)
			offset = maxf(dash_end, offset + .001)
		travelled += length


func _draw_routes(o: Vector2, f: float) -> void:
	if not preview.is_empty():
		var line = _draw_route(preview, o, f, Color("#f5d381"), 2.4)
		if line.size() > 0:
			draw_circle(line[-1], 6, Color("#ffe0a0"))
	for order in orders:
		if order["status"] == "done":
			continue
		var route_color = Color("#8bd7d7") if order["sea"] else Color("#e3bc6d")
		var line = _route_points(order["points"], o, f) if order["sea"] else _draw_route(order["points"], o, f, route_color, 1.8)
		if order["sea"]:
			_draw_dashed_route(line, route_color, 2.2)
		if line.size() < 2:
			continue
		var length = 0.0
		for i in range(1, line.size()):
			length += line[i - 1].distance_to(line[i])
		var progress = clampf(float(order["elapsed"]) / maxf(.001, float(order["duration"])), 0, 1) * length
		var position = line[0]
		for i in range(1, line.size()):
			var segment = line[i - 1].distance_to(line[i])
			if progress <= segment:
				position = line[i - 1].lerp(line[i], progress / maxf(.001, segment))
				break
			progress -= segment
			position = line[i]
		if order["status"] == "battle":
			position = line[-1]
		draw_circle(position, 9, Color("#14353b"))
		var direction = (line[-1] - line[-2]).normalized()
		if direction.length_squared() > .001:
			var tip = line[-1] - direction * 9
			var normal = direction.orthogonal()
			draw_colored_polygon(PackedVector2Array([tip, tip - direction * 8 + normal * 4, tip - direction * 8 - normal * 4]), route_color)
		if order["sea"]:
			draw_colored_polygon(
				PackedVector2Array(
					[
						position + Vector2(-6, 1),
						position + Vector2(6, 1),
						position + Vector2(3, 5),
						position + Vector2(-3, 5)
					]
				),
				Color("#ffe1ab")
			)
			draw_line(
				position + Vector2(0, 1), position + Vector2(0, -7), Color("#ffe1ab"), 1.5, true
			)
			draw_colored_polygon(
				PackedVector2Array(
					[position + Vector2(1, -7), position + Vector2(1, 0), position + Vector2(6, 0)]
				),
				Color("#a8d5d0")
			)
		else:
			draw_line(
				position + Vector2(-2, 5), position + Vector2(-2, -6), Color("#ffe1ab"), 2, true
			)
			draw_colored_polygon(
				PackedVector2Array(
					[
						position + Vector2(-2, -6),
						position + Vector2(6, -3),
						position + Vector2(-2, 0)
					]
				),
				Color("#ffe1ab")
			)
		if zoom >= 1.25:
			_text(
				position + Vector2(0, 21),
				"交战中" if order["status"] == "battle" else "%d 秒" % ceili(maxf(0, float(order["duration"]) - float(order["elapsed"]))),
				11,
				Color("#f6eacb")
			)
