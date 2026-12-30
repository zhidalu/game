extends Node3D

const Simulation = preload("res://scripts/kingdom_sim.gd")
const CourtUI = preload("res://scripts/court_ui.gd")
var court_tab = "officials"
var court_official = 0
var court_post = "finance"
var overview_tab = "summary"
var abdication_dialog: ConfirmationDialog
var game_paused = false
const RealmMap = preload("res://scripts/realm_map.gd")
const Settlement = preload("res://scripts/settlement_scene.gd")
var sim: RefCounted
var world_tab = "realm"
var nav_panel: PanelContainer
var nav_body: VBoxContainer
var build_tray: PanelContainer
var build_tray_body: VBoxContainer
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
var route_dispatch_button: Button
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
var trade_tab = "trade"
var army_tab = "garrison"
var construction_tab = "plan"
var realm_tab = "overview"
var diplomacy_nation = ""
var sidebar_header: VBoxContainer
var sidebar_actions: HBoxContainer
var title_font: SystemFont
var market_nation = ""
var market_resource = "wood"
var market_amount = 20
var market_tariff = 10
var national_tax_rate = 20
var market_quote_label: Label
var market_buy_button: Button
var market_sell_button: Button
var build_category = "all"
var save_window: Window
var save_list: VBoxContainer
var save_status: Label
var delete_slot_dialog: ConfirmationDialog
var demolish_dialog: ConfirmationDialog
var pending_delete_slot := 0
var pending_demolish_lot := -1
var event_window: Window
var event_event_id := ""
var event_error_label: Label
var battle_result_overlay: Control
var battle_result_order_id := -1
var header_panel: PanelContainer
var heading_panel: PanelContainer
var map_frame: PanelContainer
var sidebar_panel: PanelContainer
var footer_panel: PanelContainer
var sidebar_visible := false
var compact_layout := false
var header_identity: Control
var header_spacer: Control
var header_time_box: Control
var header_stack: BoxContainer
var header_primary: HBoxContainer
var header_secondary: HBoxContainer
var header_actions: HBoxContainer
var sidebar_tween: Tween
var drawer_tween: Tween
var status_tween: Tween


func _ready() -> void:
	sim = Simulation.new()
	city_id = int(sim.state["selected"])
	title_font = SystemFont.new()
	title_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	make_interface()
	DisplayServer.window_set_min_size(Vector2i(520, 600))
	var usable = DisplayServer.screen_get_usable_rect()
	if usable.size.x > 0 and usable.size.y > 0:
		var maximum = usable.size - Vector2i(24, 48)
		var window_size = DisplayServer.window_get_size()
		DisplayServer.window_set_size(Vector2i(mini(window_size.x, maximum.x), mini(window_size.y, maximum.y)))
	sidebar_visible = false
	show_world()
	DisplayServer.window_set_title("边境王冠 · 拓建与开荒")


func panel(parent: Control, rect: Rect2, color: Color = Color("#171d1c")) -> PanelContainer:
	var element = PanelContainer.new()
	element.position = rect.position
	element.size = rect.size
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#6d6046")
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.shadow_color = Color(0, 0, 0, .30)
	style.shadow_size = 8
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
	value.tooltip_text = text
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if size >= 18:
		value.add_theme_font_override("font", title_font)
	value.add_theme_font_size_override("font_size", size)
	value.add_theme_color_override("font_color", color)
	if wrap:
		value.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(value)
	return value


func button(parent: Node, text: String, callback: Callable, accent: bool = false) -> Button:
	var value = Button.new()
	value.text = text
	value.tooltip_text = text
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.custom_minimum_size = Vector2(0, 44)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.add_theme_font_size_override("font_size", 14)
	value.focus_mode = Control.FOCUS_ALL
	value.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#705c37") if accent else Color("#202a32")
	style.border_color = Color("#d7b672") if accent else Color("#4b535a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 10
	style.content_margin_right = 10
	value.add_theme_color_override("font_color", Color("#e9dfcc"))
	value.add_theme_color_override("font_hover_color", Color("#fff1c9"))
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
	var focus_style = style.duplicate()
	focus_style.bg_color = Color(0, 0, 0, 0)
	focus_style.border_color = Color("#f1d49c")
	value.add_theme_stylebox_override("focus", focus_style)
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
	apply_interface_theme()
	var background = ColorRect.new()
	background.color = Color("#0b1215")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.add_child(background)
	header_panel = panel(root_ui, Rect2(18, 14, 1404, 64), Color("#111820"))
	var header = header_panel
	header_stack = BoxContainer.new()
	header_stack.add_theme_constant_override("separation", 10)
	header_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_stack)
	header_primary = row(header_stack, 10)
	header_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var header_row = header_primary
	header_identity = column(header_row, 0)
	var identity = header_identity
	identity.custom_minimum_size.x = 160
	label(identity, "♜  边境王冠", 21, Color("#ead8ad"))
	label(identity, "F R O N T I E R   C R O W N", 9, Color("#a99673"))
	for item in [["gold", "国库"], ["food", "粮仓"], ["wood", "木材"], ["iron", "铁矿"]]:
		var metric_wrap = PanelContainer.new()
		metric_wrap.custom_minimum_size = Vector2(72, 42)
		metric_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var metric_style = StyleBoxFlat.new()
		metric_style.bg_color = Color("#172027")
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
		metric.custom_minimum_size.x = 0
		label(metric, item[1], 12, Color("#a7bcb3"))
		metric_labels[item[0]] = label(metric, "", 16, Color("#f0e5c9"))
	header_secondary = row(header_stack, 8)
	header_secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_actions = row(header_secondary, 6)
	header_actions.add_theme_constant_override("separation", 6)
	header_spacer = Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_secondary.add_child(header_spacer)
	header_time_box = row(header_secondary, 8)
	var time_box = header_time_box
	date_label = label(time_box, "", 11, Color("#d7d5c5"))
	date_label.custom_minimum_size.x = 158
	var save_button = button(time_box, "存档管理", save_game)
	save_button.custom_minimum_size = Vector2(92, 28)
	heading_panel = panel(root_ui, Rect2(24, 94, 520, 68), Color("#132326cc"))
	heading_panel.visible = false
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
	sidebar_panel = panel(root_ui, Rect2(0, 98, 394, 714), Color("#131b24f5"))
	sidebar_panel.z_index = 20
	var drawer = column(sidebar_panel, 14)
	sidebar_header = column(drawer, 8)
	sidebar_scroll = ScrollContainer.new()
	sidebar_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	drawer.add_child(sidebar_scroll)
	sidebar_actions = row(drawer, 8)
	sidebar = column(sidebar_scroll, 10)
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_panel = panel(root_ui, Rect2(18, 826, 1404, 30), Color("#101b1ecc"))
	footer_panel.z_index = 22
	footer = row(footer_panel, 12)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color("#abbfba"))
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(status_label)
	nav_panel = panel(root_ui, Rect2(), Color("#121b24f5"))
	nav_panel.z_index = 24
	var navigation_style = nav_panel.get_theme_stylebox("panel") as StyleBoxFlat
	navigation_style.content_margin_left = 10
	navigation_style.content_margin_right = 10
	nav_body = column(nav_panel, 5)
	build_tray = panel(root_ui, Rect2(), Color("#121b24f5"))
	build_tray.z_index = 23
	build_tray_body = column(build_tray, 8)
	root_ui.resized.connect(on_root_resized)
	call_deferred("layout_interface")
	update_header()


func layout_interface() -> void:
	if not is_instance_valid(root_ui):
		return
	var width = maxf(1, root_ui.size.x)
	var height = maxf(1, root_ui.size.y)
	compact_layout = width < 1250
	var narrow = width < 1100
	var header_height = 116.0 if narrow else 76.0
	var top = header_height + 12.0
	var bottom = height - 46.0
	var main_rect = Rect2(0, header_height, width, maxf(1, height - header_height - 34))
	map_frame.position = main_rect.position
	map_frame.size = main_rect.size
	map.position = main_rect.position
	map.size = main_rect.size
	viewport_container.position = main_rect.position
	viewport_container.size = main_rect.size
	viewport.size = Vector2i(main_rect.size)
	scene_input.position = main_rect.position
	scene_input.size = main_rect.size
	header_stack.vertical = narrow
	header_identity.visible = width >= 800
	header_identity.custom_minimum_size.x = 150 if not narrow else 130
	header_time_box.custom_minimum_size.x = 0
	header_spacer.visible = true
	header_secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	header_time_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	header_panel.position = Vector2.ZERO
	header_panel.size = Vector2(width, header_height)
	header_panel.z_index = 25
	heading_panel.hide()
	var navigation_width = 72.0 if narrow else 86.0
	nav_panel.position = Vector2(12, top)
	nav_panel.size = Vector2(navigation_width, 0)
	var left = navigation_width + 24.0
	var panel_width = minf(410.0 if not compact_layout else 370.0, width - left - 12.0)
	sidebar_panel.position = Vector2(width - panel_width - 12.0, top)
	sidebar_panel.size = Vector2(panel_width, maxf(1, bottom - top))
	sidebar.custom_minimum_size.x = 0
	sidebar_panel.visible = sidebar_visible
	footer_panel.position = Vector2(0, height - 34)
	footer_panel.size = Vector2(width, 34)
	var foot_style = footer_panel.get_theme_stylebox("panel") as StyleBoxFlat
	foot_style.content_margin_top = 6
	foot_style.content_margin_bottom = 6
	var construction_open = mode == "city" and city_tab == "construction" and construction_tab == "plan" and not market_open and sim.owned(city_id)
	var overlay_tray = narrow and sidebar_visible and construction_open
	var tray_height = 168.0 if height < 760 else 182.0
	build_tray.visible = construction_open
	build_tray.position = Vector2(left, bottom - tray_height)
	var tray_right = width - 12.0 if narrow or not sidebar_visible else sidebar_panel.position.x - 12.0
	build_tray.size = Vector2(maxf(1, tray_right - left), tray_height)
	if overlay_tray:
		sidebar_panel.size.y = maxf(1, bottom - top - tray_height - 10.0)
	fit_game_windows()


func fit_game_windows() -> void:
	var available = Vector2i(root_ui.size) - Vector2i(32, 48)
	for window in [save_window, event_window, demolish_dialog, delete_slot_dialog, abdication_dialog]:
		if not is_instance_valid(window):
			continue
		var preferred = Vector2i(760, 610) if window == save_window else Vector2i(620, 430)
		if window is ConfirmationDialog:
			preferred = Vector2i(460, 220)
		window.min_size = Vector2i(mini(440, available.x), mini(200 if window is ConfirmationDialog else 300, available.y))
		window.size = Vector2i(mini(preferred.x, available.x), mini(preferred.y, available.y))
		if window.visible:
			window.position = get_window().position + (Vector2i(root_ui.size) - window.size) / 2



func on_root_resized() -> void:
	if drawer_tween and drawer_tween.is_valid():
		drawer_tween.kill()
	if is_instance_valid(sidebar_panel):
		sidebar_panel.modulate.a = 1.0
	layout_interface()
	# Containers reflow existing controls, preserving unfinished form edits.
	if is_instance_valid(battle_result_overlay):
		dismiss_battle_result()
		show_battle_result(active_battle)


func toggle_sidebar() -> void:
	sidebar_visible = not sidebar_visible
	refresh_navigation()
	layout_interface()
	if sidebar_visible and is_instance_valid(sidebar_panel):
		var target_x = sidebar_panel.position.x
		sidebar_panel.position.x = target_x + 18
		sidebar_panel.modulate.a = 0.0
		if drawer_tween and drawer_tween.is_valid():
			drawer_tween.kill()
		drawer_tween = create_tween().set_parallel(true)
		drawer_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		drawer_tween.tween_property(sidebar_panel, "position:x", target_x, 0.18)
		drawer_tween.tween_property(sidebar_panel, "modulate:a", 1.0, 0.16)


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
		save_window.min_size = Vector2i(600, 450)
		save_window.theme = root_ui.theme
		save_window.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_MAIN_WINDOW_SCREEN
		save_window.close_requested.connect(save_window.hide)
		root_ui.add_child(save_window)
		var margin = MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 24)
		margin.add_theme_constant_override("margin_right", 24)
		margin.add_theme_constant_override("margin_top", 18)
		margin.add_theme_constant_override("margin_bottom", 18)
		var background = ColorRect.new()
		background.color = Color("#111b25")
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		save_window.add_child(background)
		save_window.add_child(margin)
		var content = column(margin, 12)
		label(content, "王国存档", 24, Color("#efdfb9"))
		label(content, "最多 8 个本机存档。自动保存会写入当前槽位。", 12, Color("#a9b8ad"), true)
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
	fit_game_windows()
	save_window.popup_centered()


func refresh_save_manager() -> void:
	if not is_instance_valid(save_list):
		return
	clear(save_list)
	for entry in sim.list_save_slots():
		var slot = int(entry["slot"])
		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style = StyleBoxFlat.new()
		style.bg_color = Color("#1c2934")
		style.border_color = Color("#bda272") if slot == sim.active_save_slot else Color("#435363")
		style.set_border_width_all(1)
		style.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", style)
		save_list.add_child(card)
		var body = column(card, 10)
		var heading = row(body)
		var title = label(heading, "存档 %02d" % slot, 17)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if slot == sim.active_save_slot:
			label(heading, "当前自动保存", 13, Color("#d8c395"))
		if bool(entry["exists"]):
			var valid = bool(entry.get("valid", true))
			var summary = "文件损坏，可覆盖保存" if not valid else "第 %d 天 · %s" % [int(entry.get("day", 1)), str(entry.get("city", "王国"))]
			note(body, summary, not valid)
			var actions = row(body, 8)
			var load_button = button(actions, "载入", load_slot_from_ui.bind(slot), true)
			load_button.disabled = not valid
			button(actions, "覆盖保存", save_slot_from_ui.bind(slot))
			var delete_button = button(actions, "删除", request_delete_slot.bind(slot))
			delete_button.add_theme_color_override("font_color", Color("#e6a58e"))
		else:
			note(body, "空槽位")
			button(body, "保存到此槽", save_slot_from_ui.bind(slot), true)
	save_status.text = "自动保存写入当前槽位。" if sim.active_save_slot > 0 else "选择槽位保存后启用自动保存。"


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
	dismiss_event_window()
	city_id = int(sim.state["selected"])
	selected_lot = -1
	show_world()
	save_window.hide()
	message("已载入 %d 号存档。" % slot)


func request_delete_slot(slot: int) -> void:
	pending_delete_slot = slot
	delete_slot_dialog.dialog_text = "确定删除 %d 号存档吗？此操作无法撤销。" % slot
	fit_game_windows()
	delete_slot_dialog.popup_centered()


func confirm_delete_slot() -> void:
	if sim.delete_slot(pending_delete_slot):
		message("已删除 %d 号存档。" % pending_delete_slot)
	else:
		message("存档删除失败。")
	refresh_save_manager()


func request_demolish(lot_id: int) -> void:
	if demolish_dialog == null:
		demolish_dialog = ConfirmationDialog.new()
		demolish_dialog.title = "拆除建筑"
		demolish_dialog.confirmed.connect(confirm_demolish)
		root_ui.add_child(demolish_dialog)
	pending_demolish_lot = lot_id
	var lot: Dictionary = sim.state["cities"][city_id]["lots"][lot_id]
	demolish_dialog.dialog_text = "确定拆除%s吗？建筑将变为空地，并回收约 35%% 的木材、铁矿和金币。" % Simulation.BUILDINGS[lot["type"]]["name"]
	fit_game_windows()
	demolish_dialog.popup_centered()


func confirm_demolish() -> void:
	var error = sim.demolish_building(city_id, pending_demolish_lot)
	if error.is_empty():
		selected_lot = -1
		scene.city(sim.state["cities"][city_id])
		message("建筑已拆除，部分建材已回收。")
	else:
		message(error)
	refresh_sidebar()
	pending_demolish_lot = -1


func message(text: String) -> void:
	if not text.is_empty():
		status_label.text = text
		status_label.modulate.a = 0.55
		if status_tween and status_tween.is_valid():
			status_tween.kill()
		status_tween = create_tween()
		status_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		status_tween.tween_property(status_label, "modulate:a", 1.0, 0.22)
	update_header()


func footer_actions() -> void:
	clear(header_actions)
	var pause_button = button(header_actions, "继续" if game_paused else "暂停", toggle_game_pause)
	pause_button.custom_minimum_size = Vector2(52, 42)
	if mode == "city" and sim.owned(city_id):
		var move_button = button(header_actions, "出征调兵", begin_route, true)
		move_button.custom_minimum_size = Vector2(100, 42)
	elif mode != "battle":
		var home_button = button(header_actions, "返回王都", open_city.bind(int(Simulation.WORLD["start"])))
		home_button.custom_minimum_size = Vector2(100, 42)
	if mode == "city":
		status_label.text = "左键拖动视角    ·    右键旋转    ·    滚轮缩放    ·    单击建筑查看详情"
	else:
		status_label.text = "拖动探索疆域    ·    滚轮缩放    ·    点击城池进入领地"
	refresh_navigation()
	layout_interface()


func navigate(section: String) -> void:
	if section == "world":
		show_world()
		return
	if section == "market":
		if not market_open:
			toggle_market()
		else:
			market_open = false
	elif section in ["realm", "policies", "diplomacy", "orders"]:
		if mode != "world" or route_source >= 0:
			show_world()
		market_open = false
		world_tab = section
	else:
		market_open = false
		city_tab = section
	sidebar_visible = true
	sidebar_scroll.scroll_vertical = 0
	refresh_sidebar()
	footer_actions()


func refresh_navigation() -> void:
	clear(nav_body)
	label(nav_body, "王  冠", 12, Color("#c5ae7e"))
	var items = [["realm", "王国"], ["policies", "政令"], ["diplomacy", "外交"], ["orders", "军情"], ["market", "贸易"]]
	if mode == "city":
		items = [["realm", "王国"], ["overview", "城池"], ["construction", "建设"], ["army", "驻军"], ["navy", "海军"], ["market", "贸易"]]
	if mode == "battle":
		items = []
	for item in items:
		var current_section = (world_tab if sidebar_visible else "realm") if mode == "world" else city_tab
		var active = (item[0] == "market" and market_open and sidebar_visible) or (not market_open and item[0] == current_section)
		var nav = button(nav_body, item[1], navigate.bind(item[0]), active)
		nav.custom_minimum_size = Vector2(48, 48 if root_ui.size.y < 740 else 62)
		nav.text = ""
		var nav_content = VBoxContainer.new()
		nav_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nav_content.offset_top = 6
		nav_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nav.add_child(nav_content)
		var icon = TextureRect.new()
		var icons = {"world":"map", "realm":"crown", "policies":"scroll", "diplomacy":"flag", "orders":"route", "market":"coins", "overview":"building-castle", "construction":"hammer", "army":"swords", "navy":"sailboat"}
		icon.texture = load("res://assets/ui/icons/" + icons[item[0]] + ".svg")
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(28, 24)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nav_content.add_child(icon)
		var nav_label = label(nav_content, item[1], 13, Color("#e4d6b8"))
		nav_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nav_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nav.tooltip_text = "打开" + item[1]
	var collapse = button(nav_body, "收起" if sidebar_visible else "展开", toggle_sidebar)
	collapse.custom_minimum_size = Vector2(48, 42)


func refresh_build_tray() -> void:
	clear(build_tray_body)
	if mode != "city" or city_tab != "construction" or market_open:
		return
	var top = row(build_tray_body, 6)
	for item in [["all", "全部"], ["living", "民生"], ["industry", "生产"], ["military", "军事"]]:
		var category = button(top, item[1], set_build_category.bind(item[0]), build_category == item[0])
		category.custom_minimum_size = Vector2(60, 32)
	var scroll = ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 96
	build_tray_body.add_child(scroll)
	var cards = row(scroll, 8)
	var groups = Simulation.Development.CATEGORIES
	for type in Simulation.BUILDINGS:
		if build_category != "all" and type not in groups[build_category]:
			continue
		var card = building_card(cards, type, Simulation.BUILDINGS[type]["name"], "直接选址", start_placement.bind(type), build_type == type)
		card.custom_minimum_size = Vector2(112, 96)
		var body = card.get_child(0)
		body.get_child(0).custom_minimum_size = Vector2(96, 48)
		body.get_child(2).hide()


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
	sidebar_visible = true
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
	scene.pitch = .62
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
							construction_tab = "plan"
							sidebar_visible = true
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
	refresh_navigation()
	refresh_build_tray()
	layout_interface()
	clear(sidebar)
	clear(sidebar_header)
	clear(sidebar_actions)
	route_dispatch_button = null
	route_supply_label = null
	job_labels.clear()
	battle_bars.clear()
	var title = "王国政务"
	var subtitle = "灰松王国"
	if market_open and mode != "battle":
		title = "资源与贸易"
		subtitle = "国库、市场与财政"
	elif mode == "battle":
		title = "战场指挥"
		subtitle = section_title.text
	elif mode == "world":
		title = {"realm":"王国政务", "policies":"王国政令", "diplomacy":"列国外交", "orders":"军情与行军"}.get(world_tab, "王国政务")
		if route_source >= 0:
			title = "行军规划"
			subtitle = sim.state["cities"][route_source]["name"]
	else:
		var city: Dictionary = sim.state["cities"][city_id]
		title = {"overview":"城池总览", "construction":"领地建设", "army":"驻军与征募", "navy":"港口与舰队"}.get(city_tab, "领地管理")
		subtitle = city["name"] + " · " + sim.owner_name(city["owner"])
	var heading = row(sidebar_header, 8)
	var text = column(heading, 4)
	label(text, title, 22, Color("#f0e5cf"))
	if root_ui.size.y >= 680 or city_tab != "construction":
		label(text, subtitle, 13, Color("#a8b7c5"), true)
	var close_button = button(heading, "×", toggle_sidebar)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.custom_minimum_size = Vector2(36, 36)
	if market_open and mode != "battle":
		panel_tabs(sidebar_header, [["trade", "交易"], ["tax", "税制"], ["stock", "库存"]], trade_tab, set_trade_tab)
		market_sidebar()
	elif mode == "battle":
		battle_sidebar()
	elif mode == "world":
		if route_source >= 0:
			route_sidebar()
		else:
			world_sidebar()
	else:
		match city_tab:
			"overview": overview_sidebar()
			"construction": construction_sidebar()
			"army": army_sidebar()
			"navy": navy_sidebar()
		city_job_queue()
	sidebar_actions.visible = sidebar_actions.get_child_count() > 0
	update_dynamic()
	animate_sidebar_content()


func animate_sidebar_content() -> void:
	if not sidebar_visible or not is_instance_valid(sidebar):
		return
	sidebar.modulate.a = 0.82
	if sidebar_tween and sidebar_tween.is_valid():
		sidebar_tween.kill()
	sidebar_tween = create_tween()
	sidebar_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sidebar_tween.tween_property(sidebar, "modulate:a", 1.0, 0.14)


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
	style.bg_color = Color("#18222b")
	style.border_color = Color("#424b50")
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
	var groups = Simulation.Development.CATEGORIES
	if category != "all" and selected_building_type not in groups[category]:
		selected_building_type = ""
	refresh_sidebar()


func set_tab(tab: String) -> void:
	sidebar_visible = true
	if city_tab != tab:
		sidebar_scroll.scroll_vertical = 0
	city_tab = tab
	refresh_sidebar()


func world_sidebar() -> void:
	if world_tab == "realm":
		panel_tabs(sidebar_header, [["overview", "国力"], ["objectives", "目标"], ["court", "朝廷"], ["reports", "奏报"]], realm_tab, set_panel_tab.bind("realm"))
		if realm_tab == "court":
			CourtUI.court(self)
			return
		if realm_tab == "reports":
			CourtUI.reports(self)
			return
		if realm_tab == "overview":
			var territory = 0
			var population = 0
			var fleet = 0
			var income = {"gold":0, "food":0, "wood":0, "iron":0}
			for i in range(sim.state["cities"].size()):
				var city: Dictionary = sim.state["cities"][i]
				if not sim.owned(i):
					continue
				territory += 1
				population += int(city["population"])
				fleet += int(city["fleet"]["warship"]) + int(city["fleet"]["transport"])
				var output = sim.city_income(i)
				for resource in income:
					income[resource] += int(output[resource])
			var realm = content_group(sidebar, "疆域与民生")
			stat_line(realm, "直属领地", "%d 座城池" % territory)
			stat_line(realm, "总人口", format_resource_amount(population))
			stat_line(realm, "舰队", "%d 艘" % fleet)
			var ledger = content_group(sidebar, "每日城池产出")
			income_ledger(ledger, income)
			button(sidebar_actions, "进入王都", open_city.bind(int(Simulation.WORLD["start"])), true)
			button(sidebar_actions, "前往海港", open_city.bind(int(Simulation.WORLD["home_port"])))
		else:
			for objective in Simulation.OBJECTIVES:
				var body = content_group(sidebar, objective["name"], sim.objective_status(objective))
				note(body, objective["detail"])
				var line = row(body)
				var reward = label(line, "奖励 %d 金" % objective["reward"], 14, Color("#d8c395"))
				reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var claimed = bool(sim.state["objectives"].get(objective["id"], false))
				var completed = sim.objective_progress(objective["id"]) >= int(objective["target"])
				var claim = button(line, "已领取" if claimed else ("领取奖励" if completed else "未完成"), claim_objective.bind(objective["id"]), completed and not claimed)
				claim.size_flags_horizontal = Control.SIZE_SHRINK_END
				claim.disabled = claimed or not completed
			button(sidebar_actions, "经营指引", show_tutorial)
	elif world_tab == "policies":
		for policy_id in Simulation.POLICIES:
			var policy: Dictionary = Simulation.POLICIES[policy_id]
			var active = policy_id == sim.state.get("policy", "development")
			var body = content_group(sidebar, policy["name"], "执行中" if active else "")
			note(body, policy["detail"])
			var action = button(body, "当前政令" if active else "颁布政令", set_policy.bind(policy_id), not active)
			action.disabled = active
		CourtUI.reforms(self)
	elif world_tab == "diplomacy":
		if diplomacy_nation.is_empty():
			diplomacy_nation = Simulation.WORLD["factions"][1]["id"]
		nation_selector(sidebar_header, diplomacy_nation, select_diplomacy_nation)
		var body = content_group(sidebar, sim.owner_name(diplomacy_nation))
		var count = sim.state["cities"].filter(func(city): return city["owner"] == diplomacy_nation).size()
		stat_line(body, "控制城池", "%d 座" % count)
		stat_line(body, "国家传统", sim.nation_trait(diplomacy_nation))
		var score = sim.diplomacy_score(diplomacy_nation)
		stat_line(body, "外交关系", "%+d" % score, Color("#b8cfae") if score >= 20 else Color("#d8c395"))
		var pact = diplomacy_nation in sim.state["trade_routes"]
		stat_line(body, "贸易协定", "已签订" if pact else "未签订")
		var envoy = content_group(sidebar, "派遣使团")
		note(envoy, "花费 60 金币，外交关系提高 12。")
		var action = button(envoy, "派遣使团", improve_diplomacy.bind(diplomacy_nation))
		action.disabled = int(sim.state["resources"]["gold"]) < 60
		var trade = content_group(sidebar, "建立商路")
		note(trade, "关系达到 20 后，可花费 140 金币签约，获得每日商路收入。")
		var treaty = button(trade, "商约已生效" if pact else "签订商约", establish_trade_pact.bind(diplomacy_nation), not pact)
		treaty.disabled = pact or score < 20 or int(sim.state["resources"]["gold"]) < 140
		CourtUI.diplomacy(self)
	else:
		var orders = content_group(sidebar, "行军命令", "%d 支" % sim.state["orders"].size())
		if sim.state["orders"].is_empty():
			note(orders, "暂无行军部队。进入本国城池后，使用顶部的出征调兵。")
		for order in sim.state["orders"]:
			var body = content_group(orders, sim.state["cities"][int(order["source"])]["name"] + " → " + sim.state["cities"][int(order["target"])]["name"])
			var value = label(body, "", 14, Color("#b8cfae"), true)
			job_labels.append({"label":value, "order":order, "compact":true})
		var pending = sim.state["battles"].filter(func(battle): return not battle["over"])
		var battles = content_group(sidebar, "交战中", "%d 处" % pending.size())
		if pending.is_empty():
			note(battles, "当前没有交战。")
		for battle in pending:
			button(battles, sim.state["cities"][int(battle["target"])]["name"] + " · 进入战场", open_battle.bind(battle), true)


func toggle_market() -> void:
	sidebar_visible = true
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
	dialog.min_size = Vector2i(mini(440, int(root_ui.size.x) - 32), 260)
	dialog.size = Vector2i(mini(560, int(root_ui.size.x) - 32), mini(360, int(root_ui.size.y) - 48))
	dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_ui.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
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
	market_quote_label.text = "买入支付  %d 金\n其中关税  %d 金\n卖出入账  %d 金" % [int(buying["total"]), int(buying["duty"]), int(selling["total"])]
	var nation: Dictionary = sim.state["trade"]["nations"][market_nation]
	var active = sim.state["cities"].any(func(city): return city["owner"] == market_nation)
	if is_instance_valid(market_buy_button):
		market_buy_button.disabled = not active or int(nation["stock"][market_resource]) < market_amount or int(sim.state["resources"]["gold"]) < int(buying["total"])
	if is_instance_valid(market_sell_button):
		market_sell_button.disabled = not active or int(sim.state["resources"][market_resource]) < market_amount or int(nation["gold"]) < int(selling["total"])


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


func set_trade_tab(tab: String) -> void:
	trade_tab = tab
	sidebar_scroll.scroll_vertical = 0
	refresh_sidebar()


func market_sidebar() -> void:
	var names = {"gold":"金币", "food":"粮草", "wood":"木材", "iron":"铁矿"}
	if trade_tab == "stock":
		var income = {"gold":0, "food":0, "wood":0, "iron":0}
		for i in range(sim.state["cities"].size()):
			if sim.owned(i):
				var output = sim.city_income(i)
				for resource in income:
					income[resource] += int(output[resource])
		var stock = content_group(sidebar, "国库库存")
		for resource in names:
			stat_line(stock, names[resource], format_resource_amount(int(sim.state["resources"][resource])))
		var ledger = content_group(sidebar, "每日城池产出")
		income_ledger(ledger, income)
		var costs = content_group(sidebar, "一级建筑费用")
		for type in Simulation.BUILDINGS:
			var cost = sim.construction_cost(type, 1)
			label(costs, Simulation.BUILDINGS[type]["name"], 14)
			resource_cost(costs, cost)
		return
	if trade_tab == "tax":
		var tax = content_group(sidebar, "居民赋税")
		stat_line(tax, "执行税率", "%d%%" % int(sim.state["tax"]["rate"]))
		stat_line(tax, "上日征收", "%d 金" % int(sim.state["tax"]["last_revenue"]))
		var resident_row = row(tax)
		var resident_tax = SpinBox.new()
		resident_tax.min_value = 0
		resident_tax.max_value = 30
		resident_tax.step = 5
		resident_tax.suffix = "%"
		resident_tax.value = national_tax_rate
		resident_tax.custom_minimum_size = Vector2(110, 44)
		resident_row.add_child(resident_tax)
		resident_tax.value_changed.connect(update_national_tax_rate)
		button(resident_row, "应用居民税", apply_national_tax_rate, true)
		note(tax, "超过 20% 会放缓人口增长，超过 25% 会降低民心。")
		var customs = content_group(sidebar, "进口关税")
		stat_line(customs, "执行税率", "%d%%" % int(sim.state["trade"]["tariff"]))
		stat_line(customs, "上日收入", "%d 金" % int(sim.state["trade"]["last_revenue"]))
		var tariff_row = row(customs)
		var tariff = SpinBox.new()
		tariff.min_value = 0
		tariff.max_value = 50
		tariff.step = 5
		tariff.suffix = "%"
		tariff.value = market_tariff
		tariff.custom_minimum_size = Vector2(110, 44)
		tariff_row.add_child(tariff)
		tariff.value_changed.connect(update_market_tariff)
		button(tariff_row, "应用关税", apply_market_tariff, true)
		note(customs, "买入报价包含进口关税。较高税率会减少民间贸易量。")
		return
	var partner = content_group(sidebar, "贸易对象")
	nation_selector(partner, market_nation, select_market_nation)
	var nation: Dictionary = sim.state["trade"]["nations"][market_nation]
	stat_line(partner, "对方国库", "%s 金" % format_resource_amount(int(nation["gold"])))
	stat_line(partner, "对方关税", "%d%%" % int(nation["tariff"]))
	var prices = content_group(sidebar, "市场报价", "买入 10 单位")
	for resource in ["food", "wood", "iron"]:
		var quote = sim.market_quote(market_nation, resource, true, 10)
		var line = row(prices)
		var name = label(line, names[resource], 14)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(line, "存量 %d" % int(nation["stock"][resource]), 13, Color("#aab9c7"))
		var price = label(line, "%d 金" % int(quote["total"]), 15, Color("#d8c395"))
		price.custom_minimum_size.x = 68
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var order = content_group(sidebar, "交易订单")
	var resource_selector = OptionButton.new()
	resource_selector.custom_minimum_size.y = 44
	resource_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order.add_child(resource_selector)
	for resource in ["food", "wood", "iron"]:
		resource_selector.add_item(names[resource])
		var index = resource_selector.item_count - 1
		resource_selector.set_item_metadata(index, resource)
		if resource == market_resource:
			resource_selector.select(index)
	resource_selector.item_selected.connect(select_market_resource.bind(resource_selector))
	var quantity = row(order)
	var quantity_label = label(quantity, "交易数量", 14)
	quantity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount = SpinBox.new()
	amount.min_value = 1
	amount.max_value = 1000
	amount.value = market_amount
	amount.custom_minimum_size = Vector2(130, 44)
	quantity.add_child(amount)
	amount.value_changed.connect(update_market_amount)
	market_quote_label = label(order, "", 14, Color("#d8c395"), true)
	market_buy_button = button(sidebar_actions, "买入", perform_trade.bind(true), true)
	market_sell_button = button(sidebar_actions, "出售", perform_trade.bind(false))
	update_market_quote()


func stat_line(parent: Node, title: String, value: String, tint: Color = Color("#e6d5b0")) -> void:
	var line = row(parent, 10)
	line.custom_minimum_size.y = 32
	var name = label(line, title, 14, Color("#b5c3d0"))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount = label(line, value, 16, tint)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var divider = HSeparator.new()
	divider.modulate = Color("#46515c80")
	divider.add_theme_constant_override("separation", 1)
	parent.add_child(divider)


func overview_sidebar() -> void:
	panel_tabs(sidebar_header, [["summary", "总览"], ["governance", "治理"]], overview_tab, func(tab): overview_tab = tab; refresh_sidebar())
	if overview_tab == "governance":
		CourtUI.governance(self)
		return
	var city: Dictionary = sim.state["cities"][city_id]
	var inner = 0
	var outer = 0
	for lot in city["lots"]:
		if lot["type"] == "empty":
			continue
		if Simulation.Land.district(Vector2(lot["position"][0], lot["position"][1])) == "内城":
			inner += 1
		else:
			outer += 1
	var people = content_group(sidebar, "领地民生", city.get("prosperity", "城镇"))
	stat_line(people, "人口 / 容量", "%d / %d" % [int(city["population"]), sim.population_capacity(city_id)])
	stat_line(people, "民心", "%d / 100" % int(city["loyalty"]))
	stat_line(people, "驻军 / 总军力", "%d 支 / %d" % [sim.unit_count(city["units"]), int(sim.power(city["units"]))])
	stat_line(people, "内城 / 外城", "%d / %d 功能区" % [inner, outer])
	var economy = content_group(sidebar, "每日收支", "本城净产量")
	var income = sim.city_income(city_id)
	income_ledger(economy, income)
	note(economy, "居民赋税已计入金币收入，当前 %d 金 / 日。" % int(income["tax"]))
	if sim.owned(city_id):
		button(sidebar_actions, "规划建设", set_tab.bind("construction"), true)
		button(sidebar_actions, "管理驻军", set_tab.bind("army"))
	else:
		note(sidebar, "此城由%s管理，可从本国城池规划出征。" % sim.owner_name(city["owner"]))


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
	panel_tabs(sidebar_header, [["plan", "选址"], ["built", "建筑"], ["land", "拓建"]], construction_tab, set_panel_tab.bind("construction"))
	if not sim.owned(city_id):
		note(sidebar, "此领地由其他国家管理。")
		return
	if construction_tab == "land":
		var body = content_group(sidebar, "辖区拓建", "%d / 2 阶段" % int(city.get("expansion_stage", 0)))
		var stage = int(city.get("expansion_stage", 0))
		if stage < Simulation.EXPANSIONS.size():
			var cost: Dictionary = Simulation.EXPANSIONS[stage]
			note(body, "扩大可建设区域，并向外延伸城墙。")
			resource_cost(body, cost)
			var expanding = city["jobs"].any(func(job): return job["kind"] == "expansion")
			var expand = button(body, "正在拓建" if expanding else "拓建辖区与城墙", expand_current_city, true)
			expand.disabled = expanding or not sim.affordable(cost)
		else:
			note(body, "辖区已完成全部拓建。")
		var clear_land = content_group(sidebar, "林地与道路")
		note(clear_land, "每棵树提供 6 木材。林地清理完成后即可安排建筑。")
		button(clear_land, "伐木开荒", start_placement.bind("clearing"))
		button(clear_land, "修建道路", start_placement.bind("road"))
		return
	if construction_tab == "built":
		var body = content_group(sidebar, "本城功能区", "点击定位与升级")
		for i in range(city["lots"].size()):
			var lot: Dictionary = city["lots"][i]
			if lot["type"] == "empty":
				continue
			var line = row(body)
			var info = column(line, 3)
			label(info, Simulation.BUILDINGS[lot["type"]]["name"], 15)
			label(info, "%d 级 · %s" % [int(lot["level"]), Simulation.Land.district(Vector2(lot["position"][0], lot["position"][1]))], 13, Color("#aab9c7"))
			var locate = button(line, "查看", focus_building.bind(i))
			locate.size_flags_horizontal = Control.SIZE_SHRINK_END
		return
	if not build_type.is_empty():
		var title = {"road":"铺设道路", "clearing":"伐木开荒"}.get(build_type, Simulation.BUILDINGS.get(build_type, {"name":"建筑"})["name"])
		var body = content_group(sidebar, title, "正在选址")
		note(body, "移动鼠标预览，左键确认位置。按 R 旋转，按 Esc 取消。")
		stat_line(body, "建设费用", cost_text(sim.construction_cost(build_type, 1)) if build_type in Simulation.BUILDINGS else "无需资源")
		stat_line(body, "当前状态", "等待选择地块")
		button(sidebar_actions, "取消选址", cancel_placement, true)
		button(sidebar_actions, "返回建筑目录", cancel_placement)
		return
	if not selected_building_type.is_empty():
		building_details(selected_building_type, city)
		return
	if selected_lot >= 0 and selected_lot < city["lots"].size():
		var lot: Dictionary = city["lots"][selected_lot]
		if lot["type"] != "empty":
			var body = content_group(sidebar, Simulation.BUILDINGS[lot["type"]]["name"], "%d 级" % int(lot["level"]))
			note(body, building_effect_text(lot["type"], int(lot["level"])))
			if not sim.lot_job(city_id, selected_lot).is_empty():
				note(body, "此建筑正在施工。")
			elif int(lot["level"]) < 3:
				var next_level = int(lot["level"]) + 1
				var cost = sim.construction_cost(lot["type"], next_level)
				var upgrade = content_group(sidebar, "升级后", "%d 级" % next_level)
				note(upgrade, building_effect_text(lot["type"], next_level))
				resource_cost(upgrade, cost)
				var locked = lot["type"] != "hall" and next_level > sim.building_level(city_id, "hall") + 1
				if locked:
					note(upgrade, "需要先提升议政厅等级。", true)
				var action = button(sidebar_actions, "升级至 %d 级" % next_level, construct.bind(lot["type"]), true)
				action.disabled = locked or not sim.affordable(cost)
			else:
				note(body, "建筑已达最高等级。")
			if lot["type"] != "hall" and sim.lot_job(city_id, selected_lot).is_empty():
				var demolish = button(sidebar_actions, "拆除建筑", request_demolish.bind(selected_lot))
				demolish.add_theme_color_override("font_color", Color("#e6a58e"))
			return
	var guide = content_group(sidebar, "规划功能区")
	note(guide, "从下方图片目录选择建筑，可查看用途、费用与选址条件。")
	var tools = content_group(sidebar, "土地准备")
	button(tools, "伐木开荒", start_placement.bind("clearing"))
	button(tools, "修建道路", start_placement.bind("road"))
	note(tools, "林地清理完成后可建设。每棵树提供 6 木材。")


func show_building_details(type: String) -> void:
	sidebar_visible = true
	sidebar_scroll.scroll_vertical = 0
	cancel_placement()
	selected_lot = -1
	selected_building_type = type
	construction_tab = "plan"
	refresh_sidebar()


func building_effect_text(type: String, level: int) -> String:
	if Simulation.Development.BUILDINGS.has(type):
		return Simulation.Development.effect(type, level)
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
	var picture = TextureRect.new()
	picture.texture = load("res://assets/ui/buildings/" + type + ".png")
	picture.custom_minimum_size = Vector2(0, 130)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sidebar.add_child(picture)
	var effect = content_group(sidebar, data["name"], "新建 1 级")
	note(effect, building_effect_text(type, 1))
	var cost = sim.construction_cost(type, 1)
	var expense = content_group(sidebar, "建设投入", "约 %d 秒" % ceili(float(cost["seconds"])))
	resource_cost(expense, cost)
	if not sim.affordable(cost):
		note(expense, "红色资源不足，可在贸易中购入。", true)
	var placement = content_group(sidebar, "选址条件")
	var locked = type == "shipyard" and not (city["coastal"] or city.get("river_access", false))
	locked = locked or (type == "watermill" and not city.get("river_access", false))
	if type == "watermill":
		note(placement, "仅可在大河的陆地岸边建设，海岸不能替代河岸。请先清理林地。")
	elif type == "shipyard":
		note(placement, "紧贴海岸或通航大河岸边，保留船只出入水面的空间。")
	else:
		note(placement, "先清理林地，选择平缓空地，并避开道路、城墙与其他功能区。")
	if locked:
		note(placement, "本城没有可用河岸。" if type == "watermill" else "本城没有可用港口岸线。", true)
	var action = button(sidebar_actions, "选择位置建设", start_placement.bind(type), true)
	action.disabled = locked or not sim.affordable(cost)


func focus_building(index: int) -> void:
	construction_tab = "plan"
	cancel_placement()
	selected_building_type = ""
	select_lot(index)
	var point = sim.state["cities"][city_id]["lots"][index]["position"]
	scene.camera_target = scene.ground(Vector2(point[0], point[1]), 1.0)
	scene.distance = 48
	scene.update_camera()


func start_placement(type: String) -> void:
	sidebar_visible = true
	construction_tab = "plan"
	placement_has_ground = false
	build_type = type
	selected_building_type = ""
	build_rotation = 0.0
	road_start = {}
	selected_lot = -1
	city_tab = "construction"
	refresh_sidebar()


func cancel_placement() -> void:
	placement_has_ground = false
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
	if build_type.is_empty() or not placement_has_ground:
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
		var placed_type = build_type
		if placed_type not in ["road", "clearing"]:
			# 建筑是一次性操作。完成后退出预览，避免误触连续建造同类建筑。
			build_type = ""
			road_start = {}
			scene.clear_preview()
		scene.city(sim.state["cities"][city_id])
		refresh_sidebar()
		message(
			{"road": "道路已建成。", "clearing": "已安排伐木队，清理完成后即可建设。"}.get(
				placed_type, "功能区已开工，已退出选址。"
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
			if placement_has_ground:
				update_placement(scene_input.get_local_mouse_position() * Vector2(viewport.size) / scene_input.size)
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
	picture.custom_minimum_size = Vector2(64 if compact_layout else 84, 70)
	line.add_child(picture)
	return line


func army_sidebar() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	panel_tabs(sidebar_header, [["garrison", "驻军"], ["recruit", "征募"], ["general", "将领"]], army_tab, set_panel_tab.bind("army"))
	var owned = sim.owned(city_id)
	if army_tab == "garrison":
		var body = content_group(sidebar, "兵力与补给")
		stat_line(body, "驻军 / 军力", "%d 支 / %d" % [sim.unit_count(city["units"]), int(sim.power(city["units"]))])
		stat_line(body, "驻军耗粮", "%d / 日" % sim.unit_count(city["units"]))
		for i in range(city["units"].size()):
			var unit: Dictionary = city["units"][i]
			var data: Dictionary = Simulation.UNITS[unit["type"]]
			var troop = content_group(sidebar, data["name"], "%d 级" % int(unit["level"]))
			var line = unit_card(troop, unit["type"])
			var info = column(line, 5)
			label(info, "%d 支小队" % int(unit["count"]), 18)
			label(info, "军力 %d" % int(sim.power([unit])), 14, Color("#d8c395"))
			note(info, data["role"])
			if owned:
				var merge = button(troop, "整编升级 · %d 铁" % (int(unit["level"]) * 7), merge_unit.bind(i))
				merge.disabled = int(unit["count"]) < 2 or int(unit["level"]) >= 3 or int(sim.state["resources"]["iron"]) < int(unit["level"]) * 7
				merge.tooltip_text = "两支同级小队合并为一支高一级小队，最高三级。"
		if owned:
			button(sidebar_actions, "出征调兵", begin_route, true)
	elif army_tab == "recruit":
		if not owned:
			note(sidebar, "此城由其他国家管理。")
			return
		var level = sim.building_level(city_id, "barracks")
		stat_line(sidebar, "本城军营", "%d 级" % level)
		for type in Simulation.UNITS:
			var data: Dictionary = Simulation.UNITS[type]
			var body = content_group(sidebar, data["name"], "需 %d 级军营" % int(data["tier"]))
			var line = unit_card(body, type)
			var info = column(line, 5)
			note(info, data["role"])
			label(info, "征用 10 人 · %d 秒" % int(data.get("seconds", 12)), 13, Color("#b3c4d2"))
			resource_cost(body, data)
			var locked = level < int(data["tier"])
			var action = button(body, "军营等级不足" if locked else "训练 1 支小队", recruit.bind(type), not locked)
			action.disabled = locked or not sim.affordable(data) or int(city["population"]) < 10
			var batch = button(body, "训练 3 支", recruit_batch.bind(type, 3))
			batch.disabled = locked or int(city["population"]) < 30
	else:
		var body = content_group(sidebar, "城池将领")
		if city.get("general", {}).is_empty():
			note(body, "本城尚无将领。将领随军出征可提供 8% 基础战力。")
			if owned:
				resource_cost(body, {"gold":180})
				var hire = button(sidebar_actions, "招募将领", recruit_general, true)
				hire.disabled = int(sim.state["resources"]["gold"]) < 180
		else:
			var general: Dictionary = city["general"]
			label(body, general["name"], 20)
			stat_line(body, "特长", general["trait"])
			note(body, general["bonus"])
			note(body, "随军出征提供 8% 基础战力。")


func recruit(type: String) -> void:
	var error = sim.recruit(city_id, type)
	refresh_sidebar()
	message("训练队列已更新。" if error.is_empty() else error)


func recruit_batch(type: String, amount: int) -> void:
	var error = sim.recruit_batch(city_id, type, amount)
	refresh_sidebar()
	message("已批量加入训练队列。" if error.is_empty() else error)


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
	var body = content_group(sidebar, "驻泊舰队")
	stat_line(body, "运输帆船", "%d 艘" % int(city["fleet"]["transport"]))
	stat_line(body, "护航战船", "%d 艘" % int(city["fleet"]["warship"]))
	stat_line(body, "总运载能力", "%d 支小队" % (int(city["fleet"]["transport"]) * 6))
	if not city["coastal"] and not city.get("river_access", false):
		note(sidebar, "此城没有海岸或通航河岸。海军远征需从港口城池出发。", true)
		return
	if not sim.owned(city_id):
		return
	var shipyard = sim.building_level(city_id, "shipyard")
	if shipyard == 0:
		note(sidebar, "尚未建造港口。选择紧贴海岸或通航河岸的空地建设船坞。")
		button(sidebar_actions, "选址建设港口", select_harbor, true)
		return
	for type in Simulation.SHIPS:
		var data: Dictionary = Simulation.SHIPS[type]
		var ship = content_group(sidebar, data["name"], "%d 秒" % int(data["seconds"]))
		note(ship, "每艘运载 6 支小队" if type == "transport" else "海上护航与交战")
		resource_cost(ship, data)
		var action = button(ship, "建造 1 艘", build_ship.bind(type), true)
		action.disabled = not sim.affordable(data)
	var rules = content_group(sidebar, "远征条件", "%d 级港口" % shipyard)
	note(rules, "需要足够运输船，以及至少一艘护航战船。舰队随军出发，登陆后驻泊目标港口。")


func select_harbor() -> void:
	city_tab = "construction"
	start_placement("shipyard")


func build_ship(type: String) -> void:
	var error = sim.build_ship(city_id, type)
	refresh_sidebar()
	message("船坞已开始造船。" if error.is_empty() else error)


func begin_route() -> void:
	sidebar_visible = true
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
	update_route_dispatch_button()


func route_dispatch_blocker() -> String:
	if route_source < 0 or route_target < 0 or route_target >= sim.state["cities"].size():
		return "请先选择目标城池。"
	if not route_preview.get("error", "").is_empty():
		return str(route_preview["error"])
	var units: Array = sim.state["cities"][route_source]["units"]
	if allocations.size() != units.size():
		return "驻军已变化，请重新选择兵力。"
	var squads := 0
	for index in range(allocations.size()):
		var count = int(allocations[index])
		if count < 0 or count > int(units[index]["count"]):
			return "可调兵力不足。"
		squads += count
	if squads == 0:
		return "请选择至少一支出征小队。"
	var fleet: Dictionary = sim.state["cities"][route_source]["fleet"]
	if bool(route_preview.get("sea", false)):
		if int(fleet["transport"]) * 6 < squads:
			return "运输船容量不足，每艘可搭载 6 支小队。"
		if int(fleet["warship"]) < 1:
			return "跨海出征需要至少 1 艘护航战船。"
	var march_days = maxi(1, ceili(float(route_preview["duration"]) / Simulation.DAY_SECONDS))
	var needed_food = squads * (march_days + 2)
	if int(sim.state["resources"]["food"]) < needed_food:
		return "粮草不足，需要预留%d粮。" % needed_food
	return ""


func update_route_dispatch_button() -> void:
	if not is_instance_valid(route_dispatch_button):
		return
	var blocker = route_dispatch_blocker()
	route_dispatch_button.disabled = not blocker.is_empty()
	route_dispatch_button.tooltip_text = blocker if not blocker.is_empty() else "确认部队、运输能力和预留粮草后出发。"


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
	var journey = content_group(sidebar, "行军路线")
	stat_line(journey, "出发", sim.state["cities"][route_source]["name"])
	if route_target < 0:
		note(journey, "在地图上选择直接相邻的城池。攻打外国领地前，需先将军队调往相邻的本国边境城。")
		return
	var target: Dictionary = sim.state["cities"][route_target]
	stat_line(journey, "目标", target["name"], map.owner_color(target["owner"]))
	stat_line(journey, "所属", sim.owner_name(target["owner"]))
	if not route_preview.get("error", "").is_empty():
		note(journey, route_preview["error"], true)
		return
	stat_line(journey, "方式", "海路行军" if route_preview["sea"] else "陆路行军")
	stat_line(journey, "预计耗时", "%d 秒" % ceili(route_preview["duration"]))
	var troops = content_group(sidebar, "调出部队", "输入小队数量")
	var units: Array = sim.state["cities"][route_source]["units"]
	for i in range(units.size()):
		var unit: Dictionary = units[i]
		var line = row(troops)
		var name = label(line, "%s Lv.%d\n可用 %d 支" % [Simulation.UNITS[unit["type"]]["name"], int(unit["level"]), int(unit["count"])], 14)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var spin = SpinBox.new()
		spin.min_value = 0
		spin.max_value = int(unit["count"])
		spin.value = int(allocations[i])
		spin.custom_minimum_size = Vector2(100, 44)
		spin.value_changed.connect(allocation_changed.bind(i))
		line.add_child(spin)
	var supplies = content_group(sidebar, "运输与粮草")
	if route_preview["sea"]:
		var fleet: Dictionary = sim.state["cities"][route_source]["fleet"]
		stat_line(supplies, "运输船 / 战船", "%d / %d 艘" % [int(fleet["transport"]), int(fleet["warship"])])
		stat_line(supplies, "运力上限", "%d 支小队" % (int(fleet["transport"]) * 6))
	route_supply_label = label(supplies, "", 14, Color("#b7c9bb"), true)
	update_route_supply_label()
	note(supplies, "每支小队每日消耗 1 粮。出发时预留行军所需粮草及 2 天战斗、撤退储备。")
	route_dispatch_button = button(sidebar_actions, "下令出发" if target["owner"] == "player" else "出征攻城", send_order, true)
	button(sidebar_actions, "查看目标", open_city.bind(route_target))
	update_route_dispatch_button()


func send_order() -> void:
	var blocker = route_dispatch_blocker()
	if not blocker.is_empty():
		message(blocker)
		return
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
	var visual_order = order.duplicate(true)
	var visual_defender = sim.state["cities"][int(battle["target"])].duplicate(true)
	if bool(order.get("ai_enemy", false)):
		visual_order["units"] = visual_defender["units"].duplicate(true)
		visual_defender["units"] = order["units"].duplicate(true)
	scene.battle(battle, visual_order, visual_defender)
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
		bar.custom_minimum_size = Vector2(0, 22)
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
		button(sidebar_actions, "撤军", retreat)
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
	battle_result_overlay.z_index = 60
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
	card.custom_minimum_size = Vector2(minf(700, root_ui.size.x - 32), 0)
	var card_style = StyleBoxFlat.new()
	card_style.bg_color = Color("#17232e")
	card_style.border_color = Color("#d1ad68")
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(3)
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
	var result_layout = column(margin, 14)
	var result_scroll = ScrollContainer.new()
	result_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result_scroll.custom_minimum_size = Vector2(0, minf(460, root_ui.size.y - 180))
	result_layout.add_child(result_scroll)
	var body = column(result_scroll, 14)
	var target: Dictionary = sim.state["cities"][int(battle["target"])]
	var won = bool(battle["won"])
	var title = label(body, ("守城胜利" if won else "城池失守") if battle.get("ai_enemy", false) else ("战斗胜利" if won else "远征失败"), 32, Color("#e8d18f") if won else Color("#e2a18e"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var result_description = ("%s 击退了敌军，城池仍由本国控制" if won else "%s 已被敌军占领") if battle.get("ai_enemy", false) else ("%s 已纳入灰松王国版图" if won else "部队未能突破 %s 的防线")
	var subtitle = label(body, result_description % target["name"], 16, Color("#d5e0d2"), true)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var divider = HSeparator.new()
	divider.add_theme_constant_override("separation", 10)
	body.add_child(divider)
	var result_row = column(body, 8) if root_ui.size.x < 800 else row(body, 12)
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
	var note = "返回地图查看本次防守后的版图与驻军。" if battle.get("ai_enemy", false) else ("城池现在可以进入建设与驻军管理。" if won else "返回地图查看部队的撤退或损失情况。")
	label(body, note, 13, Color("#aabbb1"), true)
	var actions = row(result_layout, 12)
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
	if mode == "world" and route_source >= 0:
		update_route_supply_label()
		update_route_dispatch_button()
	for item in job_labels:
		if not is_instance_valid(item["label"]):
			continue
		if item.has("job"):
			item["label"].text = (
				("%d 秒" % ceili(float(item["job"]["remaining"]))) if item.get("compact", false) else ("%s · 剩余 %d 秒" % [item["name"], ceili(float(item["job"]["remaining"]))])
			)
		else:
			var order: Dictionary = item["order"]
			var status = "交战中" if order["status"] == "battle" else "%d 秒抵达" % ceili(maxf(0, float(order["duration"]) - float(order["elapsed"])))
			if item.get("compact", false):
				item["label"].text = status
			else:
				item["label"].text = "%s → %s  ·  %s" % [sim.state["cities"][int(order["source"])]["name"], sim.state["cities"][int(order["target"])]["name"], status]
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


func dismiss_event_window() -> void:
	if is_instance_valid(event_window):
		event_window.hide()
		event_window.queue_free()
	event_window = null
	event_error_label = null
	event_event_id = ""


func close_event_window() -> void:
	if is_instance_valid(event_error_label):
		event_error_label.text = "请明确选择处理方式，关闭窗口不会代替你作出决定。"


func show_next_event() -> void:
	if is_instance_valid(event_window):
		return
	if mode == "battle" or is_instance_valid(battle_result_overlay):
		return
	if is_instance_valid(save_window) and save_window.visible:
		return
	var queue: Array = sim.state.get("event_queue", [])
	if queue.is_empty():
		return
	var event: Dictionary = queue[0]
	event_event_id = str(event["id"])
	left_drag_active = false
	panning = false
	orbiting = false
	event_window = Window.new()
	event_window.title = str(event["title"])
	event_window.size = Vector2i(620, 430)
	event_window.min_size = Vector2i(520, 350)
	event_window.theme = root_ui.theme
	event_window.exclusive = true
	event_window.close_requested.connect(close_event_window)
	root_ui.add_child(event_window)
	var background = ColorRect.new()
	background.color = Color("#111b25")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	event_window.add_child(background)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	event_window.add_child(margin)
	var body = column(margin, 14)
	label(body, str(event["title"]), 26, Color("#efdfb9"))
	note(body, str(event["detail"]))
	label(body, "世界已暂停 · 选择后继续", 13, Color("#d8c395"))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var choices = column(scroll, 8)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for choice in event["choices"]:
		var action = button(choices, str(choice["name"]), resolve_event_choice.bind(event_event_id, str(choice["id"])), true)
		action.tooltip_text = str(choice["detail"])
		label(choices, str(choice["detail"]), 14, Color("#aab9c7"), true)
	event_error_label = label(body, "", 14, Color("#ed9e89"), true)
	fit_game_windows()
	event_window.popup_centered()


func resolve_event_choice(event_id: String, choice_id: String) -> void:
	if event_id != event_event_id:
		return
	var previous_resources = sim.state["resources"].duplicate(true)
	var error = sim.resolve_event(event_id, choice_id)
	if not error.is_empty():
		if is_instance_valid(event_error_label):
			event_error_label.text = error
		return
	dismiss_event_window()
	var changes: Array[String] = []
	for resource in ["gold", "food", "wood", "iron"]:
		var difference = int(sim.state["resources"][resource]) - int(previous_resources[resource])
		if difference != 0:
			changes.append("%s %+d" % [{"gold":"金币", "food":"粮草", "wood":"木材", "iron":"铁矿"}[resource], difference])
	message("事件处理完成 · " + ("、".join(changes) if not changes.is_empty() else "结果已记入王国日志"))
	refresh_sidebar()


func _process(delta: float) -> void:
	if sim == null:
		return
	if game_paused or (is_instance_valid(abdication_dialog) and abdication_dialog.visible):
		return
	if is_instance_valid(event_window) or is_instance_valid(battle_result_overlay):
		return
	if is_instance_valid(save_window) and save_window.visible:
		return
	sim.tick(delta)
	for battle in sim.state["battles"]:
		if mode != "battle" and not battle["over"] and not battle.get("announced", false):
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
			var source_units: Array = sim.state["cities"][route_source]["units"]
			if allocations.size() != source_units.size():
				allocations.resize(source_units.size())
			for index in range(source_units.size()):
				allocations[index] = clampi(int(allocations[index]), 0, int(source_units[index]["count"]))
		refresh_sidebar()
	show_next_event()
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


func apply_interface_theme() -> void:
	var theme = Theme.new()
	theme.default_font_size = 14
	var surface = StyleBoxFlat.new()
	surface.bg_color = Color("#1b2732")
	surface.border_color = Color("#596069")
	surface.set_border_width_all(1)
	surface.set_content_margin_all(10)
	var hover = surface.duplicate()
	hover.bg_color = Color("#2c3a46")
	for type in ["OptionButton", "LineEdit", "PopupMenu"]:
		theme.set_stylebox("normal" if type != "PopupMenu" else "panel", type, surface)
		theme.set_color("font_color", type, Color("#e7dfcd"))
		theme.set_font_size("font_size", type, 14)
	theme.set_stylebox("hover", "OptionButton", hover)
	theme.set_stylebox("pressed", "OptionButton", hover)
	var track = StyleBoxFlat.new()
	track.bg_color = Color("#0b131c")
	track.content_margin_left = 5
	track.content_margin_right = 5
	var grabber = StyleBoxFlat.new()
	grabber.bg_color = Color("#8b7958")
	grabber.set_corner_radius_all(2)
	grabber.content_margin_top = 8
	grabber.content_margin_bottom = 8
	for type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type, track)
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(state, type, grabber)
	theme.set_stylebox("panel", "TooltipPanel", surface)
	theme.set_color("font_color", "TooltipLabel", Color("#eee2c5"))
	root_ui.theme = theme


func panel_tabs(parent: Node, items: Array, selected: String, callback: Callable) -> void:
	var tabs = row(parent, 5)
	for item in items:
		var tab = button(tabs, item[1], callback.bind(item[0]), selected == item[0])
		tab.custom_minimum_size.y = 40


func set_panel_tab(tab: String, group: String) -> void:
	match group:
		"army": army_tab = tab
		"construction": construction_tab = tab
		"realm": realm_tab = tab
	sidebar_scroll.scroll_vertical = 0
	refresh_sidebar()


func content_group(parent: Node, title: String, detail: String = "") -> VBoxContainer:
	var group = column(parent, 7)
	var heading = row(group, 8)
	var heading_label = label(heading, title, 15, Color("#d8c395"))
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not detail.is_empty():
		var detail_label = label(heading, detail, 12, Color("#a3b2c0"))
		detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var divider = HSeparator.new()
	divider.modulate = Color("#58677790")
	group.add_child(divider)
	var body = column(group, 8)
	var space = Control.new()
	space.custom_minimum_size.y = 5
	group.add_child(space)
	return body


func note(parent: Node, text: String, warning: bool = false) -> void:
	label(parent, text, 14, Color("#e1ad90") if warning else Color("#aab9c7"), true)


func resource_cost(parent: Node, cost: Dictionary) -> void:
	var line = row(parent, 6)
	for item in [["gold", "金"], ["food", "粮"], ["wood", "木"], ["iron", "铁"]]:
		var amount = int(cost.get(item[0], 0))
		if amount <= 0:
			continue
		var enough = int(sim.state["resources"][item[0]]) >= amount
		var value = label(line, "%s %s" % [format_resource_amount(amount), item[1]], 14, Color("#d8c395") if enough else Color("#ed9e89"))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.tooltip_text = "国库现有 " + format_resource_amount(int(sim.state["resources"][item[0]]))


func city_job_queue() -> void:
	var jobs: Array = sim.state["cities"][city_id]["jobs"]
	if jobs.is_empty():
		return
	var body = content_group(sidebar, "进行中", "%d 项" % jobs.size())
	for job in jobs:
		var name = {"clearing":"伐木开荒", "expansion":"辖区拓建"}.get(job["kind"], "施工")
		if job["kind"] == "building":
			name = Simulation.BUILDINGS[job["type"]]["name"]
		elif job["kind"] == "unit":
			name = Simulation.UNITS[job["type"]]["name"]
		elif job["kind"] == "ship":
			name = Simulation.SHIPS[job["type"]]["name"]
		var line = row(body)
		var title = label(line, name, 14)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var remaining = label(line, "", 14, Color("#b7cdb6"))
		job_labels.append({"label":remaining, "job":job, "name":name, "compact":true})


func income_ledger(parent: Node, income: Dictionary) -> void:
	for item in [["gold", "金币"], ["food", "粮草"], ["wood", "木材"], ["iron", "铁矿"]]:
		var amount = int(income[item[0]])
		stat_line(parent, item[1], "%+d / 日" % amount, Color("#b8cfae") if amount >= 0 else Color("#ed9e89"))


func select_diplomacy_nation(index: int, selector: OptionButton) -> void:
	diplomacy_nation = selector.get_item_metadata(index)
	refresh_sidebar()


func nation_selector(parent: Node, selected: String, callback: Callable) -> void:
	var selector = OptionButton.new()
	selector.custom_minimum_size.y = 44
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.fit_to_longest_item = false
	parent.add_child(selector)
	for faction in Simulation.WORLD["factions"]:
		if faction["id"] == "player":
			continue
		selector.add_item(faction["name"])
		var index = selector.item_count - 1
		selector.set_item_metadata(index, faction["id"])
		if faction["id"] == selected:
			selector.select(index)
	selector.item_selected.connect(callback.bind(selector))


func toggle_game_pause() -> void:
	game_paused = not game_paused
	footer_actions()
	message("世界已暂停。" if game_paused else "世界继续运行。")


func confirm_abdication() -> void:
	if not is_instance_valid(abdication_dialog):
		abdication_dialog = ConfirmationDialog.new()
		abdication_dialog.title = "安排禅位"
		abdication_dialog.dialog_text = "确认由成年储君继位？新君将接管领地，声望减半，合法性影响民心与官员忠诚。"
		abdication_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		abdication_dialog.theme = root_ui.theme
		root_ui.add_child(abdication_dialog)
		abdication_dialog.confirmed.connect(func(): CourtUI.command(self, "abdicate"))
	fit_game_windows()
	abdication_dialog.popup_centered()
