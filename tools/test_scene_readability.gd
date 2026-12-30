extends SceneTree

const Controller = preload("res://scripts/game_controller.gd")
var failures: Array[String] = []
var game: Node3D
var capture := false

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	call_deferred("run_checks")

func check(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)

func settle() -> void:
	for frame in range(4):
		await process_frame

func snapshot(name: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var destination = ProjectSettings.globalize_path("res://../../work/" + name + ".png")
	check(root.get_texture().get_image().save_png(destination) == OK, "Screenshot saved " + name)

func run_checks() -> void:
	game = Controller.new()
	root.add_child(game)
	game.set_process(false)
	await settle()
	game.sim.active_save_slot = 0
	game.sim.state = game.sim.initial_state()
	game.sim.state["event_queue"] = []
	root.size = Vector2i(1440, 900)
	await settle()
	game.show_world()
	await settle()
	await snapshot("scene-world")
	for map_size in [Vector2(520, 380), Vector2(1000, 620), Vector2(1600, 900)]:
		game.map.size = map_size
		for zoom_value in [1.0, 2.0, 4.5]:
			game.map.zoom = zoom_value
			var target = Vector2(640, 1250) if zoom_value == 1.0 else Vector2(1408, 704)
			game.map.pan = map_size * .5 - target * minf(map_size.x / 4096.0, map_size.y / 2560.0) * zoom_value
			game.map._layout()
			var labels: Array = game.map.country_label_layout()
			check(not labels.is_empty(), "Visible country labels at " + str(map_size) + " zoom " + str(zoom_value))
			for i in range(labels.size()):
				var item: Dictionary = labels[i]
				var rect = Rect2(item["center"] - Vector2(item["width"], item["height"]) * .5, Vector2(item["width"], item["height"]))
				check(Rect2(Vector2.ZERO, map_size).encloses(rect), "Country label stays inside map")
				for j in range(i):
					var other: Dictionary = labels[j]
					var other_rect = Rect2(other["center"] - Vector2(other["width"], other["height"]) * .5, Vector2(other["width"], other["height"]))
					check(not rect.intersects(other_rect), "Country labels remain separate")
	game.map.zoom = 1.0
	game.map.pan = Vector2.ZERO
	game.layout_interface()
	game.open_city(int(Controller.Simulation.WORLD["start"]))
	await settle()
	check(is_equal_approx(game.scene.pitch, .62), "City entry restores its camera pitch")
	await snapshot("scene-city")
	var units: Array = []
	for type in ["militia", "shield", "archer", "cavalry", "catapult"]:
		units.append({"type":type, "level":1, "count":3})
	var defender: Dictionary = game.sim.state["cities"][int(Controller.Simulation.WORLD["start"])].duplicate(true)
	defender["units"] = units.duplicate(true)
	defender["fleet"] = {"warship":3, "transport":2}
	var order = {"units":units, "fleet":{"warship":3, "transport":2}}
	var battle = {"stage":"land", "player_hp":100.0, "player_max":100.0, "enemy_hp":100.0, "enemy_max":100.0}
	game.sidebar_visible = false
	game.layout_interface()
	game.scene.battle(battle, order, defender)
	await settle()
	for actor in game.scene.battle_actors:
		actor.rotation.y += .7
	game.scene.battle_pulse(battle)
	for actor in game.scene.battle_actors:
		var target = game.scene.battle_target(actor)
		var direction = target.global_position - actor.global_position
		direction.y = 0
		check((actor.global_basis * Vector3.BACK).normalized().dot(direction.normalized()) > .99, "Actual mixed formation aims at enemy")
	await settle()
	await snapshot("scene-battle")
	var projectile = Node3D.new()
	game.scene.content.add_child(projectile)
	var start = Vector3(0, 1, 8)
	var finish = Vector3(4, 1, -8)
	game.scene.update_projectile(.5, projectile, start, finish, 2.5)
	check((-projectile.global_basis.z).normalized().dot((finish - start).normalized()) > .99, "Arrow tip follows flight direction")
	projectile.queue_free()
	battle["stage"] = "sea"
	game.scene.battle(battle, order, defender)
	game.scene.battle_pulse(battle)
	await settle()
	await snapshot("scene-sea")
	game.open_city(int(Controller.Simulation.WORLD["start"]))
	check(is_equal_approx(game.scene.pitch, .62), "Returning from battle restores city pitch")
	game.queue_free()
	await settle()
	for failure in failures:
		push_error(failure)
	print("SCENE_READABILITY ", "PASS" if failures.is_empty() else failures)
	quit(0 if failures.is_empty() else 1)
