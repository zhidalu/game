extends Node3D

const Simulation = preload("res://scripts/kingdom_sim.gd")
const RealmMap = preload("res://scripts/realm_map.gd")
const Settlement = preload("res://scripts/settlement_scene.gd")
var sim: RefCounted
var mode = "world"
var city_id = 0
var selected_lot = -1
var selected_building_type = ""
var route_supply_label: Label
var placement_has_ground = false
var city_tab = "overview"
var route_source = -1
var route_target = -1
var route_preview: Dictionary = {}
var allocations: Array = []
var active_battle: Dictionary = {}
var last_stage = ""
var root_ui: Control
var map: Control
var viewport_container: SubViewportContainer
var viewport: SubViewport
var scene: Node3D
var scene_input: Control
var sidebar: VBoxContainer
var sidebar_scroll: ScrollContainer
var section_title: Label
var section_subtitle: Label
var footer: HBoxContainer
var status_label: Label
var metric_labels: Dictionary = {}
var date_label: Label
var job_labels: Array = []
var battle_bars: Array = []
var build_type = ""
var build_rotation = 0.0
var build_point = Vector2.ZERO
var road_start: Dictionary = {}
var panning = false
var orbiting = false
var left_drag_start = Vector2.ZERO
var left_drag_active = false
var left_dragging = false
const DRAG_THRESHOLD = 6.0
var ui_clock = 0.0
var save_clock = 0.0
var previous_revision = -1
var market_open = false
var market_nation = ""
var market_resource = "wood"
var market_amount = 20
var market_tariff = 10
var national_tax_rate = 20
var market_quote_label: Label
var build_category = "all"
var save_window: Window
var save_list: VBoxContainer
var save_status: Label
var delete_slot_dialog: ConfirmationDialog
var pending_delete_slot := 0
var battle_result_overlay: Control
var battle_result_order_id := -1
var header_panel: PanelContainer
var heading_panel: PanelContainer
var map_frame: PanelContainer
var sidebar_panel: PanelContainer
var footer_panel: PanelContainer
var sidebar_toggle: Button
var header_manage_button: Button
var sidebar_visible := false
var compact_layout := false
var previous_compact_layout := false
var header_identity: Control
var header_metric_columns: Array[Control] = []
var header_spacer: Control
var header_time_box: Control
var header_actions: HBoxContainer


func _ready() -> void:
	sim = Simulation.new()
	city_id = int(sim.state["selected"])
	make_interface()
	DisplayServer.window_set_min_size(Vector2i(1100, 700))
	sidebar_visible = false
	show_world()
	DisplayServer.window_set_title("边境王冠 · 拓建与开荒")


func panel(parent: Control, rect: Rect2, color: Color = Color("#171d1c")) -> PanelContainer:
	var element = PanelContainer.new()
	element.position = rect.position
	element.size = rect.size
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#3b504e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, .30)
	style.shadow_size = 12
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	element.add_theme_stylebox_override("panel", style)
	parent.add_child(element)
	return element


func label(
	parent: Node, text: String, size: int = 14, color: Color = Color("#e7dfca"), wrap: bool = false
) -> Label:
	var value = Label.new()
	value.text = text
	value.add_theme_font_size_override("font_size", size)
	value.add_theme_color_override("font_color", color)
	if wrap:
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(value)
	return value


func button(parent: Node, text: String, callback: Callable, accent: bool = false) -> Button:
	var value = Button.new()
	value.text = text
	value.custom_minimum_size = Vector2(0, 40)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.add_theme_font_size_override("font_size", 13)
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#b38b52") if accent else Color("#26383a")
	style.border_color = Color("#e2c98c") if accent else Color("#45605f")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	value.add_theme_stylebox_override("normal", style)
	var hover = style.duplicate()
	hover.bg_color = style.bg_color.lightened(.14)
	value.add_theme_stylebox_override("hover", hover)
	var pressed = style.duplicate()
	pressed.bg_color = style.bg_color.darkened(.12)
	value.add_theme_stylebox_override("pressed", pressed)
	var disabled = style.duplicate()
	disabled.bg_color = Color("#272c2a")
	disabled.border_color = Color("#45463e")
	value.add_theme_stylebox_override("disabled", disabled)
	value.pressed.connect(callback)
	parent.add_child(value)
	return value


func row(parent: Node, separation: int = 10) -> HBoxContainer:
	var value = HBoxContainer.new()
	value.add_theme_constant_override("separation", separation)
	parent.add_child(value)
	return value


func column(parent: Node, separation: int = 9) -> VBoxContainer:
	var value = VBoxContainer.new()
	value.add_theme_constant_override("separation", separation)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(value)
	return value


func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func make_interface() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	root_ui = Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root_ui)
	var background = ColorRect.new()
	background.color = Color("#0b1215")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.add_child(background)
	header_panel = panel(root_ui, Rect2(18, 14, 1404, 64), Color("#172527"))
	var header = header_panel
	var header_row = row(header, 24)
	header_identity = column(header_row, 0)
	var identity = header_identity
	identity.custom_minimum_size.x = 196
	label(identity, "边境王冠", 20, Color("#ead8ad"))
	for item in [["gold", "国库"], ["food", "粮仓"], ["wood", "木材"], ["iron", "铁矿"]]:
		var metric_wrap = PanelContainer.new()
		metric_wrap.custom_minimum_size = Vector2(94, 42)
		var metric_style = StyleBoxFlat.new()
		metric_style.bg_color = Color("#1e3031")
		metric_style.border_color = Color("#354a48")
		metric_style.set_border_width_all(1)
		metric_style.set_corner_radius_all(5)
		metric_style.content_margin_left = 8
		metric_style.content_margin_right = 8
		metric_style.content_margin_top = 3
		metric_style.content_margin_bottom = 3
		metric_wrap.add_theme_stylebox_override("panel", metric_style)
		header_row.add_child(metric_wrap)
		var metric = column(metric_wrap, 0)
		metric.custom_minimum_size.x = 78
		header_metric_columns.append(metric)
		label(metric, item[1], 9, Color("#a7bcb3"))
		metric_labels[item[0]] = label(metric, "", 16, Color("#f0e5c9"))
	header_actions = row(header_row, 6)
	header_actions.add_theme_constant_override("separation", 6)
	header_spacer = Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header_spacer)
	header_time_box = column(header_row, 1)
	var time_box = header_time_box
	date_label = label(time_box, "", 11, Color("#d7d5c5"))
	var save_button = button(time_box, "存档管理", save_game)
	save_button.custom_minimum_size = Vector2(92, 28)
	heading_panel = panel(root_ui, Rect2(24, 94, 520, 68), Color("#132326cc"))
	var heading = heading_panel
	var heading_row = row(heading)
	var heading_text = column(heading_row, 0)
	section_title = label(heading_text, "", 20)
	section_subtitle = label(heading_text, "", 11, Color("#9fb6b0"))
	map = RealmMap.new()
	map_frame = panel(root_ui, Rect2(0, 88, 1440, 724), Color("#091013"))
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_frame.z_index = 0
	map.position = Vector2.ZERO
	map.size = Vector2(1440, 640)
	map.z_index = 1
	map.region_pressed.connect(on_region_clicked)
	root_ui.add_child(map)
	viewport_container = SubViewportContainer.new()
	viewport_container.position = Vector2.ZERO
	viewport_container.size = Vector2(1440, 640)
	viewport_container.stretch = false
	viewport_container.z_index = 1
	root_ui.add_child(viewport_container)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1440, 640)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport_container.add_child(viewport)
	scene = Settlement.new()
	viewport.add_child(scene)
	scene_input = Control.new()
	scene_input.position = viewport_container.position
	scene_input.size = viewport_container.size
	scene_input.mouse_filter = Control.MOUSE_FILTER_STOP
	scene_input.z_index = 2
	scene_input.gui_input.connect(on_scene_input)
	root_ui.add_child(scene_input)
	sidebar_panel = panel(root_ui, Rect2(0, 98, 394, 714), Color("#101b1ecc"))
	sidebar_panel.z_index = 20
	sidebar_scroll = ScrollContainer.new()
	sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar_panel.add_child(sidebar_scroll)
	sidebar = column(sidebar_scroll, 10)
	sidebar.custom_minimum_size.x = 344
	footer_panel = panel(root_ui, Rect2(18, 826, 1404, 30), Color("#101b1ecc"))
	footer_panel.z_index = 22
	footer = row(footer_panel, 12)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color("#abbfba"))
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_toggle = button(root_ui, "管理", toggle_sidebar, true)
	sidebar_toggle.z_index = 24
	sidebar_toggle.custom_minimum_size = Vector2(132, 36)
	root_ui.resized.connect(on_root_resized)
	call_deferred("layout_interface")
	update_header()


func layout_interface() -> void:
	if root_ui == null or not is_instance_valid(root_ui):
		return
	var viewport_size = root_ui.size
	var width = maxf(360.0, viewport_size.x)
	var height = maxf(300.0, viewport_size.y)
	compact_layout = width < 980.0
	if compact_layout != previous_compact_layout:
		if compact_layout:
			sidebar_visible = false
		previous_compact_layout = compact_layout
	var header_margin = 14.0 if width >= 1100.0 else 8.0
	var side_margin = 18.0 if width >= 1100.0 else 10.0
	var content_top = 72.0
	var footer_height = 28.0
	var content_height = maxf(220.0, height - content_top - footer_height - 6.0)
	var main_rect = Rect2(0, content_top, width, content_height)
	map_frame.position = main_rect.position
	map_frame.size = main_rect.size
	map.position = main_rect.position
	map.size = main_rect.size
	viewport_container.position = main_rect.position
	viewport_container.size = main_rect.size
	viewport.size = Vector2i(maxi(1, int(main_rect.size.x)), maxi(1, int(main_rect.size.y)))
	scene_input.position = main_rect.position
	scene_input.size = main_rect.size
	header_panel.position = Vector2(header_margin, 10)
	header_panel.size = Vector2(width - header_margin * 2.0, 64)
	heading_panel.position = Vector2(side_margin, 78)
	heading_panel.size = Vector2(minf(560.0, width - side_margin * 2.0), 68)
	footer_panel.position = Vector2(side_margin, height - footer_height - 4.0)
	footer_panel.size = Vector2(width - side_margin * 2.0, footer_height)
	var panel_width = minf(394.0, maxf(300.0, width - side_margin * 2.0)) if compact_layout else minf(394.0, maxf(330.0, width * .30))
	sidebar_panel.position = Vector2(width - panel_width - side_margin, content_top + 8.0)
	sidebar_panel.size = Vector2(panel_width, content_height)
	sidebar_panel.visible = sidebar_visible
	sidebar_toggle.visible = false
	heading_panel.z_index = 10
	heading_panel.size.y = 54.0 if mode == "world" else 68.0
	header_identity.custom_minimum_size.x = 140.0 if compact_layout else 196.0
	for metric in header_metric_columns:
		metric.visible = true
	header_spacer.visible = true
	header_time_box.custom_minimum_size.x = 92.0 if compact_layout else 116.0
	footer_panel.visible = false


func on_root_resized() -> void:
	var previous = compact_layout
	layout_interface()
	if previous != compact_layout and is_instance_valid(footer):
		footer_actions()


func toggle_sidebar() -> void:
	sidebar_visible = not sidebar_visible
	layout_interface()
	if is_instance_valid(header_manage_button):
		header_manage_button.text = "收起" if sidebar_visible else "管理"


func update_header() -> void:
	for resource in metric_labels:
		metric_labels[resource].text = format_resource_amount(int(sim.state["resources"][resource]))
	var slot_name = "未保存" if sim.active_save_slot == 0 else "%d 号槽" % sim.active_save_slot
	date_label.text = "王国纪元 · 第 %d 天 · %s" % [int(sim.state["day"]), slot_name]


func format_resource_amount(amount: int) -> String:
	if amount >= 1000000:
		return "%.1fM" % (float(amount) / 1000000.0)
	if amount >= 10000:
		return "%.1f万" % (float(amount) / 10000.0)
	var raw = str(amount)
	var formatted = ""
	while raw.length() > 3:
		formatted = "," + raw.substr(raw.length() - 3, 3) + formatted
		raw = raw.substr(0, raw.length() - 3)
	return raw + formatted


func save_game() -> void:
	open_save_manager()


func open_save_manager() -> void:
	if save_window == null:
		save_window = Window.new()
		save_window.title = "王国存档"
		save_window.size = Vector2i(760, 610)
		save_window.min_size = Vector2i(680, 500)
		save_window.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_MAIN_WINDOW_SCREEN
		save_window.close_requested.connect(save_window.hide)
		root_ui.add_child(save_window)
		var margin = MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 24)
		margin.add_theme_constant_override("margin_right", 24)
		margin.add_theme_constant_override("margin_top", 18)
		margin.add_theme_constant_override("margin_bottom", 18)
		save_window.add_child(margin)
		var content = column(margin, 12)
		label(content, "王国存档", 24, Color("#efdfb9"))
		label(content, "最多 8 个本机存档。自动保存会写入当前槽位。", 12, Color("#a9b8ad"))
		var scroll = ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		content.add_child(scroll)
		save_list = column(scroll, 8)
		save_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_status = label(content, "", 12, Color("#c3cbb8"), true)
		delete_slot_dialog = ConfirmationDialog.new()
		delete_slot_dialog.title = "删除存档"
		delete_slot_dialog.confirmed.connect(confirm_delete_slot)
		save_window.add_child(delete_slot_dialog)
	refresh_save_manager()
	save_window.popup_centered()


func refresh_save_manager() -> void:
	if not is_instance_valid(save_list):
		return
	clear(save_list)
	for entry in sim.list_save_slots():
		var slot = int(entry["slot"])
		var slot_row = row(save_list, 10)
		var style_panel = PanelContainer.new()
		style_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style = StyleBoxFlat.new()
		style.bg_color = Color("#252c28")
		style.border_color = Color("#4d554b")
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		style_panel.add_theme_stylebox_override("panel", style)
		slot_row.add_child(style_panel)
		var line = row(style_panel, 10)
		var details = column(line, 3)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title = "存档 %02d" % slot
		if slot == sim.active_save_slot:
			title += "  ·  当前"
		label(details, title, 14, Color("#e4d2a9"))
		if bool(entry["exists"]):
			var summary = "文件损坏，保存可覆盖" if not bool(entry.get("valid", true)) else "第 %d 天  ·  %s" % [int(entry.get("day", 1)), str(entry.get("city", "王国"))]
			label(details, summary, 11, Color("#aab9ad"))
			if bool(entry.get("valid", true)):
				var load_button = button(line, "载入", load_slot_from_ui.bind(slot), true)
				load_button.custom_minimum_size.x = 72
			var overwrite_button = button(line, "覆盖保存", save_slot_from_ui.bind(slot))
			overwrite_button.custom_minimum_size.x = 94
			var delete_button = button(line, "删除", request_delete_slot.bind(slot))
			delete_button.custom_minimum_size.x = 72
		else:
			label(details, "空槽位", 11, Color("#89998d"))
			var create_button = button(line, "保存到此槽", save_slot_from_ui.bind(slot), true)
			create_button.custom_minimum_size.x = 126
	if sim.active_save_slot == 0:
		save_status.text = "当前进度尚未关联存档，关闭窗口后仍可继续游玩。选择空槽保存后会启用自动保存。"
	else:
		save_status.text = "当前存档位于 %d 号槽。删除当前槽位后，运行中的进度会保留在内存中。" % sim.active_save_slot


func save_slot_from_ui(slot: int) -> void:
	if sim.save_slot(slot):
		message("王国已保存到 %d 号槽。" % slot)
	else:
		message("保存失败，请检查存档目录。")
	refresh_save_manager()


func load_slot_from_ui(slot: int) -> void:
	if not sim.load_slot(slot):
		save_status.text = "无法载入该存档，文件内容无效。"
		return
	city_id = int(sim.state["selected"])
	selected_lot = -1
	show_world()
	save_window.hide()
	message("已载入 %d 号存档。" % slot)


func request_delete_slot(slot: int) -> void:
	pending_delete_slot = slot
	delete_slot_dialog.dialog_text = "确定删除 %d 号存档吗？此操作无法撤销。" % slot
	delete_slot_dialog.popup_centered()


func confirm_delete_slot() -> void:
	if sim.delete_slot(pending_delete_slot):
		message("已删除 %d 号存档。" % pending_delete_slot)
	else:
		message("存档删除失败。")
	refresh_save_manager()


func message(text: String) -> void:
	if not text.is_empty():
		status_label.text = text
	update_header()


func footer_actions() -> void:
	clear(header_actions)
	var action_button: Button
	if mode != "world" and mode != "battle" or route_source >= 0:
		action_button = button(header_actions, "地图", show_world)
		action_button.custom_minimum_size = Vector2(66, 30)
	if mode == "city":
		var city: Dictionary = sim.state["cities"][city_id]
		if city["owner"] == "player":
			action_button = button(header_actions, "调兵", begin_route, true)
			action_button.custom_minimum_size = Vector2(66, 30)
		status_label.text = "左键拖动画面 · 单击选择 · 右键旋转 · 滚轮缩放"
	else:
		status_label.text = "" if sim.state["logs"].is_empty() else sim.state["logs"][0]
	if mode != "battle":
		action_button = button(header_actions, "市场" if not market_open else "关闭市场", toggle_market, market_open)
		action_button.custom_minimum_size = Vector2(70, 30)
		header_manage_button = button(header_actions, "收起" if sidebar_visible else "管理", toggle_sidebar, sidebar_visible)
		header_manage_button.custom_minimum_size = Vector2(70, 30)
	status_label.text = "" if status_label.text.is_empty() else status_label.text


func show_world() -> void:
	dismiss_battle_result()
	left_drag_active = false
	left_dragging = false
	panning = false
	orbiting = false
	scene.set_process(false)
	mode = "world"
	market_open = false
	build_type = ""
	route_source = -1
	route_target = -1
	route_preview = {}
	active_battle = {}
	layout_interface()
	map.visible = true
	map.route_mode = false
	viewport_container.visible = false
	scene_input.visible = false
	section_title.text = "万国海图"
	section_subtitle.text = ""
	map.set_regions(sim.state["cities"], city_id)
	map.set_orders(sim.state["orders"])
	refresh_sidebar()
	footer_actions()


func open_city(id: int) -> void:
	dismiss_battle_result()
	left_drag_active = false
	left_dragging = false
	panning = false
	orbiting = false
	market_open = false
	sidebar_scroll.scroll_vertical = 0
	scene.set_process(true)
	mode = "city"
	build_type = ""
	city_id = id
	sim.state["selected"] = id
	selected_lot = -1
	selected_building_type = ""
	city_tab = "overview"
	route_source = -1
	layout_interface()
	map.visible = false
	viewport_container.visible = true
	scene_input.visible = true
	scene.angle = .60
	scene.distance = 68
	scene.camera_target = Vector3(0, 1, 5)
	scene.update_camera()
	scene.city(sim.state["cities"][id])
	update_city_heading()
	refresh_sidebar()
	footer_actions()


func update_city_heading() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	section_title.text = city["name"]
	section_subtitle.text = (
		"%s  ·  %s  ·  %s%s"
		% [
			sim.owner_name(city["owner"]),
			Simulation.WORLD["continents"][int(city["continent"])],
			city["terrain"],
			"  ·  沿海城市" if city["coastal"] else ""
		]
	)


func on_region_clicked(id: int) -> void:
	if route_source >= 0:
		route_target = id
		city_id = id
		route_preview = sim.route_plan(route_source, id)
		allocations.clear()
		for unit in sim.state["cities"][route_source]["units"]:
			allocations.append(int(unit["count"]))
		map.set_regions(sim.state["cities"], id)
		map.set_orders(sim.state["orders"], route_preview.get("points", []))
		refresh_sidebar()
	else:
		open_city(id)


func on_scene_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			panning = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			orbiting = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scene.zoom_camera(-2)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scene.zoom_camera(2)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				left_drag_start = event.position
				left_drag_active = true
				left_dragging = false
			elif left_drag_active:
				left_drag_active = false
				if not left_dragging and mode == "city" and Rect2(Vector2.ZERO, scene_input.size).has_point(event.position):
					var point = event.position * Vector2(viewport.size) / scene_input.size
					if not build_type.is_empty():
						update_placement(point)
						place_at_cursor()
					else:
						var picked = scene.pick(point)
						if picked >= 0:
							selected_lot = picked
							city_tab = "construction"
							scene.city(sim.state["cities"][city_id], selected_lot)
							refresh_sidebar()
	elif event is InputEventMouseMotion:
		if orbiting:
			scene.orbit(event.relative)
		elif panning:
			scene.pan_camera(event.relative)
		elif left_drag_active:
			if left_dragging:
				scene.pan_camera(event.relative)
			elif event.position.distance_to(left_drag_start) >= DRAG_THRESHOLD:
				left_dragging = true
				scene.pan_camera(event.position - left_drag_start)
		elif not build_type.is_empty() and mode == "city":
			update_placement(event.position * Vector2(viewport.size) / scene_input.size)


func refresh_sidebar() -> void:
	clear(sidebar)
	job_labels.clear()
	battle_bars.clear()
	if market_open and mode != "battle":
		market_sidebar()
		return
	if mode == "battle":
		battle_sidebar()
		return
	if mode == "world":
		if route_source >= 0:
			route_sidebar()
		else:
			world_sidebar()
		return
	var city: Dictionary = sim.state["cities"][city_id]
	label(sidebar, "领地  /  " + sim.owner_name(city["owner"]), 12, Color("#c0a779"))
	label(sidebar, city["name"], 25, Color("#eee2c6"))
	label(sidebar, "%s · %s · %s%s" % [city["terrain"], city.get("prosperity", "城镇"), city.get("specialization", "农业重镇"), " · 通航" if city["coastal"] or city.get("river_access", false) else ""], 11, Color("#abb2a0"))
	var tabs = row(sidebar, 5)
	for item in [["overview", "总览"], ["construction", "建设"], ["army", "驻军"], ["navy", "海军"]]:
		var value = button(tabs, item[1], set_tab.bind(item[0]), city_tab == item[0])
		value.custom_minimum_size.x = 76
		value.custom_minimum_size.y = 40
	if not city["jobs"].is_empty():
		label(sidebar, "城市队列", 16, Color("#dfcea9"))
		for job in city["jobs"]:
			var name = {"clearing": "伐木开荒", "expansion": "城池拓建"}.get(job["kind"], "")
			if job["kind"] == "building":
				name = Simulation.BUILDINGS[job["type"]]["name"]
			elif job["kind"] == "unit":
				name = Simulation.UNITS[job["type"]]["name"]
			elif job["kind"] == "ship":
				name = Simulation.SHIPS[job["type"]]["name"]
			var text = label(sidebar, "", 12, Color("#b4c8bf"))
			job_labels.append({"label": text, "job": job, "name": name})
	match city_tab:
		"overview":
			overview_sidebar()
		"construction":
			construction_sidebar()
		"army":
			army_sidebar()
		"navy":
			navy_sidebar()
	update_dynamic()


func section_title_row(parent: Node, title: String, detail: String = "") -> void:
	var line = row(parent, 8)
	var name = label(line, title, 16, Color("#e8d6ae"))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not detail.is_empty():
		label(line, detail, 11, Color("#9b9e8c"))


func information_card(parent: Node, title: String, main: String, detail: String, accent: Color = Color("#d9c292")) -> void:
	var card = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#2a302b")
	style.border_color = Color("#525348")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)
	var body = column(card, 3)
	label(body, title, 11, Color("#a7aa9a"))
	label(body, main, 19, accent)
	if not detail.is_empty():
		label(body, detail, 11, Color("#b0b6a4"), true)


func set_build_category(category: String) -> void:
	build_category = category
	var groups = {
		"living": ["hall", "housing", "village", "market"],
		"industry": ["farm", "lumber", "mine"],
		"military": ["barracks", "walls", "shipyard"]
	}
	if category != "all" and selected_building_type not in groups[category]:
		selected_building_type = ""
	refresh_sidebar()


func set_tab(tab: String) -> void:
	if city_tab != tab:
		sidebar_scroll.scroll_vertical = 0
	city_tab = tab
	refresh_sidebar()


func world_sidebar() -> void:
	label(sidebar, "王国政务", 24, Color("#eee2c6"))
	label(sidebar, "疆域与国力", 12, Color("#c0a779"))
	var territory = 0
	var population = 0
	var fleet = 0
	var income = {"gold": 0, "food": 0, "wood": 0, "iron": 0}
	for i in range(sim.state["cities"].size()):
		var city: Dictionary = sim.state["cities"][i]
		if city["owner"] != "player":
			continue
		territory += 1
		population += int(city["population"])
		fleet += int(city["fleet"]["warship"]) + int(city["fleet"]["transport"])
		var output = sim.city_income(i)
		for resource in income:
			income[resource] += output[resource]
	var totals = row(sidebar, 8)
	information_card(totals, "辖区", "%d 城" % territory, "%d 人口" % population)
	information_card(totals, "舰队", "%d 艘" % fleet, "运输与护航")
	label(
		sidebar,
		(
			"每日  %d 金  /  %d 粮  /  %d 木  /  %d 铁"
			% [income["gold"], income["food"], income["wood"], income["iron"]]
		),
		12,
		Color("#a9c4b3"),
		true
	)
	section_title_row(sidebar, "王国目标", "完成后领取奖励")
	var guide = button(sidebar, "新手指引 · 先建设，再扩张", show_tutorial, true)
	guide.custom_minimum_size.y = 34
	for objective in Simulation.OBJECTIVES:
		var objective_row = row(sidebar, 6)
		var objective_text = label(
			objective_row,
			"%s  ·  %s  ·  %s" % [objective["name"], sim.objective_status(objective), objective["detail"]],
			12,
			Color("#9fc7ae") if bool(sim.state["objectives"].get(objective["id"], false)) else Color("#d6d0b9"),
			true
		)
		objective_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if bool(sim.state["objectives"].get(objective["id"], false)):
			label(objective_row, "已领取", 11, Color("#7e9c8d"))
		else:
			var claim = button(objective_row, "领取", claim_objective.bind(objective["id"]), true)
			claim.custom_minimum_size = Vector2(54, 28)
	section_title_row(sidebar, "王国政策", Simulation.POLICIES[sim.state.get("policy", "development")]["name"])
	for policy_id in Simulation.POLICIES:
		var policy = Simulation.POLICIES[policy_id]
		var policy_button = button(sidebar, "%s  ·  %s" % [policy["name"], policy["detail"]], set_policy.bind(policy_id), policy_id == sim.state.get("policy", "development"))
		policy_button.custom_minimum_size.y = 34
	label(sidebar, "列国关系", 17)
	for faction in Simulation.WORLD["factions"]:
		if faction["id"] == "player":
			continue
		var relation_row = row(sidebar, 5)
		var relation_name = label(relation_row, faction["name"], 12)
		relation_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(relation_row, "%d" % sim.diplomacy_score(faction["id"]), 12, Color("#b4c9ba"))
		var envoy = button(relation_row, "使团", improve_diplomacy.bind(faction["id"]))
		envoy.custom_minimum_size = Vector2(54, 28)
		var pact = button(relation_row, "商约" if faction["id"] not in sim.state["trade_routes"] else "已签", establish_trade_pact.bind(faction["id"]))
		pact.custom_minimum_size = Vector2(54, 28)
		pact.disabled = faction["id"] in sim.state["trade_routes"]
	button(sidebar, "进入灰松王都", open_city.bind(int(Simulation.WORLD["start"])), true)
	button(sidebar, "前往本国海港", open_city.bind(int(Simulation.WORLD["home_port"])))
	if not sim.state["orders"].is_empty():
		label(sidebar, "行军与远征", 17)
		for order in sim.state["orders"]:
			var value = label(sidebar, "", 12, Color("#b8d5ce"), true)
			job_labels.append({"label": value, "order": order})
	var pending: Array = sim.state["battles"].filter(func(b): return not b["over"])
	for battle in pending:
		button(
			sidebar,
			"查看战场 · " + sim.state["cities"][int(battle["target"])]["name"],
			open_battle.bind(battle),
			true
		)
	label(sidebar, "列国疆域", 17)
	var faction_grid = GridContainer.new()
	faction_grid.columns = 2
	faction_grid.add_theme_constant_override("h_separation", 10)
	faction_grid.add_theme_constant_override("v_separation", 3)
	faction_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_child(faction_grid)
	for faction in Simulation.WORLD["factions"]:
		var count = 0
		for city in sim.state["cities"]:
			if city["owner"] == faction["id"]:
				count += 1
		var line = row(faction_grid, 4)
		line.custom_minimum_size.y = 27
		label(line, "●", 13, Color(faction["color"]))
		var name = label(line, faction["name"], 13)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(line, "%d 城 · %s" % [count, sim.nation_trait(faction["id"])], 11, Color("#9fb7ae"))
	update_dynamic()


func toggle_market() -> void:
	sidebar_scroll.scroll_vertical = 0
	market_open = not market_open
	if market_nation.is_empty():
		for faction in Simulation.WORLD["factions"]:
			if faction["id"] != "player":
				market_nation = faction["id"]
				break
	market_tariff = int(sim.state["trade"]["tariff"])
	national_tax_rate = int(sim.state["tax"]["rate"])
	footer_actions()
	refresh_sidebar()


func show_tutorial() -> void:
	var dialog = AcceptDialog.new()
	dialog.title = "王国经营指引"
	dialog.dialog_text = "先在城池建设中完成伐木场、农田和矿场，形成稳定资源产出。\n\n军队每支部队都会消耗粮草。攻打外国前，先把军队调到边境城池，再分段行军。\n\n骑兵适合冲击弓兵和投石车，重矛兵擅长反制骑兵，投石车对城防有效。\n\n市场可补足短缺资源，使团可以改善与其他国家的关系。顶部王国目标会提供阶段性奖励。"
	dialog.min_size = Vector2i(560, 300)
	root_ui.add_child(dialog)
	dialog.popup_centered()


func claim_objective(objective_id: String) -> void:
	var error = sim.claim_objective(objective_id)
	message("目标奖励已领取。" if error.is_empty() else error)
	refresh_sidebar()


func improve_diplomacy(nation_id: String) -> void:
	var error = sim.improve_diplomacy(nation_id)
	message("使团已出发。" if error.is_empty() else error)
	refresh_sidebar()


func establish_trade_pact(nation_id: String) -> void:
	var error = sim.establish_trade_pact(nation_id)
	message("商约已签订，商路开始产生每日收入。" if error.is_empty() else error)
	refresh_sidebar()


func set_policy(policy_id: String) -> void:
	var error = sim.set_policy(policy_id)
	message("政策已颁布。" if error.is_empty() else error)
	refresh_sidebar()


func select_market_nation(index: int, selector: OptionButton) -> void:
	market_nation = selector.get_item_metadata(index)
	refresh_sidebar()


func select_market_resource(index: int, selector: OptionButton) -> void:
	market_resource = selector.get_item_metadata(index)
	refresh_sidebar()


func update_market_amount(value: float) -> void:
	market_amount = int(value)
	update_market_quote()


func update_market_quote() -> void:
	if not is_instance_valid(market_quote_label):
		return
	var buying = sim.market_quote(market_nation, market_resource, true, market_amount)
	var selling = sim.market_quote(market_nation, market_resource, false, market_amount)
	market_quote_label.text = "买入 %d 金（含本国关税 %d） · 卖出入账 %d 金" % [int(buying["total"]), int(buying["duty"]), int(selling["total"])]


func update_market_tariff(value: float) -> void:
	market_tariff = int(value)


func apply_market_tariff() -> void:
	sim.set_tariff(market_tariff)
	message("已调整本国商贸关税。")
	refresh_sidebar()


func update_national_tax_rate(value: float) -> void:
	national_tax_rate = int(value)


func apply_national_tax_rate() -> void:
	sim.set_tax_rate(national_tax_rate)
	message("已调整本国居民税率。")
	refresh_sidebar()


func perform_trade(buying: bool) -> void:
	var error = sim.trade_resource(market_nation, market_resource, buying, market_amount)
	message("交易完成。" if error.is_empty() else error)
	refresh_sidebar()


func market_sidebar() -> void:
	label(sidebar, "资源与市场", 23, Color("#efdfb9"))
	var names = {"gold": "金币", "food": "粮食", "wood": "木材", "iron": "铁矿"}
	var income = {"gold": 0, "food": 0, "wood": 0, "iron": 0}
	for i in sim.state["cities"].size():
		if sim.owned(i):
			var output = sim.city_income(i)
			for resource in income:
				income[resource] += int(output[resource])
	label(sidebar, "国库库存与每日城池产出", 15, Color("#d4c5a5"))
	for resource in names:
		label(sidebar, "%s  %d    每日 %+d" % [names[resource], int(sim.state["resources"][resource]), int(income[resource])], 13)
	label(sidebar, "财政与税制", 17, Color("#efdfb9"))
	label(sidebar, "居民税率 %d%%  ·  上日征收 %d 金" % [int(sim.state["tax"]["rate"]), int(sim.state["tax"]["last_revenue"])], 13)
	label(sidebar, "税基按人口与议政厅等级计算。超过 20% 后人口增长变慢，超过 25% 后民心每日下降。", 12, Color("#9fb7ae"), true)
	var tax_row = row(sidebar)
	var resident_tax = SpinBox.new()
	resident_tax.min_value = 0
	resident_tax.max_value = 30
	resident_tax.step = 5
	resident_tax.value = int(sim.state["tax"]["rate"])
	resident_tax.custom_minimum_size.x = 100
	tax_row.add_child(resident_tax)
	resident_tax.value_changed.connect(update_national_tax_rate)
	button(tax_row, "调整居民税", apply_national_tax_rate)
	label(sidebar, "国际贸易", 17, Color("#efdfb9"))
	var nation_selector = OptionButton.new()
	nation_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_child(nation_selector)
	for faction in Simulation.WORLD["factions"]:
		if faction["id"] == "player":
			continue
		nation_selector.add_item(faction["name"])
		var index = nation_selector.item_count - 1
		nation_selector.set_item_metadata(index, faction["id"])
		if faction["id"] == market_nation:
			nation_selector.select(index)
	nation_selector.item_selected.connect(select_market_nation.bind(nation_selector))
	var nation: Dictionary = sim.state["trade"]["nations"][market_nation]
	label(sidebar, "对方国库 %d 金 · 关税 %d%%" % [int(nation["gold"]), int(nation["tariff"])], 13)
	for resource in ["food", "wood", "iron"]:
		var quote = sim.market_quote(market_nation, resource, true, 10)
		label(sidebar, "%s  库存 %d  ·  买入10单位 %d金" % [names[resource], int(nation["stock"][resource]), int(quote["total"])], 13)
	var resource_selector = OptionButton.new()
	resource_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_child(resource_selector)
	for resource in ["food", "wood", "iron"]:
		resource_selector.add_item(names[resource])
		var index = resource_selector.item_count - 1
		resource_selector.set_item_metadata(index, resource)
		if resource == market_resource:
			resource_selector.select(index)
	resource_selector.item_selected.connect(select_market_resource.bind(resource_selector))
	var amount_row = row(sidebar)
	label(amount_row, "交易数量", 13)
	var amount = SpinBox.new()
	amount.min_value = 1
	amount.max_value = 1000
	amount.step = 1
	amount.value = market_amount
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount_row.add_child(amount)
	amount.value_changed.connect(update_market_amount)
	market_quote_label = label(sidebar, "", 12, Color("#acc5b8"), true)
	update_market_quote()
	var actions = row(sidebar)
	button(actions, "买入", perform_trade.bind(true), true)
	button(actions, "出售", perform_trade.bind(false))
	label(sidebar, "本国进口关税", 16, Color("#efdfb9"))
	label(sidebar, "当前 %d%% · 上日关税收入 %d 金" % [int(sim.state["trade"]["tariff"]), int(sim.state["trade"]["last_revenue"])], 13)
	label(sidebar, "购入外国物资时按本国税率计入报价。税率升高会减少民间贸易量。", 12, Color("#9fb7ae"), true)
	var tariff_row = row(sidebar)
	var tariff = SpinBox.new()
	tariff.min_value = 0
	tariff.max_value = 50
	tariff.step = 5
	tariff.value = market_tariff
	tariff.custom_minimum_size.x = 100
	tariff_row.add_child(tariff)
	tariff.value_changed.connect(update_market_tariff)
	button(tariff_row, "设置税率", apply_market_tariff)

	label(sidebar, "建筑资源费用 · 1 级", 15, Color("#d4c5a5"))
	for type in Simulation.BUILDINGS:
		var cost = sim.construction_cost(type, 1)
		var missing: Array = []
		for resource in ["gold", "wood", "iron"]:
			var shortfall = int(cost.get(resource, 0)) - int(sim.state["resources"][resource])
			if shortfall > 0:
				missing.append("%s %d" % [names[resource], shortfall])
		var shortage = "" if missing.is_empty() else "  缺 " + "、".join(missing)
		label(sidebar, "%s  %s%s" % [Simulation.BUILDINGS[type]["name"], cost_text(cost), shortage], 12, Color("#e5ac92") if not missing.is_empty() else Color("#b7c9bb"), true)


func overview_sidebar() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	var built = 0
	var inner = 0
	var outer = 0
	for lot in city["lots"]:
		if lot["type"] == "empty":
			continue
		built += 1
		var point = Vector2(lot["position"][0], lot["position"][1])
		if Simulation.Land.district(point) == "内城":
			inner += 1
		else:
			outer += 1
	section_title_row(sidebar, "城池状况", city.get("prosperity", "城镇"))
	var metrics = row(sidebar, 8)
	information_card(metrics, "人口 / 容量", "%d / %d" % [int(city["population"]), sim.population_capacity(city_id)], "民心 %d" % int(city["loyalty"]))
	information_card(metrics, "驻军 / 军力", "%d 支" % sim.unit_count(city["units"]), "总军力 %d" % int(sim.power(city["units"])), Color("#b7cbb5"))
	section_title_row(sidebar, "领地概览", "%d 处功能区" % built)
	var districts = row(sidebar, 8)
	information_card(districts, "内城", "%d 处" % inner, "城墙内功能区")
	information_card(districts, "外城", "%d 处" % outer, "城墙外功能区")
	section_title_row(sidebar, "每日产出", "当地净产量")
	var income = sim.city_income(city_id)
	var first = row(sidebar, 8)
	information_card(first, "金币", "%+d" % int(income["gold"]), "其中居民税 %d" % int(income["tax"]))
	information_card(first, "粮食", "%+d" % int(income["food"]), "")
	var second = row(sidebar, 8)
	information_card(second, "木材", "%+d" % int(income["wood"]), "")
	information_card(second, "铁矿", "%+d" % int(income["iron"]), "")
	if sim.owned(city_id):
		section_title_row(sidebar, "城池事务")
		button(sidebar, "规划建设与开荒", set_tab.bind("construction"), true)
		button(sidebar, "管理驻军与整编", set_tab.bind("army"))
	else:
		label(sidebar, "此城由%s管理，可从本国城池规划出征。" % sim.owner_name(city["owner"]), 13, Color("#c6ad94"), true)


func cost_text(cost: Dictionary) -> String:
	return (
		"%d 金 · %d 木 · %d 铁"
		% [int(cost.get("gold", 0)), int(cost.get("wood", 0)), int(cost.get("iron", 0))]
	)


func select_lot(index: int) -> void:
	selected_lot = index
	scene.city(sim.state["cities"][city_id], index)
	refresh_sidebar()


func construction_sidebar() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	label(sidebar, "领地建设", 18)
	label(
		sidebar,
		"%s · 拓建 %d / 2" % [city.get("prosperity", "发展城镇"), int(city.get("expansion_stage", 0))],
		13,
		Color("#d4c5a5")
	)
	if not sim.owned(city_id):
		label(sidebar, "此领地由其他国家管理。", 13)
		return
	if not build_type.is_empty():
		label(
			sidebar,
			{"road": "铺设道路", "clearing": "伐木开荒"}.get(
				build_type, "放置" + Simulation.BUILDINGS.get(build_type, {"name": ""})["name"]
			),
			18,
			Color("#dfc68e")
		)
		label(sidebar, "移动鼠标预览，单击放置，左键拖动视角，R 旋转建筑，Esc 结束。", 13, Color("#abc1b4"), true)
		button(sidebar, "结束建设", cancel_placement)
	elif selected_lot >= 0 and selected_lot < city["lots"].size():
		var lot: Dictionary = city["lots"][selected_lot]
		if lot["type"] != "empty":
			var district = Simulation.Land.district(Vector2(lot["position"][0], lot["position"][1]))
			label(
				sidebar,
				(
					"%s · %d 级 · %s"
					% [Simulation.BUILDINGS[lot["type"]]["name"], int(lot["level"]), district]
				),
				18
			)
			label(sidebar, Simulation.BUILDINGS[lot["type"]]["role"], 13, Color("#abc1b4"), true)
			label(sidebar, "当前效果 · " + building_effect_text(lot["type"], int(lot["level"])), 13, Color("#e0d7c1"), true)
			label(
				sidebar,
				scene.art.district_description(lot["type"], int(lot["level"])),
				13,
				Color("#d4c5a5"),
				true
			)
			if not sim.lot_job(city_id, selected_lot).is_empty():
				label(sidebar, "正在施工", 14)
			elif int(lot["level"]) < 3:
				var next_level = int(lot["level"]) + 1
				var cost = sim.construction_cost(lot["type"], next_level)
				label(sidebar, "升至%d级 · %s" % [next_level, building_effect_text(lot["type"], next_level)], 12, Color("#bfc4ae"), true)
				var missing = []
				for resource in ["gold", "wood", "iron"]:
					var amount = int(cost.get(resource, 0)) - int(sim.state["resources"][resource])
					if amount > 0:
						missing.append("%d%s" % [amount, {"gold":"金币", "wood":"木材", "iron":"铁矿"}[resource]])
				var level_locked = lot["type"] != "hall" and next_level > sim.building_level(city_id, "hall") + 1
				if not missing.is_empty():
					label(sidebar, "升级缺少" + "、".join(missing), 12, Color("#e5ac92"), true)
				elif level_locked:
					label(sidebar, "需要先提升议政厅等级。", 12, Color("#e5ac92"), true)
				var upgrade = button(sidebar, "升级功能区 · " + cost_text(cost), construct.bind(lot["type"]), true)
				upgrade.disabled = not missing.is_empty() or level_locked
	var stage = int(city.get("expansion_stage", 0))
	if stage < Simulation.EXPANSIONS.size():
		var cost: Dictionary = Simulation.EXPANSIONS[stage]
		var expanding = city["jobs"].any(func(job): return job["kind"] == "expansion")
		var expand_button = button(
			sidebar,
			"拓建中" if expanding else "拓建辖区与城墙 · " + cost_text(cost),
			expand_current_city,
			true
		)
		expand_button.disabled = expanding or not sim.affordable(cost)
	label(sidebar, "建设前清理林地。每棵树提供 6 木材。", 12, Color("#abb7a4"), true)
	button(sidebar, "伐木开荒 · 圈选林地", start_placement.bind("clearing"), build_type == "clearing")
	section_title_row(sidebar, "建设项目", "点击卡片选择")
	var categories = row(sidebar, 4)
	for item in [["all", "全部"], ["living", "民生"], ["industry", "生产"], ["military", "军事"]]:
		button(categories, item[1], set_build_category.bind(item[0]), build_category == item[0])
	var grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_child(grid)
	if not selected_building_type.is_empty():
		building_details(selected_building_type, city)
	for type in Simulation.BUILDINGS:
		var groups = {"living": ["hall", "housing", "village", "market"], "industry": ["farm", "lumber", "mine"], "military": ["barracks", "walls", "shipyard"]}
		if build_category != "all" and type not in groups[build_category]:
			continue
		var data: Dictionary = Simulation.BUILDINGS[type]
		var value = building_card(
			grid,
			type,
			data["name"],
			cost_text(sim.construction_cost(type, 1)),
			show_building_details.bind(type),
			selected_building_type == type
		)
		value.tooltip_text = "查看功能、费用、工期和建设条件。"
	button(sidebar, "修建道路", start_placement.bind("road"), build_type == "road")
	if city["coastal"] or city.get("river_access", false):
		label(sidebar, "港口需紧贴海岸或通航河岸。", 12, Color("#a2c8c9"), true)
	label(sidebar, "城镇与乡村", 16)
	var built_grid = GridContainer.new()
	built_grid.columns = 2
	sidebar.add_child(built_grid)
	for i in range(city["lots"].size()):
		var lot: Dictionary = city["lots"][i]
		if lot["type"] == "empty":
			continue
		building_card(
			built_grid,
			lot["type"],
			Simulation.BUILDINGS[lot["type"]]["name"],
			"%d 级 · 点击查看" % int(lot["level"]),
			focus_building.bind(i),
			selected_lot == i
		)


func show_building_details(type: String) -> void:
	cancel_placement()
	selected_lot = -1
	selected_building_type = type
	refresh_sidebar()


func building_effect_text(type: String, level: int) -> String:
	var city: Dictionary = sim.state["cities"][city_id]
	var gold_bonus = float(city["bonus"][0])
	var food_bonus = float(city["bonus"][1])
	var iron_bonus = float(city["bonus"][2])
	match type:
		"hall":
			return "%d级提高本城居民税基，约增加%d金币/日，并允许其他建筑继续升级。" % [level, int(5 * gold_bonus * level)]
		"housing":
			return "%d级合计增加%d人口容量，不直接增加金币或资源产量。" % [level, 400 * level]
		"farm":
			return "%d级合计约增加%d粮/日（含本城地形加成），供驻军及远征军消耗。" % [level, int(16 * food_bonus * level)]
		"market":
			return "%d级合计约增加%d金币/日（含本城地形加成）。" % [level, int(14 * gold_bonus * level)]
		"lumber":
			return "%d级合计增加%d木材/日，用于建设和拓建。" % [level, 14 * level]
		"mine":
			return "%d级合计约增加%d铁矿/日（含本城地形加成）。" % [level, int(10 * iron_bonus * level)]
		"barracks":
			return "本城征兵设施。当前%d级，训练时间减少%d%%。1级开放基础兵种，2级开放重矛兵、骑兵和投石车，3级开放王家卫士。" % [level, mini(30, level * 10)]
		"walls":
			return "%d级使守城方耐久增加%d%%，城墙也会提高投石车的攻城收益。" % [level, 15 * level]
		"village":
			return "%d级增加%d人口容量、税基和约%d金币/日、%d粮/日（含本城地形加成）。" % [level, 600 * level, int(8 * gold_bonus * level), int(10 * food_bonus * level)]
		"shipyard":
			return "%d级合计约增加%d金币/日，提升港口贸易收益，并开放运输帆船与护航战船建造。" % [level, int(6 * gold_bonus * level)]
	return Simulation.BUILDINGS[type]["role"]


func building_details(type: String, city: Dictionary) -> void:
	var data: Dictionary = Simulation.BUILDINGS[type]
	label(sidebar, "建筑详情", 17, Color("#dfc68e"))
	var content = row(sidebar, 12)
	var picture = TextureRect.new()
	picture.texture = load("res://assets/ui/buildings/" + type + ".png")
	picture.custom_minimum_size = Vector2(92, 82)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(picture)
	var description = VBoxContainer.new()
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(description)
	label(description, data["name"], 17)
	label(description, data["role"], 12, Color("#b7c9bb"), true)
	label(sidebar, "建成后功能", 13, Color("#dfc68e"))
	label(sidebar, building_effect_text(type, 1), 13, Color("#e0d7c1"), true)
	var cost = sim.construction_cost(type, 1)
	label(sidebar, "新建1级 · %s · 工期约%d秒" % [cost_text(cost), ceili(float(cost["seconds"]))], 12, Color("#bac9b8"), true)
	if type == "hall":
		label(sidebar, "议政厅升级也会提高本城其他功能区的等级上限。", 12, Color("#bac9b8"), true)
	elif type == "shipyard":
		label(sidebar, "港口需建在海岸或通航大河岸边，本城还需具备通航水岸。", 12, Color("#a6cbd1"), true)
	else:
		label(sidebar, "选址需满足空地、坡度和城墙距离要求；林地要先开荒。", 12, Color("#bac9b8"), true)
	var missing = []
	for resource in ["gold", "wood", "iron"]:
		var amount = int(cost.get(resource, 0)) - int(sim.state["resources"][resource])
		if amount > 0:
			missing.append("%d%s" % [amount, {"gold":"金币", "wood":"木材", "iron":"铁矿"}[resource]])
	var shortage = "" if missing.is_empty() else "缺少" + "、".join(missing)
	if not shortage.is_empty():
		label(sidebar, shortage, 12, Color("#e5ac92"), true)
	var locked = type == "shipyard" and not (city["coastal"] or city.get("river_access", false))
	var action = button(sidebar, "选择位置建设", start_placement.bind(type), true)
	action.disabled = locked or not sim.affordable(cost)
	if locked:
		label(sidebar, "本城没有可用港口岸线。", 12, Color("#e5ac92"), true)


func focus_building(index: int) -> void:
	cancel_placement()
	selected_building_type = ""
	select_lot(index)
	var point = sim.state["cities"][city_id]["lots"][index]["position"]
	scene.camera_target = Vector3(point[0], 0, point[1])
	scene.distance = 48
	scene.update_camera()


func start_placement(type: String) -> void:
	placement_has_ground = false
	build_type = type
	selected_building_type = ""
	build_rotation = 0.0
	road_start = {}
	selected_lot = -1
	city_tab = "construction"
	refresh_sidebar()


func cancel_placement() -> void:
	build_type = ""
	road_start = {}
	scene.clear_preview()
	refresh_sidebar()


func update_placement(point: Vector2) -> void:
	placement_has_ground = false
	var hit = scene.ground_pick(point)
	if hit.is_empty():
		scene.clear_preview()
		return
	placement_has_ground = true
	build_point = hit["point"]
	var error = (
		""
		if build_type in ["road", "clearing"]
		else Simulation.Land.construction_error(
			sim.state["cities"][city_id], build_type, build_point
		)
	)
	if build_type == "clearing":
		var count = Simulation.Land.trees_in(sim.state["cities"][city_id], build_point, 8).size()
		error = "这里没有待清理的林木。" if count == 0 else ""
		status_label.text = "开荒范围内 %d 棵树 · 预计获得 %d 木材 · 左键安排伐木" % [count, count * 6]
	scene.preview(build_type, build_point, build_rotation, error.is_empty())
	if build_type == "clearing":
		return
	status_label.text = (
		error
		if not error.is_empty()
		else (
			Simulation.Land.district(build_point)
			+ " · "
			+ ("左键选择道路终点" if not road_start.is_empty() else "左键确认位置 · R 旋转 · Esc 结束")
		)
	)


func place_at_cursor() -> void:
	if not placement_has_ground:
		return
	var error = ""
	if build_type == "clearing":
		error = sim.clear_land(city_id, build_point)
	elif build_type == "road":
		if road_start.is_empty():
			road_start = {"point": build_point}
			message("已选择起点，请点击道路终点。")
			return
		error = sim.add_road(city_id, road_start["point"], build_point)
		if error.is_empty():
			road_start = {"point": build_point}
	else:
		error = sim.place_building(city_id, build_type, build_point, build_rotation)
	if error.is_empty():
		scene.city(sim.state["cities"][city_id])
		refresh_sidebar()
		message(
			{"road": "道路已建成。", "clearing": "已安排伐木队，清理完成后即可建设。"}.get(
				build_type, "功能区已开工，可以继续规划同类区域。"
			)
		)
	else:
		message(error)


func _unhandled_key_input(event: InputEvent) -> void:
	if mode != "city" or build_type.is_empty():
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_R:
			build_rotation += PI / 12
			scene.preview(
				build_type,
				build_point,
				build_rotation,
				(
					Simulation
					. Land
					. placement_error(sim.state["cities"][city_id], build_type, build_point)
					. is_empty()
				)
			)
		elif event.keycode == KEY_ESCAPE:
			cancel_placement()


func construct(type: String) -> void:
	var error = sim.construct(city_id, selected_lot, type)
	if error.is_empty():
		scene.city(sim.state["cities"][city_id], selected_lot)
		refresh_sidebar()
		message("施工队已进入地块。")
	else:
		message(error)


func unit_card(parent: Node, type: String) -> HBoxContainer:
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#2a302b")
	style.border_color = Color("#525348")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 5
	style.content_margin_top = 5
	style.content_margin_right = 8
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var line = row(panel, 10)
	var picture = TextureRect.new()
	picture.texture = load("res://assets/ui/units/" + type + ".png")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(84, 70)
	line.add_child(picture)
	return line


func army_sidebar() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	var summary = row(sidebar, 8)
	information_card(summary, "驻军小队", "%d 支" % sim.unit_count(city["units"]), "每支征召消耗 10 人")
	information_card(summary, "当前军力", "%d" % int(sim.power(city["units"])), "兵种与等级影响军力", Color("#b7cbb5"))
	section_title_row(sidebar, "城池将领", "随军出征获得 8% 基础战力")
	if city.get("general", {}).is_empty():
		var general_button = button(sidebar, "招募将领 · 180 金币", recruit_general, true)
		general_button.disabled = int(sim.state["resources"]["gold"]) < 180
	else:
		var general = city["general"]
		label(sidebar, "%s · %s" % [general["name"], general["trait"]], 15, Color("#ecd9a8"))
		label(sidebar, general["bonus"], 12, Color("#a9beb2"), true)
	section_title_row(sidebar, "驻军编制", "%d 类兵种" % city["units"].size())
	for i in range(city["units"].size()):
		var unit: Dictionary = city["units"][i]
		var data: Dictionary = Simulation.UNITS[unit["type"]]
		var line = unit_card(sidebar, unit["type"])
		var info = column(line, 2)
		label(info, "%s  ·  %d级" % [data["name"], int(unit["level"])], 14, Color("#ebdfc5"))
		label(info, "%d 支  ·  军力 %d" % [int(unit["count"]), int(sim.power([unit]))], 12, Color("#c6c8b5"))
		label(info, data["role"], 11, Color("#abb9a8"), true)
		if sim.owned(city_id):
			var merge = button(line, "整编", merge_unit.bind(i))
			merge.size_flags_horizontal = Control.SIZE_SHRINK_END
			merge.disabled = int(unit["count"]) < 2 or int(unit["level"]) >= 3
			merge.tooltip_text = "两支同级部队整编，消耗 %d 铁" % (int(unit["level"]) * 7)
	label(sidebar, "驻军每日消耗%d粮 · 国库现有%d粮" % [sim.unit_count(city["units"]), int(sim.state["resources"]["food"])], 12, Color("#b7c9bb"), true)
	if not sim.owned(city_id):
		return
	section_title_row(sidebar, "征召新兵", "%d 级军营" % sim.building_level(city_id, "barracks"))
	for type in Simulation.UNITS:
		var data: Dictionary = Simulation.UNITS[type]
		var line = unit_card(sidebar, type)
		var info = column(line, 2)
		label(info, data["name"], 14, Color("#ebdfc5"))
		label(info, data["role"], 11, Color("#abb9a8"), true)
		label(info, "%d金 %d粮 %d木 %d铁  ·  %d秒" % [int(data["gold"]), int(data["food"]), int(data.get("wood", 0)), int(data["iron"]), int(data.get("seconds", 12))], 11, Color("#d3bf98"), true)
		var value = button(line, "征召", recruit.bind(type), true)
		value.size_flags_horizontal = Control.SIZE_SHRINK_END
		value.disabled = sim.building_level(city_id, "barracks") < int(data["tier"]) or not sim.affordable(data)
		value.tooltip_text = "%s\n需要 %d 级兵营" % [data["role"], int(data["tier"])]


func recruit(type: String) -> void:
	var error = sim.recruit(city_id, type)
	refresh_sidebar()
	message("训练队列已更新。" if error.is_empty() else error)


func recruit_general() -> void:
	var error = sim.recruit_general(city_id)
	refresh_sidebar()
	message("将领已加入驻军。" if error.is_empty() else error)


func merge_unit(index: int) -> void:
	var error = sim.merge(city_id, index)
	scene.city(sim.state["cities"][city_id], selected_lot)
	refresh_sidebar()
	message("部队整编完成。" if error.is_empty() else error)


func navy_sidebar() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	label(sidebar, "海军与船坞", 18)
	if not city["coastal"] and not city.get("river_access", false):
		label(sidebar, "这里缺少海岸和通航河流。先将部队调往本国港口，再组织远征。", 14, Color("#b6c6bb"), true)
		return
	label(
		sidebar,
		(
			"运输帆船  %d 艘\n护航战船  %d 艘\n运载能力  %d 支小队"
			% [
				int(city["fleet"]["transport"]),
				int(city["fleet"]["warship"]),
				int(city["fleet"]["transport"]) * 6
			]
		),
		17
	)
	if not sim.owned(city_id):
		return
	var shipyard = sim.building_level(city_id, "shipyard")
	if shipyard == 0:
		label(sidebar, "在海岸或大河岸边选择港口位置。", 13, Color("#c8ba94"), true)
		button(sidebar, "选址建设港口", select_harbor, true)
		return
	label(sidebar, "港口船坞 · %d 级" % shipyard, 16, Color("#b9cdbd"))
	for type in Simulation.SHIPS:
		var data: Dictionary = Simulation.SHIPS[type]
		label(sidebar, data["name"], 16)
		label(
			sidebar, "每艘可运载 6 支小队" if type == "transport" else "护航远征，拦截敌方舰队", 12, Color("#a5bcb3")
		)
		var value = button(
			sidebar,
			"建造   " + cost_text(data) + " · %d秒" % int(data["seconds"]),
			build_ship.bind(type),
			true
		)
		value.disabled = not sim.affordable(data)
	label(sidebar, "跨大陆出征需足够运输船与至少一艘护航战船。舰队随行军锁定，登陆后驻泊港口。", 13, Color("#a8beb4"), true)


func select_harbor() -> void:
	city_tab = "construction"
	start_placement("shipyard")


func build_ship(type: String) -> void:
	var error = sim.build_ship(city_id, type)
	refresh_sidebar()
	message("船坞已开始造船。" if error.is_empty() else error)


func begin_route() -> void:
	var source = city_id
	show_world()
	route_source = source
	map.route_mode = true
	section_title.text = "调兵 · " + sim.state["cities"][source]["name"]
	section_subtitle.text = "选择目标城池，查看路线与兵力"
	refresh_sidebar()
	footer_actions()


func allocation_changed(value: float, index: int) -> void:
	allocations[index] = int(value)
	update_route_supply_label()


func update_route_supply_label() -> void:
	if not is_instance_valid(route_supply_label) or route_preview.is_empty() or not route_preview.get("error", "").is_empty():
		return
	var squads = 0
	for amount in allocations:
		squads += int(amount)
	var days = maxi(1, ceili(float(route_preview["duration"]) / Simulation.DAY_SECONDS))
	var food = squads * (days + 2)
	var available = int(sim.state["resources"]["food"])
	route_supply_label.text = "本次预扣%d粮（预计%d天行军 + 2天预备）· 国库%d粮%s" % [
		food, days, available, " · 粮草不足" if food > available else ""
	]
	route_supply_label.add_theme_color_override(
		"font_color", Color("#e5ac92") if food > available else Color("#b7c9bb")
	)


func route_sidebar() -> void:
	label(sidebar, "行军规划", 23)
	label(sidebar, "出发  " + sim.state["cities"][route_source]["name"], 16)
	if route_target < 0:
		label(sidebar, "选择一座直接相邻的城池。要攻打外国领地，先把军队调到与敌城相邻的边境城。", 14, Color("#a9bfb6"), true)
		return
	var target: Dictionary = sim.state["cities"][route_target]
	label(sidebar, "目标  " + target["name"], 18, map.owner_color(target["owner"]))
	label(sidebar, sim.owner_name(target["owner"]), 13, Color("#a9bfb6"))
	if not route_preview.get("error", "").is_empty():
		label(sidebar, route_preview["error"], 14, Color("#d3aa8d"), true)
		return
	label(
		sidebar,
		(
			"%s · 预计 %d 秒"
			% ["海路行军" if route_preview["sea"] else "陆路行军", ceili(route_preview["duration"])]
		),
		16,
		Color("#e0cca0")
	)
	var path_names: Array[String] = [sim.state["cities"][route_source]["name"]]
	for segment in route_preview["segments"]:
		path_names.append(
			("≈ " if segment["sea"] else "→ ") + sim.state["cities"][int(segment["to"])]["name"]
		)
	label(sidebar, "  ".join(path_names), 12, Color("#aac7bf"), true)
	label(sidebar, "每支小队每天消耗1粮。出征预扣行军天数加2天，供战斗与撤退使用。", 12, Color("#b5bd9d"), true)
	label(sidebar, "调出部队", 17)
	var units: Array = sim.state["cities"][route_source]["units"]
	for i in range(units.size()):
		var unit: Dictionary = units[i]
		var line = row(sidebar)
		var name = label(
			line, "%s Lv.%d" % [Simulation.UNITS[unit["type"]]["name"], int(unit["level"])], 13
		)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var spin = SpinBox.new()
		spin.min_value = 0
		spin.max_value = int(unit["count"])
		spin.value = int(allocations[i])
		spin.custom_minimum_size.x = 88
		spin.value_changed.connect(allocation_changed.bind(i))
		line.add_child(spin)
	if route_preview["sea"]:
		var fleet: Dictionary = sim.state["cities"][route_source]["fleet"]
		label(
			sidebar,
			(
				"可用舰队  %d 运输 / %d 战船\n总运力 %d 支小队"
				% [int(fleet["transport"]), int(fleet["warship"]), int(fleet["transport"]) * 6]
			),
			14,
			Color("#a6cbd1")
		)
	var travel_days = maxi(1, ceili(float(route_preview["duration"]) / Simulation.DAY_SECONDS))
	route_supply_label = label(sidebar, "", 13, Color("#b7c9bb"), true)
	update_route_supply_label()
	button(sidebar, "下令出发" if target["owner"] == "player" else "出征攻城", send_order, true)
	button(sidebar, "查看目标城池", open_city.bind(route_target))


func send_order() -> void:
	var error = sim.dispatch(route_source, route_target, allocations)
	if error.is_empty():
		show_world()
		message("行军已开始，地图显示部队位置与完整路线。")
	else:
		message(error)


func open_battle(battle: Dictionary) -> void:
	dismiss_battle_result()
	left_drag_active = false
	left_dragging = false
	panning = false
	orbiting = false
	scene.set_process(true)
	mode = "battle"
	active_battle = battle
	map.visible = false
	viewport_container.visible = true
	scene_input.visible = true
	route_source = -1
	sidebar_visible = true
	layout_interface()
	var order = sim.order_by_id(int(battle["order_id"]))
	if order.is_empty():
		show_world()
		return
	if battle["stage"] == "sea":
		var defender: Dictionary = sim.state["cities"][int(battle["target"])]
		if not battle.has("naval_max"):
			battle["naval_max"] = maxf(
				float(battle["naval_hp"]), int(order["fleet"]["warship"]) * 100.0
			)
		if not battle.has("naval_enemy_max"):
			battle["naval_enemy_max"] = maxf(
				float(battle["naval_enemy_hp"]), int(defender["fleet"]["warship"]) * 100.0
			)
	scene.battle(battle, order, sim.state["cities"][int(battle["target"])])
	last_stage = battle["stage"]
	section_title.text = (
		sim.state["cities"][int(battle["target"])]["name"]
		+ " · "
		+ ("海上交锋" if last_stage == "sea" else "城下之战")
	)
	section_subtitle.text = "舰队与驻军的战果决定城池归属"
	refresh_sidebar()
	footer_actions()


func battle_sidebar() -> void:
	var battle = active_battle
	label(sidebar, "战场指挥", 23)
	if battle.is_empty():
		return
	var naval = battle["stage"] == "sea"
	for side in ["player", "enemy"]:
		var heading = row(sidebar)
		var title = label(
			heading,
			"我方" if side == "player" else "守军",
			14,
			Color("#89cad2") if side == "player" else Color("#e99f88")
		)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number = label(heading, "", 12, Color("#d2d6c8"))
		var bar = ProgressBar.new()
		bar.custom_minimum_size = Vector2(320, 20)
		bar.show_percentage = false
		var background = StyleBoxFlat.new()
		background.bg_color = Color("#263737")
		background.set_corner_radius_all(5)
		var fill = StyleBoxFlat.new()
		fill.bg_color = Color("#5faab3") if side == "player" else Color("#c86d58")
		fill.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("background", background)
		bar.add_theme_stylebox_override("fill", fill)
		sidebar.add_child(bar)
		battle_bars.append({"bar": bar, "side": side, "number": number})
	if battle["over"]:
		label(sidebar, "战斗结算已生成", 18, Color("#e3ca92"))
		label(sidebar, "请查看中央结算卡片，选择下一步。", 12, Color("#9fb8b2"), true)
	else:
		label(sidebar, "舰炮自动交战，击败敌舰后登陆作战。" if naval else "驻军与远征军实时交战。", 13, Color("#aac0b5"), true)
		var order = sim.order_by_id(int(battle["order_id"]))
		if not order.is_empty():
			label(sidebar, "粮草充足" if bool(order.get("supplied", true)) else "粮草不足 · 攻击力降低30%", 13, Color("#a6c9b0") if bool(order.get("supplied", true)) else Color("#e5ac92"), true)
		if not naval:
			for item in [["guard", "盾阵推进"], ["advance", "全军突击"], ["flank", "侧翼包抄"]]:
				var value = button(
					sidebar, item[1], set_tactic.bind(item[0]), battle["tactic"] == item[0]
				)
				value.tooltip_text = {
					"guard": "降低双方伤害，减少我方损失", "advance": "增加输出和承伤", "flank": "平衡输出与防御"
				}[item[0]]
		button(sidebar, "撤军", retreat)
	update_dynamic()


func set_tactic(tactic: String) -> void:
	active_battle["tactic"] = tactic
	refresh_sidebar()


func retreat() -> void:
	sim.finish_battle(active_battle, false)
	refresh_sidebar()
	show_battle_result(active_battle)


func dismiss_battle_result() -> void:
	if is_instance_valid(battle_result_overlay):
		battle_result_overlay.queue_free()
	battle_result_overlay = null
	battle_result_order_id = -1


func show_battle_result(battle: Dictionary) -> void:
	if battle.is_empty() or not bool(battle.get("over", false)):
		return
	var order_id = int(battle.get("order_id", -1))
	if is_instance_valid(battle_result_overlay) and battle_result_order_id == order_id:
		return
	dismiss_battle_result()
	battle_result_order_id = order_id
	battle_result_overlay = Control.new()
	battle_result_overlay.name = "BattleResultOverlay"
	battle_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ui.add_child(battle_result_overlay)
	var dim = ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.06, .82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_result_overlay.add_child(dim)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_result_overlay.add_child(center)
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(700, 500)
	var card_style = StyleBoxFlat.new()
	card_style.bg_color = Color("#17282a")
	card_style.border_color = Color("#d1ad68")
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(12)
	card_style.shadow_color = Color(0, 0, 0, .55)
	card_style.shadow_size = 28
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 28)
	card.add_child(margin)
	var body = column(margin, 14)
	var target: Dictionary = sim.state["cities"][int(battle["target"])]
	var won = bool(battle["won"])
	var title = label(body, "战斗胜利" if won else "远征失败", 32, Color("#e8d18f") if won else Color("#e2a18e"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var subtitle = label(body, ("%s 已纳入灰松王国版图" if won else "部队未能突破 %s 的防线") % target["name"], 16, Color("#d5e0d2"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var divider = HSeparator.new()
	divider.add_theme_constant_override("separation", 10)
	body.add_child(divider)
	var result_row = row(body, 12)
	var stage_text = "海上交锋 · 登陆战" if battle.get("stage", "land") == "sea" else "城下攻防战"
	result_card(result_row, "战场", stage_text, target["name"])
	var player_ratio = clampf(float(battle.get("player_hp", 0)) / maxf(1.0, float(battle.get("player_max", 1))), 0.0, 1.0)
	var enemy_ratio = clampf(float(battle.get("enemy_hp", 0)) / maxf(1.0, float(battle.get("enemy_max", 1))), 0.0, 1.0)
	result_card(result_row, "我方战力", "%d%%" % int(player_ratio * 100.0), "结算后保留")
	result_card(result_row, "守军战力", "%d%%" % int(enemy_ratio * 100.0), "结算后剩余")
	var order = sim.order_by_id(order_id)
	var supply_text = "粮草供应正常"
	if not order.is_empty() and not bool(order.get("supplied", true)):
		supply_text = "远征中曾断粮，攻击力受到影响"
	label(body, supply_text, 13, Color("#e6ad8d") if "断粮" in supply_text else Color("#9fc7ae"), true)
	var note = "城池现在可以进入建设与驻军管理。" if won else "残部已撤回原路线，地图上的行军状态会继续更新。"
	label(body, note, 13, Color("#aabbb1"), true)
	var actions = row(body, 12)
	var return_button = button(actions, "返回世界地图", show_world, true)
	return_button.custom_minimum_size.y = 48
	if won:
		var city_button = button(actions, "查看城池", open_city.bind(int(battle["target"])))
		city_button.custom_minimum_size.y = 48


func result_card(parent: Node, title: String, value: String, detail: String) -> void:
	var card = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#21383a")
	style.border_color = Color("#3d5d5d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)
	var content = column(card, 5)
	var heading = label(content, title, 11, Color("#96b0aa"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var main = label(content, value, 17, Color("#f0d596"))
	main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var caption = label(content, detail, 11, Color("#aab9ae"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func update_dynamic() -> void:
	for item in job_labels:
		if not is_instance_valid(item["label"]):
			continue
		if item.has("job"):
			item["label"].text = (
				"%s  ·  剩余 %d 秒" % [item["name"], ceili(float(item["job"]["remaining"]))]
			)
		else:
			var order: Dictionary = item["order"]
			item["label"].text = (
				"%s → %s  ·  %s"
				% [
					sim.state["cities"][int(order["source"])]["name"],
					sim.state["cities"][int(order["target"])]["name"],
					(
						"交战中"
						if order["status"] == "battle"
						else (
							"%d 秒抵达"
							% ceili(maxf(0, float(order["duration"]) - float(order["elapsed"])))
						)
					)
				]
			)
	for item in battle_bars:
		var side: String = item["side"]
		if active_battle["stage"] == "sea":
			var maximum = "naval_max" if side == "player" else "naval_enemy_max"
			var current = (
				float(active_battle["naval_hp"])
				if side == "player"
				else float(active_battle["naval_enemy_hp"])
			)
			item["bar"].max_value = maxf(
				100.0, maxf(float(active_battle.get(maximum, current)), current)
			)
			item["bar"].value = maxf(
				0,
				(
					float(active_battle["naval_hp"])
					if side == "player"
					else float(active_battle["naval_enemy_hp"])
				)
			)
		else:
			item["bar"].max_value = (
				active_battle["player_max"] if side == "player" else active_battle["enemy_max"]
			)
			item["bar"].value = maxf(
				0, active_battle["player_hp"] if side == "player" else active_battle["enemy_hp"]
			)
		item["number"].text = "%d / %d" % [int(item["bar"].value), int(item["bar"].max_value)]


func _process(delta: float) -> void:
	if sim == null:
		return
	sim.tick(delta)
	for battle in sim.state["battles"]:
		if not battle["over"] and not battle.get("announced", false):
			battle["announced"] = true
			open_battle(battle)
			message("军队已抵达战场，可以选择战术或撤军。")
			break
	for battle in sim.state["battles"]:
		var changed = sim.battle_tick(battle, delta)
		if mode == "battle" and battle == active_battle and changed:
			if last_stage != battle["stage"]:
				open_battle(battle)
			else:
				scene.battle_pulse(battle)
			if battle["over"]:
				refresh_sidebar()
				show_battle_result(battle)
	if sim.revision != previous_revision:
		previous_revision = sim.revision
		update_header()
		map.set_regions(sim.state["cities"], city_id)
		if mode == "city":
			scene.city(sim.state["cities"][city_id], selected_lot)
		if mode == "world" and route_source >= 0 and route_target >= 0:
			route_preview = sim.route_plan(route_source, route_target)
			allocations.clear()
			for unit in sim.state["cities"][route_source]["units"]:
				allocations.append(int(unit["count"]))
		refresh_sidebar()
	ui_clock += delta
	save_clock += delta
	if ui_clock > .35:
		ui_clock = 0
		update_dynamic()
		map.set_orders(sim.state["orders"], route_preview.get("points", []))
	if save_clock >= 10:
		save_clock = 0
		sim.save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and sim != null:
		sim.save()
		get_tree().quit()


func expand_current_city() -> void:
	var error = sim.expand_city(city_id)
	message("城池拓建已开工。" if error.is_empty() else error)
	refresh_sidebar()


func building_card(
	parent: Node,
	type: String,
	title: String,
	subtitle: String,
	callback: Callable,
	active: bool = false
) -> Button:
	var value = button(parent, "", callback, active)
	value.custom_minimum_size = Vector2(154, 151)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content = VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 5
	content.offset_top = 5
	content.offset_right = -5
	content.offset_bottom = -5
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_child(content)
	var picture = TextureRect.new()
	picture.texture = load("res://assets/ui/buildings/" + type + ".png")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(136, 91)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(picture)
	var heading = label(content, title, 15, Color("#e9dcbd"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info = label(content, subtitle, 11, Color("#bfc4ae"))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return value
