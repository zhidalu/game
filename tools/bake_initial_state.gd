extends SceneTree

# Run with Godot in editor mode after changing world generation.
const Simulation = preload("res://scripts/kingdom_sim.gd")

func _initialize() -> void:
	var sim = Simulation.new()
	var snapshot = {"world_hash": JSON.stringify(Simulation.WORLD).sha256_text(), "state": sim.generate_initial_state()}
	var file = FileAccess.open("res://assets/world/initial_state.bin", FileAccess.WRITE)
	if file == null:
		push_error("Cannot write the initial world state.")
		quit(1)
		return
	file.store_var(snapshot)
	file.close()
	quit()
