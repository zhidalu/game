extends Node3D

const Simulation = preload("res://scripts/kingdom_sim.gd")
const RealmMap = preload("res://scripts/realm_map.gd")
const Settlement = preload("res://scripts/settlement_scene.gd")
var sim: RefCounted
var mode = "world"
var city_id = 0
var selected_lot = -1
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
var ui_clock = 0.0
var save_clock = 0.0
var previous_revision = -1
var market_open = false
var market_nation = ""
var market_resource = "wood"
var market_amount = 20
var market_tariff = 10
var market_quote_label: Label


func _ready() -> void:
	sim = Simulation.new()
	city_id = int(sim.state["selected"])
	make_interface()
	show_world()
	DisplayServer.window_set_title("边境王冠 · 拓建与开荒")


func panel(parent: Control, rect: Rect2, color: Color = Color("#172a2e")) -> PanelContainer:
	var element = PanelContainer.new()
	element.position = rect.position
	element.size = rect.size
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("#586966")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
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
	value.custom_minimum_size = Vector2(0, 36)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.add_theme_font_size_override("font_size", 13)
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#8e7950") if accent else Color("#2b4144")
	style.border_color = Color("#c4ad76") if accent else Color("#526c6a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 10
	style.content_margin_right = 10
	value.add_theme_stylebox_override("normal", style)
	var hover = style.duplicate()
	hover.bg_color = style.bg_color.lightened(.15)
	value.add_theme_stylebox_override("hover", hover)
	var disabled = style.duplicate()
	disabled.bg_color = Color("#223235")
	disabled.border_color = Color("#394e50")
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
	background.color = Color("#102025")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.add_child(background)
	var header = panel(root_ui, Rect2(18, 14, 1404, 78))
	var header_row = row(header, 30)
	var identity = column(header_row, 0)
	identity.custom_minimum_size.x = 240
	label(identity, "边境王冠", 25, Color("#efdfb9"))
	label(identity, "三大陆 · 三十国", 12, Color("#91aeab"))
	for item in [["gold", "国库"], ["food", "粮仓"], ["wood", "木材"], ["iron", "铁矿"]]:
		var metric = column(header_row, 0)
		metric.custom_minimum_size.x = 112
		label(metric, item[1], 11, Color("#a7bcb3"))
		metric_labels[item[0]] = label(metric, "", 23)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)
	var time_box = column(header_row, 1)
	date_label = label(time_box, "", 14)
	button(time_box, "保存王国", save_game)
	var heading = panel(root_ui, Rect2(18, 106, 1004, 59), Color("#1b3035"))
	var heading_row = row(heading)
	var heading_text = column(heading_row, 0)
	section_title = label(heading_text, "", 20)
	section_subtitle = label(heading_text, "", 11, Color("#9fb6b0"))
	map = RealmMap.new()
	map.position = Vector2(18, 176)
	map.size = Vector2(1004, 636)
	map.region_pressed.connect(on_region_clicked)
	root_ui.add_child(map)
	viewport_container = SubViewportContainer.new()
	viewport_container.position = Vector2(18, 176)
	viewport_container.size = Vector2(1004, 636)
	viewport_container.stretch = true
	root_ui.add_child(viewport_container)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1004, 636)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport_container.add_child(viewport)
	scene = Settlement.new()
	viewport.add_child(scene)
	scene_input = Control.new()
	scene_input.position = viewport_container.position
	scene_input.size = viewport_container.size
	scene_input.mouse_filter = Control.MOUSE_FILTER_STOP
	scene_input.gui_input.connect(on_scene_input)
	root_ui.add_child(scene_input)
	var side_panel = panel(root_ui, Rect2(1038, 106, 384, 706))
	sidebar_scroll = ScrollContainer.new()
	sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_panel.add_child(sidebar_scroll)
	sidebar = column(sidebar_scroll, 11)
	var footer_panel = panel(root_ui, Rect2(18, 826, 1404, 58), Color("#192e32"))
	footer = row(footer_panel, 12)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color("#abbfba"))
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	update_header()


func update_header() -> void:
	for resource in metric_labels:
		metric_labels[resource].text = str(int(sim.state["resources"][resource]))
	date_label.text = "王国纪元 · 第 %d 天" % int(sim.state["day"])


func save_game() -> void:
	message("王国已保存。" if sim.save() else "保存失败，请检查存档目录。")


func message(text: String) -> void:
	if not text.is_empty():
		status_label.text = text
	update_header()


func footer_actions() -> void:
	if status_label.get_parent() != null:
		status_label.get_parent().remove_child(status_label)
	clear(footer)
	if mode != "world" or route_source >= 0:
		button(footer, "返回世界地图", show_world)
	if mode == "city":
		var city: Dictionary = sim.state["cities"][city_id]
		if city["owner"] == "player":
			button(footer, "从此城调兵", begin_route, true)
		status_label.text = "左键选择建筑 · 中键平移 · 右键旋转 · 滚轮缩放"
	else:
		status_label.text = "" if sim.state["logs"].is_empty() else sim.state["logs"][0]
	button(footer, "返回管理" if market_open else "资源与市场", toggle_market, market_open)
	footer.add_child(status_label)


func show_world() -> void:
	scene.set_process(false)
	mode = "world"
	market_open = false
	build_type = ""
	route_source = -1
	route_target = -1
	route_preview = {}
	active_battle = {}
	map.visible = true
	map.route_mode = false
	viewport_container.visible = false
	scene_input.visible = false
	section_title.text = "万国海图"
	section_subtitle.text = "30 个国家  ·  144 座城池  ·  三块大陆"
	map.set_regions(sim.state["cities"], city_id)
	map.set_orders(sim.state["orders"])
	refresh_sidebar()
	footer_actions()


func open_city(id: int) -> void:
	scene.set_process(true)
	mode = "city"
	build_type = ""
	city_id = id
	sim.state["selected"] = id
	selected_lot = -1
	city_tab = "overview"
	route_source = -1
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
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT and mode == "city":
			var point = event.position * Vector2(viewport.size) / scene_input.size
			if not build_type.is_empty():
				update_placement(point)
				place_at_cursor()
				return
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
		elif not build_type.is_empty():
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
	label(sidebar, "领地管理", 12, Color("#a7b9b0"))
	label(sidebar, city["name"], 24)
	var tabs = row(sidebar, 5)
	for item in [["overview", "总览"], ["construction", "建设"], ["army", "驻军"], ["navy", "海军"]]:
		var value = button(tabs, item[1], set_tab.bind(item[0]), city_tab == item[0])
		value.custom_minimum_size.x = 72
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


func set_tab(tab: String) -> void:
	city_tab = tab
	refresh_sidebar()


func world_sidebar() -> void:
	label(sidebar, "王国总览", 24)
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
	label(sidebar, "%d 座城池    %d 人口    %d 艘舰船" % [territory, population, fleet], 13)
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
	for faction in Simulation.WORLD["factions"]:
		var count = 0
		for city in sim.state["cities"]:
			if city["owner"] == faction["id"]:
				count += 1
		var line = row(sidebar)
		label(line, "●", 13, Color(faction["color"]))
		var name = label(line, faction["name"], 13)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label(line, "%d 城" % count, 12, Color("#9fb7ae"))
	update_dynamic()


func toggle_market() -> void:
	market_open = not market_open
	if market_nation.is_empty():
		for faction in Simulation.WORLD["factions"]:
			if faction["id"] != "player":
				market_nation = faction["id"]
				break
	market_tariff = int(sim.state["trade"]["tariff"])
	footer_actions()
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
	market_quote_label.text = "买入 %d 金（关税 %d） · 卖出实收 %d 金" % [int(buying["total"]), int(buying["duty"]), int(selling["total"])]


func update_market_tariff(value: float) -> void:
	market_tariff = int(value)


func apply_market_tariff() -> void:
	sim.set_tariff(market_tariff)
	message("已调整本国商贸关税。")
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
	label(sidebar, "本国商贸关税", 16, Color("#efdfb9"))
	label(sidebar, "当前 %d%% · 上日商贸税收 %d 金" % [int(sim.state["trade"]["tariff"]), int(sim.state["trade"]["last_revenue"])], 13)
	label(sidebar, "关税对民间贸易征收，税率提高会减少民间贸易量。" , 12, Color("#9fb7ae"), true)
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


func overview_sidebar() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	label(sidebar, sim.owner_name(city["owner"]), 14, map.owner_color(city["owner"]))
	label(
		sidebar, "人口    %d / %d" % [int(city["population"]), sim.population_capacity(city_id)], 19
	)
	label(
		sidebar,
		"驻军    %d 支小队   /   军力 %d" % [sim.unit_count(city["units"]), int(sim.power(city["units"]))],
		16
	)
	label(sidebar, "民心    %d" % int(city["loyalty"]), 14, Color("#b8c9bc"))
	var income = sim.city_income(city_id)
	label(sidebar, "城池产出 / 日", 16)
	label(
		sidebar,
		(
			"%d 金币    %d 粮食\n%d 木材    %d 铁矿"
			% [income["gold"], income["food"], income["wood"], income["iron"]]
		),
		15,
		Color("#c4d0b3")
	)
	var built = 0
	for lot in city["lots"]:
		if lot["type"] != "empty":
			built += 1
	label(sidebar, "功能区域    %d 座" % built, 16)
	var inner = 0
	var outer = 0
	for lot in city["lots"]:
		if lot["type"] == "empty":
			continue
		var point = Vector2(lot["position"][0], lot["position"][1])
		if Simulation.Land.district(point) == "内城":
			inner += 1
		else:
			outer += 1
	label(sidebar, "内城  %d 座    外城  %d 座" % [inner, outer], 14)
	label(sidebar, "城镇与周边村庄共享领地。可沿道路规划居民区、农田区、工坊，点击建筑查看或升级。", 13, Color("#9fb7b0"), true)
	if sim.owned(city_id):
		button(sidebar, "建设与领地规划", set_tab.bind("construction"), true)
		button(sidebar, "驻军与兵种合成", set_tab.bind("army"))
	else:
		label(
			sidebar,
			"此城由%s管理。可从本国城市规划出征路线。" % sim.owner_name(city["owner"]),
			13,
			Color("#c6ad94"),
			true
		)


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
		label(sidebar, "移动鼠标预览，左键放置，R 旋转，Esc 结束。中键拖动视角，滚轮缩放。", 13, Color("#abc1b4"), true)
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
				var cost = sim.construction_cost(lot["type"], int(lot["level"]) + 1)
				button(sidebar, "升级功能区 · " + cost_text(cost), construct.bind(lot["type"]), true)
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
	label(sidebar, "先伐木开荒，再规划功能区。开荒直径 16 米，完成后每棵树获得 6 木材。", 13, Color("#abc1b4"), true)
	button(sidebar, "伐木开荒 · 圈选林地", start_placement.bind("clearing"), build_type == "clearing")
	var grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_child(grid)
	for type in Simulation.BUILDINGS:
		var data: Dictionary = Simulation.BUILDINGS[type]
		var locked = type == "shipyard" and not (city["coastal"] or city.get("river_access", false))
		var value = building_card(
			grid,
			type,
			data["name"],
			"需要通航岸线" if locked else cost_text(data),
			start_placement.bind(type),
			build_type == type
		)
		value.tooltip_text = data["role"] + "\n" + scene.art.district_description(type, 1)
		value.disabled = locked or not sim.affordable(data)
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


func focus_building(index: int) -> void:
	cancel_placement()
	select_lot(index)
	var point = sim.state["cities"][city_id]["lots"][index]["position"]
	scene.camera_target = Vector3(point[0], 0, point[1])
	scene.distance = 48
	scene.update_camera()


func start_placement(type: String) -> void:
	placement_has_ground = false
	build_type = type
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


func army_sidebar() -> void:
	var city: Dictionary = sim.state["cities"][city_id]
	label(
		sidebar,
		"驻军 %d 支 · 军力 %d" % [sim.unit_count(city["units"]), int(sim.power(city["units"]))],
		18
	)
	for i in range(city["units"].size()):
		var unit: Dictionary = city["units"][i]
		var line = row(sidebar)
		var info = column(line, 2)
		label(
			info,
			(
				"%s  %d级 × %d"
				% [Simulation.UNITS[unit["type"]]["name"], int(unit["level"]), int(unit["count"])]
			),
			14
		)
		label(info, Simulation.UNITS[unit["type"]]["role"], 11, Color("#a0b8ae"))
		if sim.owned(city_id):
			var merge = button(line, "合成", merge_unit.bind(i))
			merge.disabled = int(unit["count"]) < 2 or int(unit["level"]) >= 3
			merge.tooltip_text = "两支合为一支，下一级军力提升至原单队的 2.35 倍，消耗 %d 铁" % (int(unit["level"]) * 7)
	if not sim.owned(city_id):
		return
	label(sidebar, "征召新兵", 17)
	label(sidebar, "每队征召 10 人，兵种的训练时间和资源消耗各不相同。", 12, Color("#a9bdb1"), true)
	for type in Simulation.UNITS:
		var data: Dictionary = Simulation.UNITS[type]
		var value = button(
			sidebar,
			(
				"%s  ·  %d金 %d粮 %d木 %d铁  ·  %d秒"
				% [
					data["name"],
					int(data["gold"]),
					int(data["food"]),
					int(data.get("wood", 0)),
					int(data["iron"]),
					int(data.get("seconds", 12))
				]
			),
			recruit.bind(type)
		)
		value.disabled = (
			sim.building_level(city_id, "barracks") < int(data["tier"]) or not sim.affordable(data)
		)
		value.tooltip_text = "%s\n需要 %d 级兵营" % [data["role"], int(data["tier"])]


func recruit(type: String) -> void:
	var error = sim.recruit(city_id, type)
	refresh_sidebar()
	message("训练队列已更新。" if error.is_empty() else error)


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


func route_sidebar() -> void:
	label(sidebar, "行军规划", 23)
	label(sidebar, "出发  " + sim.state["cities"][route_source]["name"], 16)
	if route_target < 0:
		label(sidebar, "点击目标城市。部队可以沿友方领土行军，进攻相邻外国城市，或从港口组织跨海远征。", 14, Color("#a9bfb6"), true)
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
			% ["陆海联合远征" if route_preview["sea"] else "陆路行军", ceili(route_preview["duration"])]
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
	scene.set_process(true)
	mode = "battle"
	active_battle = battle
	map.visible = false
	viewport_container.visible = true
	scene_input.visible = true
	route_source = -1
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
		label(sidebar, "城池已归入王国" if battle["won"] else "远征结束", 20, Color("#e3ca92"))
		button(sidebar, "查看城池", open_city.bind(int(battle["target"])), true)
		button(sidebar, "返回地图", show_world)
	else:
		label(sidebar, "舰炮自动交战，击败敌舰后登陆作战。" if naval else "驻军与远征军实时交战。", 13, Color("#aac0b5"), true)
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
	value.custom_minimum_size = Vector2(148, 138)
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
	picture.custom_minimum_size = Vector2(136, 80)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(picture)
	var heading = label(content, title, 14)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info = label(content, subtitle, 10, Color("#bbc8b4"))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return value
