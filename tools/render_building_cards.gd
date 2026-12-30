extends SceneTree

const Settlement = preload("res://scripts/settlement_scene.gd")
const Sim = preload("res://scripts/kingdom_sim.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var viewport = SubViewport.new()
	viewport.size = Vector2i(480, 320)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var scene = Settlement.new()
	viewport.add_child(scene)
	scene.mode = "thumbnail"
	scene.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	scene.camera.size = 17
	scene.camera.position = Vector3(15, 13, 19)
	scene.camera.look_at(Vector3(0, 2, 0))
	for type in Sim.BUILDINGS:
		for child in scene.content.get_children():
			child.free()
		var district = Node3D.new()
		scene.content.add_child(district)
		scene.build_lot(district, {"type": type, "level": 2})
		scene.box(scene.content, Vector3(0, -.18, 0), Vector3(15, .3, 15), Color("#636c4f"))
		for frame in range(8):
			await process_frame
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png("res://assets/ui/buildings/" + type + ".png")
		print("BUILDING_CARD ", type)
	quit()
