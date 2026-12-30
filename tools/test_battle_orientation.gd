extends SceneTree

const Settlement = preload("res://scripts/settlement_scene.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run_checks")


func run_checks() -> void:
	var scene = Settlement.new()
	root.add_child(scene)
	await process_frame
	var archer = {"type": "archer", "level": 1}
	var player = scene.unit_model(scene.content, archer, Vector3(0, 0, 8), false, true)
	var defender = scene.unit_model(scene.content, archer, Vector3(0, 0, -8), true, false)
	check_facing(player, defender, "Player formation faces the enemy")
	check_facing(defender, player, "Defending formation faces the enemy")
	defender.position = Vector3(5, 0, -8)
	scene.face_unit_toward(player, defender)
	check_facing(player, defender, "Archer re-aims at its selected target")
	var current_rotation = player.rotation.y
	defender.position = player.position
	scene.face_unit_toward(player, defender)
	check(is_equal_approx(player.rotation.y, current_rotation), "Coincident targets do not introduce an unstable turn")
	print("BATTLE_ORIENTATION ", "PASS" if failures.is_empty() else failures)
	scene.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)


func check_facing(actor: Node3D, target: Node3D, label: String) -> void:
	var forward = actor.global_transform.basis * Vector3(0, 0, 1)
	var direction = target.global_position - actor.global_position
	direction.y = 0
	check(forward.normalized().dot(direction.normalized()) > .999, label)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
