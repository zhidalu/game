extends SceneTree

const Controller = preload("res://scripts/game_controller.gd")
var failures: Array[String] = []
var game: Node3D

func _initialize() -> void:
	call_deferred("run_checks")

func settle() -> void:
	await process_frame
	await process_frame
	await process_frame

func check(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)

func check_layout(context: String) -> void:
	var bounds = Rect2(Vector2.ZERO, game.root_ui.size)
	for panel in [game.header_panel, game.nav_panel, game.sidebar_panel, game.build_tray, game.footer_panel]:
		if panel.visible:
			var rect: Rect2 = panel.get_global_rect()
			check(bounds.grow(1).encloses(rect), context + " panel overflow " + str(rect))
	if game.sidebar_visible:
		check(game.sidebar.get_combined_minimum_size().x <= game.sidebar_scroll.size.x + 1, context + " sidebar content overflow")
		check(game.sidebar.size.x <= game.sidebar_scroll.size.x - game.sidebar_scroll.get_v_scroll_bar().size.x + 1, context + " scrollbar overlays content")
		check_horizontal(game.sidebar, game.sidebar_scroll.get_global_rect(), context)
	check(game.header_panel.get_global_rect().grow(1).encloses(game.header_primary.get_global_rect()), context + " header resources overflow")
	check(game.header_panel.get_global_rect().grow(1).encloses(game.header_secondary.get_global_rect()), context + " header actions overflow")
	check(game.date_label.size.x >= 150, context + " date label squeezed")
	if game.build_tray.visible and game.sidebar_visible:
		check(not game.sidebar_panel.get_global_rect().intersects(game.build_tray.get_global_rect()), context + " build tray overlaps drawer")
	if game.sidebar_actions.visible:
		check(game.sidebar_panel.get_global_rect().encloses(game.sidebar_actions.get_global_rect()), context + " fixed actions overflow")

func check_horizontal(node: Node, viewport_bounds: Rect2, context: String) -> void:
	for child in node.get_children():
		if not child is Control or not child.is_visible_in_tree():
			continue
		if node is ScrollContainer:
			continue
		var rect: Rect2 = child.get_global_rect()
		check(rect.position.x >= viewport_bounds.position.x - 1 and rect.end.x <= viewport_bounds.end.x + 1, context + " clipped " + child.get_class() + " " + str(child.text if child is Label or child is Button else "") + " " + str(rect))
		check_horizontal(child, viewport_bounds, context)

func run_checks() -> void:
	game = Controller.new()
	root.add_child(game)
	game.set_process(false)
	await settle()
	for sample in [[Vector2i(529, 866), 1.0], [Vector2i(520, 600), 1.0], [Vector2i(800, 600), 1.0], [Vector2i(1024, 768), 1.0], [Vector2i(1100, 700), 1.0], [Vector2i(1366, 768), 1.0], [Vector2i(1440, 900), 1.0], [Vector2i(1920, 1080), 1.0], [Vector2i(2560, 1440), 1.0], [Vector2i(3440, 1440), 1.0], [Vector2i(1920, 1200), 1.25], [Vector2i(1920, 1200), 1.5], [Vector2i(2560, 1440), 2.0]]:
		var resolution: Vector2i = sample[0]
		root.content_scale_factor = sample[1]
		root.content_scale_size = resolution
		root.size = resolution
		await settle()
		game.show_world()
		game.sim.queue_event({"id":"layout_event", "type":"harvest", "title":"自适应事件", "detail":"窄窗口下的长说明应自动换行，选择按钮始终可以通过滚动访问。", "choices":[{"id":"store", "name":"储粮入库", "detail":"获得粮草"}]})
		game.show_next_event()
		await settle()
		check(game.event_window.size.x <= resolution.x - 16 and game.event_window.size.y <= resolution.y - 16, "Event window exceeds " + str(resolution))
		game.resolve_event_choice("layout_event", "store")
		await settle()
		game.active_battle = {"stage":"land", "over":true, "order_id":-1, "target":0, "tactic":"guard", "player_hp":100, "player_max":100, "enemy_hp":0, "enemy_max":100, "won":true}
		game.show_battle_result(game.active_battle)
		await settle()
		var result_card: Control = game.battle_result_overlay.get_child(1).get_child(0)
		check(Rect2(Vector2.ZERO, game.root_ui.size).grow(1).encloses(result_card.get_global_rect()), "Battle result exceeds " + str(resolution))
		game.dismiss_battle_result()
		game.active_battle = {}
		await settle()
		game.open_save_manager()
		await settle()
		check(game.save_window.size.x <= resolution.x - 16 and game.save_window.size.y <= resolution.y - 16, "Save window exceeds " + str(resolution))
		game.save_window.hide()
		for section in ["realm", "policies", "diplomacy", "orders", "market"]:
			game.navigate(section)
			await settle()
			check_layout(str(resolution) + section)
		for tab in ["trade", "tax", "stock"]:
			game.set_trade_tab(tab)
			await settle()
			check_layout(str(resolution) + tab)
		game.open_city(int(Controller.Simulation.WORLD["start"]))
		await settle()
		for tab in ["overview", "construction", "army", "navy"]:
			game.navigate(tab)
			await settle()
			check_layout(str(resolution) + tab)
		game.navigate("realm")
		for tab in ["overview", "objectives", "court", "reports"]:
			game.set_panel_tab(tab, "realm")
			await settle()
			check_layout(str(resolution) + "realm/" + tab)
		game.set_panel_tab("court", "realm")
		for tab in ["officials", "ruler", "chronicle"]:
			game.court_tab = tab
			game.refresh_sidebar()
			await settle()
			check_layout(str(resolution) + "court/" + tab)
		game.open_city(int(Controller.Simulation.WORLD["start"]))
		game.overview_tab = "governance"
		game.navigate("overview")
		await settle()
		check_layout(str(resolution) + "governance")
		game.overview_tab = "summary"
		game.navigate("army")
		for tab in ["garrison", "recruit", "general"]:
			game.set_panel_tab(tab, "army")
			await settle()
			check_layout(str(resolution) + "army/" + tab)
		game.navigate("construction")
		for tab in ["plan", "built", "land"]:
			game.set_panel_tab(tab, "construction")
			await settle()
			check_layout(str(resolution) + "construction/" + tab)
		game.set_panel_tab("plan", "construction")
		game.show_building_details("farm")
		await settle()
		check(game.sidebar_visible, "Building selection should open its details")
		check(game.selected_building_type == "farm", "Building detail selection must persist")
		check_layout(str(resolution) + "farm")
		game.start_placement("farm")
		await settle()
		check(game.build_type == "farm", "Placement mode should be reachable")
		game.cancel_placement()
		game.toggle_sidebar()
		await settle()
		check_layout(str(resolution) + "collapsed")
		game.navigate("army")
		check(game.sidebar_visible, "Navigation should reopen a collapsed drawer")
		game.begin_route()
		await settle()
		check(game.route_source >= 0 and game.mode == "world", "March route must open world view")
		check_layout(str(resolution) + "route")
		game.on_region_clicked(game.route_source)
		await settle()
		check_layout(str(resolution) + "route invalid")
		var found_route = false
		for edge in game.sim.route_graph.get(game.route_source, []):
			var destination = int(edge["to"])
			if game.sim.route_plan(game.route_source, destination).get("error", "").is_empty():
				game.on_region_clicked(destination)
				await settle()
				check_layout(str(resolution) + "route allocation")
				check(is_instance_valid(game.route_supply_label), "Route supply label must exist")
				check(game.sidebar_actions.visible, "Route confirmation must stay visible")
				check(is_instance_valid(game.route_dispatch_button), "Route confirmation button must exist")
				check(not game.route_dispatch_button.disabled, "A valid route with sufficient supplies should be dispatchable")
				var saved_allocations = game.allocations.duplicate()
				game.allocations.fill(0)
				game.update_route_dispatch_button()
				check(game.route_dispatch_button.disabled and game.route_dispatch_button.tooltip_text.contains("请选择"), "Zero troops must disable dispatch and explain why")
				game.allocations = saved_allocations
				var saved_food = int(game.sim.state["resources"]["food"])
				game.sim.state["resources"]["food"] = 0
				game.update_route_dispatch_button()
				check(game.route_dispatch_button.disabled and game.route_dispatch_button.tooltip_text.contains("粮草不足"), "Insufficient food must disable dispatch and explain the reserve")
				game.sim.state["resources"]["food"] = saved_food
				game.update_route_dispatch_button()
				found_route = true
				break
		check(found_route, "A valid adjacent route should be tested")
	game.open_save_manager()
	await settle()
	check(game.save_list.get_child_count() == 8, "Save manager must show eight slots")
	game.save_window.hide()
	game.open_city(int(Controller.Simulation.WORLD["start"]))
	game.navigate("overview")
	game.overview_tab = "governance"
	game.refresh_sidebar()
	await settle()
	var fields = game.sidebar.find_children("*", "SpinBox", true, false)
	if not fields.is_empty():
		var field: SpinBox = fields[0]
		var original = field.value
		field.value = minf(field.max_value, original + field.step)
		var edited = field.value
		game.on_root_resized()
		await settle()
		check(is_instance_valid(field) and field.is_inside_tree() and field.value == edited, "Resize must preserve unsaved form edits")
	game.active_battle = {"stage":"land", "over":false, "order_id":-1, "tactic":"guard", "player_hp":100, "player_max":100, "enemy_hp":100, "enemy_max":100}
	game.mode = "battle"
	game.refresh_sidebar()
	await settle()
	check_layout("battle")
	game.active_battle = {"stage":"sea", "over":false, "order_id":-1, "tactic":"guard", "naval_hp":100, "naval_enemy_hp":100, "naval_max":100, "naval_enemy_max":100}
	game.refresh_sidebar()
	await settle()
	check_layout("naval battle")
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("Responsive layouts passed at ten window sizes and 125/150/200 percent simulated scales.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
