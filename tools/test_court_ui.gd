extends SceneTree

const Controller = preload("res://scripts/game_controller.gd")
const Court = preload("res://scripts/court_system.gd")
var game: Node3D
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run_checks")


func settle() -> void:
	await process_frame
	await process_frame
	await process_frame


func check(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)


func press(text: String, parent: Node = null) -> bool:
	if parent == null:
		parent = game.root_ui
	for child in parent.get_children():
		if child is Button and child.text == text and child.is_visible_in_tree() and not child.disabled:
			child.pressed.emit()
			return true
		if press(text, child):
			return true
	return false


func capture(name: String) -> void:
	if "--capture-ui" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var directory = ProjectSettings.globalize_path("res://../court-screens")
	DirAccess.make_dir_recursive_absolute(directory)
	root.get_texture().get_image().save_png(directory.path_join(name + ".png"))


func run_checks() -> void:
	game = Controller.new()
	root.add_child(game)
	game.set_process(false)
	await settle()
	game.sim.state = game.sim.initial_state()
	game.sim.active_save_slot = 0
	game.sim.state["resources"] = {"gold": 20000, "food": 20000, "wood": 20000, "iron": 20000}
	game.navigate("realm")
	game.set_panel_tab("court", "realm")
	await settle()
	check(press("确认任命"), "Appointment button accessible")
	await settle()
	check(int(game.sim.state["court"]["posts"]["finance"]) == 0, "Appointment button applies selected official")
	await capture("court-appointments")
	game.court_tab = "ruler"
	game.refresh_sidebar()
	await settle()
	check(press("研习政务"), "Ruler action button accessible")
	check(int(game.sim.state["court"]["ruler"]["government"]) == 48, "Ruler action changes ability")
	await settle()
	check(press("安排禅位"), "Succession confirmation accessible")
	await settle()
	check(game.abdication_dialog.visible, "Abdication requires explicit confirmation")
	game.abdication_dialog.confirmed.emit()
	game.abdication_dialog.hide()
	await settle()
	check(int(game.sim.state["court"]["ruler"]["generation"]) == 2, "Confirmation commits succession")
	await capture("court-ruler")
	game.open_city(int(Controller.Simulation.WORLD["start"]))
	game.overview_tab = "governance"
	game.navigate("overview")
	await settle()
	check(press("保存治理方针"), "Delegation save accessible")
	check(press("建设水利"), "Waterworks action accessible")
	await settle()
	check(game.sim.state["court"]["projects"].size() == 1, "Waterworks button starts a real project")
	await capture("city-governance")
	game.navigate("policies")
	await settle()
	check(press("拨款推行"), "Reform action accessible")
	check(not game.sim.state["court"]["reform"].is_empty(), "Reform button starts project")
	await settle()
	await capture("court-reforms")
	game.navigate("realm")
	game.set_panel_tab("reports", "realm")
	await settle()
	check(press("全部标为已读"), "Report read action accessible")
	check(not game.sim.state["court"]["reports"].any(func(r): return not r["read"]), "Read action updates reports")
	await capture("court-reports")
	game.navigate("diplomacy")
	var nation = game.diplomacy_nation
	game.sim.state["diplomacy"][nation] = 100
	game.refresh_sidebar()
	await settle()
	check(press("签订停战协议"), "Treaty button accessible")
	check(Court.protected_nation(game.sim, nation), "Treaty button changes actual diplomacy")
	await settle()
	await capture("court-treaties")
	root.size = Vector2i(520, 600)
	await settle()
	game.navigate("realm")
	game.set_panel_tab("court", "realm")
	game.court_tab = "officials"
	game.refresh_sidebar()
	await settle()
	await capture("court-narrow")
	game.toggle_game_pause()
	var clock_before = game.sim.state["clock"]
	game._process(3)
	check(game.sim.state["clock"] == clock_before, "Manual pause prevents time advancement")
	game.toggle_game_pause()
	game._process(.01)
	check(game.sim.state["clock"] > clock_before, "Unpause resumes simulation")
	game.set_process(false)
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("Court UI actions, confirmation, reports, delegation, treaties and manual pause passed.")
		quit()
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
