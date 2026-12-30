extends SceneTree

const Sim = preload("res://scripts/kingdom_sim.gd")
const Land = preload("res://scripts/settlement_land.gd")
const Settlement = preload("res://scripts/settlement_scene.gd")
const Art = preload("res://scripts/town_art.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run_checks")


func run_checks() -> void:
	var sim = Sim.new()
	sim.state = sim.initial_state()
	var scene = Settlement.new()
	root.add_child(scene)
	await process_frame
	scene.art = Art.new(scene)
	for style in range(4):
		var city: Dictionary = sim.state["cities"].filter(func(value): return value["owner"] == "faction_%d" % (style * 8 + 1))[0]
		scene.city_data = city
		Land.prepare(city)
		check(scene.civilization_index() == style, "Faction assigned to shared architectural style %d" % style)
		var home = scene.art.house(scene.content, Vector3(style * 12, 0, 0), 1, 1.2, style)
		check(home != null, "Style %d builds a house" % style)
		if style == 0:
			check(home.find_children("*", "MeshInstance3D", true, false).size() > 0, "Northern style uses a detailed model")
		else:
			check(home.name == "CivilizationHouse%d" % style, "Style %d has its own house silhouette" % style)
		var available_gate = Vector2.INF
		for gate in Land.gates(city):
			if Land.water_distance(city, gate) >= 2:
				available_gate = gate
				break
		if available_gate != Vector2.INF:
			scene.build_gatehouse(scene.content, available_gate)
			var gates = scene.content.find_children("Gatehouse", "Node3D", true, false)
			check(not gates.is_empty(), "Style %d has a gatehouse" % style)
			if not gates.is_empty():
				check(gates.back().find_child("PassageArch", false, false) != null, "Style %d gate has a complete arch" % style)
				check(gates.back().find_child("RaisedPortcullis", true, false) != null, "Style %d gate has a portcullis" % style)
		else:
			check(false, "Style %d capital has a dry land gate" % style)
	print("CIVILIZATION_ARCHITECTURE ", "PASS" if failures.is_empty() else failures)
	scene.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
