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


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	font = ThemeDB.fallback_font
	atlas = load("res://assets/world/province_ids.png").get_image()
	surface = TextureRect.new()
	surface.texture = load("res://assets/world/terrain.jpg")
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shader = ShaderMaterial.new()
	shader.shader = load("res://scripts/political_map.gdshader")
	shader.set_shader_parameter("province_ids", load("res://assets/world/province_ids.png"))
	surface.material = shader
	add_child(surface)
	surface.show_behind_parent = true
	resized.connect(_layout)
	_layout()


func set_regions(new_regions: Array, current_selection: int) -> void:
	regions = new_regions
	selected_region = current_selection
	var colors := PackedColorArray([Color.TRANSPARENT])
	for region in regions:
		colors.append(owner_color(str(region["owner"])))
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
	queue_redraw()


func _text(p: Vector2, text: String, sz: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := p - Vector2(w * .5, 0)
	draw_string_outline(font, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color("#182a2c"))
	draw_string(font, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, color)


func _draw() -> void:
	if regions.is_empty():
		return
	var f := _factor()
	var o := _origin()
	if zoom > 1.35 and zoom < 3.2:
		for faction in DATA["factions"]:
			var center := Vector2.ZERO
			var count := 0
			for region in regions:
				if region["owner"] == faction["id"]:
					center += Vector2(region["position"][0], region["position"][1])
					count += 1
			if count > 0:
				_text(
					o + center / float(count) * f + Vector2(0, -50),
					faction["name"],
					20,
					Color("#f2e5c3b8")
				)
	var places := [
		[Vector2(640, 1250), "艾 瑟 兰"],
		[Vector2(2600, 660), "曙 光 大 陆"],
		[Vector2(3050, 1950), "沙 海 大 陆"],
		[Vector2(2000, 1580), "碎 星 洋"],
		[Vector2(1620, 450), "北 境 海 峡"]
	]
	if zoom < 1.4:
		for place in places:
			_text(o + place[0] * f, place[1], 19, Color("#e3ddc3c9"))
	_draw_routes(o, f)
	for i in range(regions.size()):
		var region: Dictionary = regions[i]
		var p := o + Vector2(region["position"][0], region["position"][1]) * f
		if not Rect2(Vector2(-30, -30), size + Vector2(60, 60)).has_point(p):
			continue
		var capital: bool = region.get("type", "town") == "capital"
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
		if zoom > 1.75 or i == selected_region or i == hovered_region:
			_text(p + Vector2(0, 18), region["name"], 13 if capital else 12, Color("#fff0d0"))
	draw_rect(Rect2(0, 0, size.x, 38), Color("#14252add"))
	draw_string(
		font,
		Vector2(16, 25),
		"万国海图   /   %s" % ("政治疆域" if political else "自然地理"),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		14,
		Color("#e6d5b0")
	)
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
		"三大陆  ·  30 国  ·  144 城   |   %s" % ("选择目标城池规划路线" if route_mode else "点击城池或辖区进入城市"),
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


func _tooltip_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#182c32ef")
	return style


func _find_region(point: Vector2) -> int:
	var world: Vector2 = (point - _origin()) / _factor()
	if not Rect2(Vector2.ZERO, WORLD).has_point(world):
		return -1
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
	var line = PackedVector2Array()
	for point in points:
		line.append(o + Vector2(point[0], point[1]) * f)
	if line.size() > 1:
		draw_polyline(line, Color("#10262dc0"), width + 2, true)
		draw_polyline(line, color, width, true)
	return line


func _draw_routes(o: Vector2, f: float) -> void:
	if not preview.is_empty():
		var line = _draw_route(preview, o, f, Color("#f5d381"), 2.4)
		if line.size() > 0:
			draw_circle(line[-1], 6, Color("#ffe0a0"))
	for order in orders:
		if order["status"] == "done":
			continue
		var line = _draw_route(
			order["points"], o, f, Color("#83d4d5") if order["sea"] else Color("#e3bc6d"), 1.8
		)
		if line.size() < 2:
			continue
		var length = 0.0
		for i in range(1, line.size()):
			length += line[i - 1].distance_to(line[i])
		var progress = clampf(float(order["elapsed"]) / float(order["duration"]), 0, 1) * length
		var position = line[0]
		for i in range(1, line.size()):
			var segment = line[i - 1].distance_to(line[i])
			if progress <= segment:
				position = line[i - 1].lerp(line[i], progress / maxf(.001, segment))
				break
			progress -= segment
			position = line[i]
		draw_circle(position, 9, Color("#14353b"))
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
		_text(
			position + Vector2(0, 21),
			"%d 秒" % ceili(maxf(0, float(order["duration"]) - float(order["elapsed"]))),
			11,
			Color("#f6eacb")
		)
