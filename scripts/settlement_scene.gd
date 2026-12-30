extends Node3D

signal lot_selected(index: int)
const GroundArt = preload("res://scripts/town_ground.gd")
const Art = preload("res://scripts/town_art.gd")
const Land = preload("res://scripts/settlement_land.gd")
const Sim = preload("res://scripts/kingdom_sim.gd")
var model_cache: Dictionary = {}
var foliage_templates: Dictionary = {}
var landscape_cache: Dictionary = {}
var art: RefCounted
var material_cache: Dictionary = {}
var civilization_material_cache: Dictionary = {}
var box_mesh_cache: Dictionary = {}
var selection_marker: Node3D
var pitch = .62
var walkers: Array = []
var smoke: Array = []
var last_signature = ""
var ghost: Node3D
var camera_target = Vector3(0, 0, 4)
var camera: Camera3D
var content: Node3D
var angle = 0.60
var distance = 44.0
var selected_lot = -1
var lot_nodes: Array = []
var animations: Array = []
var mode = "city"
var city_data: Dictionary
var battle_actors: Array = []
var battle_volley = 0
var battle_generation = 0
var battle_fx_materials: Dictionary = {}
var battle_audio: Dictionary = {}

var terrain_color = Color("#71906a")
var time = 0.0
var flotilla: Array = []

const CIVILIZATION_STYLES = ["北境石堡", "河谷城邦", "海湾商邦", "沙海王朝"]


func civilization_index() -> int:
	var owner = str(city_data.get("owner", "player"))
	if owner == "player":
		return 0
	var faction_number = int(owner.trim_prefix("faction_")) if owner.begins_with("faction_") else 0
	return mini(3, maxi(0, floori(float(faction_number - 1) / 8.0)))


func civilization_style() -> String:
	return CIVILIZATION_STYLES[civilization_index()]


func civilization_color() -> Color:
	return [Color("#748391"), Color("#b19b74"), Color("#628b98"), Color("#bd995f")][civilization_index()]


func _ready() -> void:
	art = Art.new(self)
	var environment = WorldEnvironment.new()
	var settings = Environment.new()
	settings.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#7896b1")
	sky_material.sky_horizon_color = Color("#cad2c6")
	sky_material.ground_bottom_color = Color("#4e5843")
	sky_material.ground_horizon_color = Color("#c2c8b5")
	sky.sky_material = sky_material
	settings.sky = sky
	settings.background_color = Color("#aeb8b5")
	settings.fog_enabled = true
	settings.fog_light_color = Color("#b0b8ad")
	settings.fog_density = .00045
	settings.ambient_light_sky_contribution = .65
	settings.ssao_enabled = true
	settings.ssao_radius = 1.1
	settings.ssao_intensity = 1.35
	settings.ssao_detail = .7
	settings.tonemap_exposure = 1.0
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	settings.ambient_light_color = Color("#b8caca")
	settings.ambient_light_energy = .55
	settings.tonemap_mode = Environment.TONE_MAPPER_ACES
	settings.adjustment_enabled = true
	settings.adjustment_contrast = 1.04
	settings.adjustment_saturation = 1.0
	environment.environment = settings
	add_child(environment)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-49, -34, 0)
	light.light_color = Color("#fff1db")
	light.light_energy = 1.15
	light.light_angular_distance = 1.5
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 120
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.shadow_blur = 1.3
	light.shadow_bias = .04
	add_child(light)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 42
	add_child(camera)
	content = Node3D.new()
	add_child(content)
	update_camera()


func material(color: Color) -> StandardMaterial3D:
	if material_cache.has(color):
		return material_cache[color]
	var value = StandardMaterial3D.new()
	material_cache[color] = value
	value.albedo_color = color
	value.roughness = .87
	return value


func box(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh = MeshInstance3D.new()
	if not box_mesh_cache.has(size):
		var shape = BoxMesh.new()
		shape.size = size
		box_mesh_cache[size] = shape
	mesh.mesh = box_mesh_cache[size]
	mesh.material_override = material(color)
	mesh.position = position
	parent.add_child(mesh)
	return mesh


func model(
	parent: Node3D, path: String, position: Vector3, scale_value: float = 1.0, rotation: float = 0.0
) -> Node3D:
	if not model_cache.has(path):
		model_cache[path] = load("res://assets/models/" + path)
	var value = model_cache[path].instantiate() as Node3D
	value.position = position
	value.scale = Vector3.ONE * scale_value
	value.rotation.y = rotation
	if mode == "city" and (path.begins_with("kaykit-medieval/building_") or path == "castle-kit/wall.glb"):
		apply_civilization_tint(value)
	parent.add_child(value)
	return value


func apply_civilization_tint(root: Node3D) -> void:
	var tint = civilization_color()
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for surface_index in range(mesh.mesh.get_surface_count()):
			var original = mesh.mesh.surface_get_material(surface_index)
			if original is StandardMaterial3D:
				var cache_key = "%d:%d:%d" % [original.get_instance_id(), surface_index, civilization_index()]
				if not civilization_material_cache.has(cache_key):
					var tinted = original.duplicate() as StandardMaterial3D
					tinted.albedo_color = original.albedo_color.lerp(tint, .2)
					civilization_material_cache[cache_key] = tinted
				mesh.set_surface_override_material(surface_index, civilization_material_cache[cache_key])


func clear() -> void:
	battle_generation += 1
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	animations.clear()
	lot_nodes.clear()
	battle_actors.clear()
	battle_volley = 0
	flotilla.clear()
	walkers.clear()
	smoke.clear()


func update_camera() -> void:
	var height = distance * pitch
	camera.position = camera_target + Vector3(sin(angle) * distance, height, cos(angle) * distance)
	camera.look_at(camera_target)


func orbit(delta: Vector2) -> void:
	angle -= delta.x * .007
	pitch = clampf(pitch + delta.y * .002, .28, 1.2)
	update_camera()


func zoom_camera(amount: float) -> void:
	distance = clampf(distance + amount, 16, 145)
	update_camera()


func lot_position(index: int) -> Vector3:
	return Vector3(-10.8 + (index % 4) * 7.2, 0, -7.2 + (index / 4) * 7.2)


func house(parent: Node3D, position: Vector3, level: int = 1, size_value: float = 1.7) -> void:
	art.house(parent, position, level, size_value, absi(int(position.x * 3 + position.z)))


func tower(parent: Node3D, position: Vector3, height: int, scale_value: float = 1.3) -> void:
	var hexagonal = civilization_index() == 2
	var prefix = "castle-kit/tower-hexagon-" if hexagonal else "castle-kit/tower-square-"
	var base = model(parent, prefix + "base.glb", position, scale_value)
	for floor_index in range(height):
		model(base, prefix + ("mid.glb" if hexagonal else "mid-windows.glb"), Vector3(0, 1 + floor_index, 0))
	var roof_path = prefix + ("top.glb" if civilization_index() == 3 else ("roof.glb" if hexagonal else "top-roof-high.glb"))
	var roof = model(base, roof_path, Vector3(0, 1 + height, 0))
	var roof_colors = [Color("#596069"), Color("#876647"), Color("#536977"), Color("#9b6539")]
	for mesh in base.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
			var original = mesh.mesh.surface_get_material(0)
			if original is StandardMaterial3D:
				var tinted = original.duplicate() as StandardMaterial3D
				tinted.albedo_color = original.albedo_color.lerp(civilization_color(), .18)
				mesh.material_override = tinted
	recolor(roof, roof_colors[civilization_index()])


func city(city: Dictionary, selection: int = -1) -> void:
	if mode == "city" and last_signature == city_signature(city):
		city_data = city
		select_building(selection)
		return
	clear()
	mode = "city"
	city_data = city
	selected_lot = selection
	Land.prepare(city)
	build_landscape()
	build_city_walls()
	var rng = RandomNumberGenerator.new()
	rng.seed = int(city["position"][0]) * 913 + int(city["position"][1])
	var vegetation = Node3D.new()
	content.add_child(vegetation)
	var cleared = {}
	for id in city.get("cleared_trees", []):
		cleared[id] = true
	var foliage_groups: Dictionary = {}
	var tree_index = 0
	for tree in Land.forest(city):
		tree_index += 1
		if cleared.has(tree["id"]):
			continue
		var point: Vector2 = tree["point"]
		var tree_types = [
			"tree_oak", "tree_detailed", "tree_small", "tree_pineTallA_detailed", "tree_pineRoundA"
		]
		var path = "nature-kit/" + tree_types[tree_index % tree_types.size()] + ".glb"
		if city["terrain"] == "沙漠":
			path = "nature-kit/tree_palmDetailedShort.glb"
		add_foliage(foliage_groups, vegetation, path, ground(point), tree["scale"], tree["rotation"])
	for job in city["jobs"]:
		if job["kind"] == "clearing":
			var point = Vector2(job["position"][0], job["position"][1])
			var marker = Node3D.new()
			marker.position = ground(point, .15)
			content.add_child(marker)
			selection_ring(marker, 8, Color("#e5bd72"))
			model(marker, "fantasy-town-kit/cart.glb", Vector3.ZERO, 1.4)
			var notice = Label3D.new()
			notice.text = "伐木开荒中"
			notice.position.y = 5
			notice.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			notice.font_size = 36
			marker.add_child(notice)
	build_ground_cover(vegetation, rng, foliage_groups)
	finish_foliage(vegetation, foliage_groups)
	for index in range(city["lots"].size()):
		var lot: Dictionary = city["lots"][index]
		if lot["type"] == "empty" and not lot.has("planned_type"):
			continue
		var point = Vector2(lot["position"][0], lot["position"][1])
		var root = Node3D.new()
		root.position = ground(point)
		root.rotation.y = float(lot.get("rotation", 0))
		content.add_child(root)
		lot_nodes.append(root)
		if lot["type"] != "empty":
			build_lot(root, lot)
		if (
			lot.has("planned_type")
			or city["jobs"].any(
				func(job): return job["kind"] == "building" and int(job["lot"]) == index
			)
		):
			for side in [-2.4, 2.4]:
				for corner in [-2.0, 2.0]:
					box(root, Vector3(side, 1.5, corner), Vector3(.14, 3, .14), Color("#987348"))
				box(root, Vector3(0, 1.1, side * .8), Vector3(5, .15, .18), Color("#c09c67"))
			model(root, "fantasy-town-kit/cart.glb", Vector3(1, 0, 1), 1.5)
		batch_static_models(root)
		var body = StaticBody3D.new()
		body.set_meta("lot", index)
		body.collision_layer = 1
		var shape = CollisionShape3D.new()
		var collider = BoxShape3D.new()
		var width = Land.radius(lot.get("planned_type", lot["type"])) * 1.65
		collider.size = Vector3(width, 6, width)
		shape.shape = collider
		shape.position.y = 2.0
		body.add_child(shape)
		root.add_child(body)
		if index == selection:
			selection_ring(root, Land.radius(lot["type"]), Color("#e8cd8d"))
		if lot["type"] == "shipyard":
			build_harbor(point, city)
	spawn_garrison(city["units"])
	spawn_townsfolk()
	merge_static_batches()
	last_signature = city_signature(city)
	for actor in content.get_children():
		if actor.has_meta("garrison"):
			actor.position.y = Land.height(city, Vector2(actor.position.x, actor.position.z))


func build_ground_cover(parent: Node3D, rng: RandomNumberGenerator, groups: Dictionary) -> void:
	if city_data["terrain"] == "沙漠":
		return
	var names = [
		"grass_large",
		"grass_leafs",
		"plant_bushSmall",
		"plant_bushDetailed",
		"flower_purpleA",
		"flower_yellowA"
	]
	for i in range(1800):
		var point = Vector2(rng.randf_range(-81, 81), rng.randf_range(-81, 81))
		if Land.water_distance(city_data, point) < 2 or Land.wall_distance(point, city_data) < 1.2:
			continue
		if near_road(point, 1.8):
			continue
		var blocked = false
		for lot in city_data["lots"]:
			if lot["type"] == "empty":
				continue
			if (
				point.distance_to(Vector2(lot["position"][0], lot["position"][1]))
				< Land.radius(lot["type"])
			):
				blocked = true
				break
		if blocked:
			continue
		var index = i % names.size() if i % 4 == 0 else i % 2
		add_foliage(
			groups,
			parent,
			"nature-kit/" + names[index] + ".glb",
			ground(point),
			rng.randf_range(.38, .75),
			rng.randf_range(-PI, PI)
		)


func add_foliage(groups: Dictionary, parent: Node3D, path: String, point: Vector3, size: float, rotation: float) -> void:
	if not foliage_templates.has(path):
		var prototype = model(parent, path, Vector3.ZERO)
		art.foliage(prototype)
		var meshes: Array = []
		var inverse = prototype.global_transform.affine_inverse()
		for mesh in prototype.find_children("*", "MeshInstance3D", true, false):
			meshes.append({"mesh": mesh.mesh, "material": mesh.material_override, "transform": inverse * mesh.global_transform})
		foliage_templates[path] = meshes
		parent.remove_child(prototype)
		prototype.queue_free()
	var placement = Transform3D(Basis(Vector3.UP, rotation).scaled(Vector3.ONE * size), point)
	for part in foliage_templates[path]:
		var mesh: Mesh = part["mesh"]
		var material_value: Material = part["material"]
		var key = str(mesh.get_instance_id()) + ":" + str(material_value.get_instance_id() if material_value else 0)
		if not groups.has(key):
			groups[key] = {"mesh": mesh, "material": material_value, "transforms": []}
		groups[key]["transforms"].append(placement * part["transform"])


func finish_foliage(parent: Node3D, groups: Dictionary) -> void:
	for group in groups.values():
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = group["mesh"]
		multi.instance_count = group["transforms"].size()
		for i in range(multi.instance_count):
			multi.set_instance_transform(i, group["transforms"][i])
		var instance = MultiMeshInstance3D.new()
		instance.multimesh = multi
		instance.material_override = group["material"]
		parent.add_child(instance)


func ground(point: Vector2, offset: float = 0.0) -> Vector3:
	return Vector3(point.x, Land.height(city_data, point) + offset, point.y)


func build_city_walls() -> void:
	var wall_root = Node3D.new()
	content.add_child(wall_root)
	for boundary in Land.boundaries(city_data):
		for i in range(boundary.size()):
			var a: Vector2 = boundary[i]
			var b: Vector2 = boundary[(i + 1) % boundary.size()]
			var steps = ceili(a.distance_to(b) / 1.7)
			var direction = (b - a).normalized()
			for j in range(steps):
				var p = a.lerp(b, (float(j) + .5) / steps)
				var gateway = false
				for gate in Land.gates(city_data):
					if p.distance_to(gate) < 2.7:
						gateway = true
				if gateway or Land.water_distance(city_data, p) < 2:
					continue
				var wall = model(
					wall_root,
					"castle-kit/wall.glb",
					ground(p),
					1.65,
					atan2(direction.x, direction.y)
				)
				for mesh in wall.find_children("*", "MeshInstance3D", true, false):
						mesh.material_override = art.surface("stone", civilization_color().lerp(Color("#98998b"), .55))
			if Land.water_distance(city_data, a) >= 2:
				tower(wall_root, ground(a), 1, 1.6)
	for gate in Land.gates(city_data):
		if Land.water_distance(city_data, gate) < 2:
			continue
		build_gatehouse(wall_root, gate)
		var label_node = Label3D.new()
		label_node.text = civilization_style() + " · 城门"
		label_node.position = ground(gate, 4.5)
		label_node.font_size = 28
		label_node.pixel_size = .012
		label_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_node.modulate = Color("#dfd2b2")
		content.add_child(label_node)
	batch_static_models(wall_root)

func build_gatehouse(parent: Node3D, gate: Vector2) -> void:
	var tangent = Vector2.RIGHT
	var closest_distance = INF
	for boundary in Land.boundaries(city_data):
		for index in range(boundary.size()):
			var a: Vector2 = boundary[index]
			var b: Vector2 = boundary[(index + 1) % boundary.size()]
			var closest = Geometry2D.get_closest_point_to_segment(gate, a, b)
			var distance_to_edge = gate.distance_squared_to(closest)
			if distance_to_edge < closest_distance:
				closest_distance = distance_to_edge
				tangent = (b - a).normalized()
	var gate_root = Node3D.new()
	gate_root.name = "Gatehouse"
	gate_root.position = ground(gate)
	gate_root.rotation.y = atan2(-tangent.y, tangent.x)
	parent.add_child(gate_root)
	var stone = civilization_color().lerp(Color("#b6ad96"), .55)
	for side in [-1.0, 1.0]:
		art.solid(gate_root, Vector3(side * 1.95, 1.05, 0), Vector3(.9, 2.1, 1.7), "stone", stone)
		tower(gate_root, Vector3(side * 2.65, 0, 0), 2, 1.5)
	var geometry = SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in range(12):
		var angle_a = PI * segment / 12.0
		var angle_b = PI * (segment + 1) / 12.0
		var vertices: Array[Vector3] = []
		for depth in [-.86, .86]:
			for pair in [[1.5, angle_a], [2.4, angle_a], [2.4, angle_b], [1.5, angle_b]]:
				vertices.append(Vector3(cos(pair[1]) * pair[0], 2.1 + sin(pair[1]) * pair[0], depth))
		for face in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
			for corner in [0, 1, 2, 0, 2, 3]:
				var vertex = vertices[face[corner]]
				geometry.set_uv(Vector2(vertex.x, vertex.y) * .5)
				geometry.add_vertex(vertex)
	geometry.generate_normals()
	var arch = MeshInstance3D.new()
	arch.name = "PassageArch"
	arch.mesh = geometry.commit()
	arch.material_override = art.surface("stone", stone)
	gate_root.add_child(arch)
	for index in range(7):
		art.solid(gate_root, Vector3(-2.1 + index * .7, 4.55, 0), Vector3(.42, .5, 1.7), "stone", stone)
	var portcullis = model(gate_root, "castle-kit/gate.glb", Vector3(0, 1.25, 0), 3.0, PI * .5)
	portcullis.name = "RaisedPortcullis"
	for mesh in portcullis.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material(Color("#534a3b"))

func near_road(point: Vector2, width: float) -> bool:
	for road in city_data.get("roads", []):
		for i in range(1, road.size()):
			var a = Vector2(road[i - 1][0], road[i - 1][1])
			var b = Vector2(road[i][0], road[i][1])
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < width:
				return true
	return false


func build_landscape() -> void:
	var grass = Color("#597143") if city_data["terrain"] != "沙漠" else Color("#b5a178")
	var key = str([city_data["position"], city_data["terrain"], city_data["coastal"], city_data.get("river_access", false)])
	if not landscape_cache.has(key):
		if landscape_cache.size() >= 3:
			landscape_cache.erase(landscape_cache.keys()[0])
		var near_mesh = create_land_mesh(grass)
		landscape_cache[key] = {"near": near_mesh, "collision": near_mesh.create_trimesh_shape(), "distant": create_distant_mesh(grass)}
	var cached: Dictionary = landscape_cache[key]
	var land_mesh = MeshInstance3D.new()
	land_mesh.mesh = cached["near"]
	var land_material = ShaderMaterial.new()
	land_material.shader = load("res://scripts/ground.gdshader")
	land_material.set_shader_parameter(
		"ground_texture", load("res://assets/terrain/grass_detail.jpg")
	)
	land_material.set_shader_parameter("soil_texture", load("res://assets/terrain/soil.jpg"))
	land_material.set_shader_parameter("paving_texture", load("res://assets/terrain/paving.jpg"))
	land_material.set_shader_parameter("land_mask", GroundArt.terrain_mask(city_data))
	land_mesh.material_override = land_material
	content.add_child(land_mesh)
	var body = StaticBody3D.new()
	body.collision_layer = 2
	var collision = CollisionShape3D.new()
	collision.shape = cached["collision"]
	body.add_child(collision)
	land_mesh.add_child(body)
	var distant = MeshInstance3D.new()
	distant.mesh = cached["distant"]
	distant.material_override = land_material
	content.add_child(distant)
	if city_data["coastal"] or city_data.get("river_access", false):
		var water = MeshInstance3D.new()
		var plane = PlaneMesh.new()
		plane.size = Vector2(520, 520)
		water.mesh = plane
		water.position.y = .05
		var shader_material = ShaderMaterial.new()
		shader_material.shader = load("res://scripts/water.gdshader")
		water.material_override = shader_material
		content.add_child(water)


func create_land_mesh(grass: Color) -> ArrayMesh:
	var side = 133
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var colors = PackedColorArray()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()
	vertices.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	uvs.resize(side * side)
	for z in range(side):
		for x in range(side):
			var point = Vector2(-132 + x * 2, -132 + z * 2)
			var index = z * side + x
			var height = Land.height(city_data, point)
			var bank = Land.water_distance(city_data, point)
			var color = grass.lerp(Color("#8b8970"), clampf((height - 3) / 9, 0, .75))
			if bank < 4:
				color = color.lerp(Color("#b5aa82"), 1 - smoothstep(0, 4, bank))
			colors[index] = color.lightened((sin(point.x * .35) * cos(point.y * .29) + 1) * .025)
			vertices[index] = Vector3(point.x, height, point.y)
			normals[index] = Vector3(
				Land.height(city_data, point - Vector2(.1, 0)) - Land.height(city_data, point + Vector2(.1, 0)),
				.2,
				Land.height(city_data, point - Vector2(0, .1)) - Land.height(city_data, point + Vector2(0, .1))
			).normalized()
			uvs[index] = point * .12
			if x < side - 1 and z < side - 1:
				indices.append_array(PackedInt32Array([index, index + 1, index + side, index + 1, index + side + 1, index + side]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface = ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return surface


func create_distant_mesh(grass: Color) -> ArrayMesh:
	var side = 81
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var colors = PackedColorArray()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()
	vertices.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	uvs.resize(side * side)
	for z in range(side):
		for x in range(side):
			var point = Vector2(-240 + x * 6, -240 + z * 6)
			var index = z * side + x
			var height = Land.height(city_data, point)
			vertices[index] = Vector3(point.x, height, point.y)
			normals[index] = Vector3(
				Land.height(city_data, point - Vector2(1, 0)) - Land.height(city_data, point + Vector2(1, 0)),
				2,
				Land.height(city_data, point - Vector2(0, 1)) - Land.height(city_data, point + Vector2(0, 1))
			).normalized()
			colors[index] = grass.lerp(Color("#81816c"), clampf(height / 65.0, 0, .55))
			uvs[index] = point * .12
			if x < side - 1 and z < side - 1 and not (point.x >= -132 and point.x < 132 and point.y >= -132 and point.y < 132):
				indices.append_array(PackedInt32Array([index, index + 1, index + side, index + 1, index + side + 1, index + side]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func selection_ring(parent: Node3D, radius_value: float, color: Color) -> void:
	var mesh = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = radius_value - .06
	torus.outer_radius = radius_value + .06
	torus.rings = 32
	torus.ring_segments = 8
	mesh.mesh = torus
	mesh.position.y = .15
	mesh.material_override = material(color)
	parent.add_child(mesh)


func build_harbor(point: Vector2, city: Dictionary) -> void:
	var outward = Vector2(0, 1)
	if city.get("river_access", false) and absf(point.x - Land.river_center(point.y)) < 14:
		outward = Vector2(signf(Land.river_center(point.y) - point.x), 0)
	for i in range(5):
		var p = point + outward * (3 + i * 2.5)
		model(
			content,
			"pirate-kit/structure-platform-dock.glb",
			Vector3(p.x, .05, p.y),
			1.1,
			atan2(outward.x, outward.y)
		)
	var count = mini(5, int(city["fleet"]["transport"]) + int(city["fleet"]["warship"]))
	for i in range(count):
		var p = point + outward * 14 + Vector2(outward.y, -outward.x) * (i * 5 - 8)
		var ship = model(
			content,
			(
				"pirate-kit/ship-large.glb"
				if i >= int(city["fleet"]["transport"])
				else "pirate-kit/ship-small.glb"
			),
			Vector3(p.x, 0, p.y),
			.65,
			atan2(outward.x, outward.y)
		)
		flotilla.append(ship)


func ground_pick(point: Vector2) -> Dictionary:
	var start = camera.project_ray_origin(point)
	var query = PhysicsRayQueryParameters3D.create(
		start, start + camera.project_ray_normal(point) * 500, 2
	)
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var p: Vector3 = hit["position"]
	return {"point": Vector2(p.x, p.z)}


func preview(type: String, point: Vector2, rotation_value: float, valid: bool) -> void:
	var rebuild = (
		not is_instance_valid(ghost)
		or ghost.get_meta("type", "") != type
		or ghost.get_meta("valid", not valid) != valid
	)
	if rebuild:
		if is_instance_valid(ghost):
			ghost.free()
		ghost = Node3D.new()
		ghost.set_meta("type", type)
		ghost.set_meta("valid", valid)
		content.add_child(ghost)
	ghost.position = ground(point, .1)
	ghost.rotation.y = rotation_value
	if not rebuild:
		return
	if type in ["road", "clearing"]:
		selection_ring(
			ghost, 8 if type == "clearing" else 1, Color("#8cc8ac") if valid else Color("#d67c6a")
		)
		return
	build_lot(ghost, {"type": type, "level": 1})
	var tint = material(Color(.35, .85, .65, .5) if valid else Color(.9, .3, .22, .5))
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh in ghost.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = tint
	selection_ring(ghost, Land.radius(type), Color("#8cc8ac") if valid else Color("#d67c6a"))


func clear_preview() -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()


func pan_camera(movement: Vector2) -> void:
	var right = Vector3(cos(angle), 0, -sin(angle))
	var forward = Vector3(sin(angle), 0, cos(angle))
	camera_target -= (right * movement.x + forward * movement.y) * distance * .0013
	camera_target.x = clampf(camera_target.x, -120, 120)
	camera_target.z = clampf(camera_target.z, -120, 120)
	update_camera()


func build_lot(root: Node3D, lot: Dictionary) -> void:
	art.build_lot(root, lot)


func unit_model(
	parent: Node3D,
	unit: Dictionary,
	point: Vector3,
	enemy: bool = false,
	face_negative_z: bool = false
) -> Node3D:
	var root = Node3D.new()
	root.position = point
	if face_negative_z:
		root.rotation.y = PI
	parent.add_child(root)
	var data: Dictionary = Sim.UNITS[unit["type"]]
	var unit_type: String = unit["type"]
	if unit_type == "catapult":
		model(root, data["model"], Vector3.ZERO, 1.0, PI * .5)
	else:
		var rider_position = Vector3.ZERO
		if unit_type == "cavalry":
			var horse = model(root, "quaternius-animal/Horse.glb", Vector3.ZERO, .38)
			var horse_animation = (
				horse.find_child("AnimationPlayer", true, false) as AnimationPlayer
			)
			if horse_animation != null:
				horse_animation.play("AnimalArmature|Idle")
				root.set_meta("horse_animation", horse_animation)
			rider_position = Vector3(0, 1.15, .05)
		var figure = model(
			root, data["model"], rider_position, 1.4 + .08 * (int(unit["level"]) - 1)
		)
		var animation = figure.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animation != null:
			animations.append(animation)
			animation.play("sit" if unit_type == "cavalry" else "idle")
		var skeletons = figure.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			var skeleton = skeletons[0] as Skeleton3D
			var attachment = BoneAttachment3D.new()
			attachment.bone_name = "arm-right"
			skeleton.add_child(attachment)
			var weapon = model(
				attachment,
				"mini-characters/" + data["weapon"] + ".glb",
				Vector3(.08, -.12, .08),
				.85
			)
			weapon.rotation_degrees = Vector3(0, 0, 15 if data["weapon"] == "weapon-spear" else -60)
			if unit_type in ["shield", "royal", "cavalry"]:
				var shield_attach = BoneAttachment3D.new()
				shield_attach.bone_name = "arm-left"
				skeleton.add_child(shield_attach)
				model(
					shield_attach, "mini-characters/shield-rectangle.glb", Vector3(0, -.1, .06), .9
				)
		else:
			model(
				root,
				"mini-characters/" + data["weapon"] + ".glb",
				rider_position + Vector3(.4, .65, .05),
				1.6
			)
	var ring = MeshInstance3D.new()
	var shape = CylinderMesh.new()
	shape.top_radius = .85 if unit["type"] in ["catapult", "cavalry"] else .42
	shape.bottom_radius = shape.top_radius
	shape.height = .035
	shape.radial_segments = 12
	ring.mesh = shape
	ring.position.y = .03
	ring.material_override = material(Color("#bc6a54") if enemy else Color("#529ba5"))
	root.add_child(ring)
	return root


func spawn_garrison(units: Array) -> void:
	var count = 0
	for unit in units:
		for j in range(mini(3, int(unit["count"]))):
			if count >= 15:
				return
			var actor = unit_model(
				content, unit, Vector3(-5 + (count % 5) * 1.1, .02, 11.4 + (count / 5) * .65)
			)
			actor.set_meta("garrison", true)
			actor.rotation.y = atan2(actor.position.x, actor.position.z)
			count += 1


func pick(point: Vector2) -> int:
	var start = camera.project_ray_origin(point)
	var end = start + camera.project_ray_normal(point) * 200
	var query = PhysicsRayQueryParameters3D.create(start, end, 1)
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return -1
	return int(hit["collider"].get_meta("lot", -1))


func battle(battle_data: Dictionary, order: Dictionary, defender: Dictionary) -> void:
	clear()
	mode = "battle"
	camera_target = Vector3(0, 1, -3)
	# The default view favours the player's formation front while retaining the whole line.
	angle = 2.05
	distance = 32
	pitch = .42
	update_camera()
	if battle_data["stage"] == "sea":
		var water = MeshInstance3D.new()
		var surface = PlaneMesh.new()
		surface.size = Vector2(180, 180)
		water.mesh = surface
		var water_material = ShaderMaterial.new()
		water_material.shader = load("res://scripts/water.gdshader")
		water.material_override = water_material
		content.add_child(water)
		build_battle_islands()
		for side in [0, 1]:
			var count = mini(
				4,
				int(order["fleet"]["warship"]) if side == 0 else int(defender["fleet"]["warship"])
			)
			for i in range(maxi(1, count)):
				var ship = model(
					content,
					(
						"pirate-kit/ship-large.glb"
						if side == 0
						else "pirate-kit/ship-pirate-large.glb"
					),
					Vector3((i - (maxi(1, count) - 1) * .5) * 8, 0, 7 if side == 0 else -8),
					.65,
					PI * .5 if side == 0 else -PI * .5
				)
				flotilla.append(ship)
		return
	var ground_mesh = build_battle_terrain()
	var ground_material = ShaderMaterial.new()
	ground_material.shader = load("res://scripts/battle_ground.gdshader")
	ground_material.set_shader_parameter(
		"grass_texture",
		load(
			(
				"res://assets/terrain/soil.jpg"
				if defender["terrain"] == "沙漠"
				else "res://assets/terrain/grass_detail.jpg"
			)
		)
	)
	ground_material.set_shader_parameter("soil_texture", load("res://assets/terrain/soil.jpg"))
	ground_material.set_shader_parameter(
		"base_tint", Color("#c5ac7c") if defender["terrain"] == "沙漠" else Color("#a0b48c")
	)
	ground_mesh.material_override = ground_material
	var rng = RandomNumberGenerator.new()
	rng.seed = int(defender["position"][0]) * 109 + int(defender["position"][1])
	var landscape = Node3D.new()
	content.add_child(landscape)
	for i in range(165):
		var side = -1 if i % 2 == 0 else 1
		var x = side * rng.randf_range(16, 95)
		var z = rng.randf_range(-100, 70)
		if absf(x) < 34 and z < -14:
			continue
		var point = Vector3(x, battle_ground_height(Vector2(x, z)), z)
		if defender["terrain"] == "沙漠" or i % 6 == 0:
			var rock = model(
				landscape,
				"nature-kit/rock_largeA.glb",
				point,
				rng.randf_range(1.0, 2.2),
				rng.randf_range(-PI, PI)
			)
			for mesh in rock.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = art.surface("stone", Color("#85897d"))
		else:
			var tree = model(
				landscape,
				"nature-kit/" + ("tree_oak.glb" if i % 3 == 0 else "tree_pineTallA_detailed.glb"),
				point,
				rng.randf_range(1.8, 3.2),
				rng.randf_range(-PI, PI)
			)
			art.foliage(tree)
	batch_static_models(landscape)
	var fortification = Node3D.new()
	content.add_child(fortification)
	for i in range(-18, 19):
		if abs(i) <= 2:
			continue
		var wall = model(fortification, "castle-kit/wall.glb", Vector3(i * 1.5, 0, -15), 1.5)
		for mesh in wall.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = art.surface("stone", Color("#929488"))
	var gate = model(fortification, "castle-kit/gate.glb", Vector3(0, 0, -15), 2.2, PI * .5)
	for mesh in gate.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = art.surface("stone", Color("#8f9183"))
	for x in [-27, -12, 12, 27]:
		tower(fortification, Vector3(x, 0, -15), 1, 1.8)
		model(fortification, "castle-kit/flag-wide.glb", Vector3(x, 5.3, -15), 1.0)
	for i in range(12):
		var x = -24.0 + (i % 6) * 9.5 + rng.randf_range(-1, 1)
		var z = -25.0 - floori(i / 6.0) * 9.0
		var root = Node3D.new()
		root.position = Vector3(x, battle_ground_height(Vector2(x, z)), z)
		fortification.add_child(root)
		art.house(root, Vector3.ZERO, 1, 1.4, i)
	batch_static_models(fortification)
	var siege = Node3D.new()
	content.add_child(siege)
	model(siege, "castle-kit/siege-catapult.glb", Vector3(-12, 0, 12), 1.7, PI)
	model(siege, "fantasy-town-kit/cart.glb", Vector3(12, 0, 14), 1.6, .4)
	model(siege, "castle-kit/flag.glb", Vector3(-13, 0, 8), 1.5)
	batch_static_models(siege)
	for side in [0, 1]:
		var units: Array = order["units"] if side == 0 else defender["units"]
		var index = 0
		var front_index = 0
		var rear_index = 0
		var siege_index = 0
		var representation: Array = []
		# Round-robin allocation preserves every type in a mixed army under the visual cap.
		for round_index in range(8):
			for unit in units:
				var limit = mini(4 if unit["type"] == "catapult" else 8, int(unit["count"]) * 2)
				if round_index < limit and representation.size() < 30:
					representation.append(unit)
		for unit in representation:
			var is_siege = unit["type"] == "catapult"
			var ranged = unit["type"] == "archer" or is_siege
			var slot = siege_index if is_siege else (rear_index if ranged else front_index)
			var spacing = 3.0 if is_siege else 1.55
			var columns = 4 if is_siege else 8
			var depth = 12.0 if is_siege else (7.5 if ranged else 2.1)
			var point = Vector3(
				-((columns - 1) * spacing * .5) + (slot % columns) * spacing + (side * .3),
				0,
				(
					(depth + floori(slot / float(columns)) * (3.0 if is_siege else 1.55))
					* (1 if side == 0 else -1)
				)
			)
			if is_siege:
				siege_index += 1
			elif ranged:
				rear_index += 1
			else:
				front_index += 1
			# Player formations stand at +Z and face -Z. The opposing side faces +Z.
			var actor = unit_model(content, unit, point, side == 1, side == 0)
			actor.set_meta("side", side)
			actor.set_meta("origin", point)
			actor.set_meta("archer", unit["type"] == "archer")
			actor.set_meta("unit_type", unit["type"])
			battle_actors.append(actor)
			index += 1

		var rank = 0
		for actor in battle_actors:
			if int(actor.get_meta("side")) == side:
				actor.set_meta("rank", rank)
				actor.set_meta("total", index)
				rank += 1
	battle_sync_casualties(battle_data)


func battle_ground_height(point: Vector2) -> float:
	var distance = maxf(absf(point.x), absf(point.y))
	var slope = smoothstep(26.0, 110.0, distance)
	var hills = 13.0 * exp(-pow((point.x + 70.0) / 42.0, 2) - pow((point.y + 90.0) / 35.0, 2))
	hills += 16.0 * exp(-pow((point.x - 55.0) / 37.0, 2) - pow((point.y + 115.0) / 40.0, 2))
	return (
		slope
		* (
			4.0
			+ 3.5 * sin(point.x * .026) * cos(point.y * .027)
			+ 2.0 * sin(point.y * .048)
			+ hills
		)
	)


func build_battle_terrain() -> MeshInstance3D:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-180, 180, 4):
		for x in range(-180, 180, 4):
			var corners = [
				Vector2(x, z), Vector2(x + 4, z), Vector2(x, z + 4), Vector2(x + 4, z + 4)
			]
			for index in [0, 1, 2, 1, 3, 2]:
				var point: Vector2 = corners[index]
				var dx = (
					battle_ground_height(point - Vector2(.5, 0))
					- battle_ground_height(point + Vector2(.5, 0))
				)
				var dz = (
					battle_ground_height(point - Vector2(0, .5))
					- battle_ground_height(point + Vector2(0, .5))
				)
				surface.set_normal(Vector3(dx, 1, dz).normalized())
				surface.set_uv(point * .12)
				surface.add_vertex(Vector3(point.x, battle_ground_height(point), point.y))
	var terrain = MeshInstance3D.new()
	terrain.mesh = surface.commit()
	content.add_child(terrain)
	return terrain


func build_battle_islands() -> void:
	var islands = Node3D.new()
	content.add_child(islands)
	for index in range(3):
		var center = [Vector3(-42, 0, -45), Vector3(47, 0, -64), Vector3(-64, 0, -90)][index]
		var island = MeshInstance3D.new()
		var mesh = SphereMesh.new()
		mesh.radius = 1
		mesh.height = 2
		island.mesh = mesh
		island.position = center + Vector3(0, -2.0, 0)
		island.scale = Vector3(21 + index * 4, 5 + index, 10 + index * 3)
		island.material_override = art.surface("stone", Color("#7d8971"))
		islands.add_child(island)
		for tree_index in range(10):
			var x = (tree_index % 5 - 2) * 4.0
			var z = (floori(tree_index / 5.0) - .5) * 5.0
			var tree = model(
				islands,
				"nature-kit/tree_pineTallA_detailed.glb",
				center + Vector3(x, 1.3, z),
				2.6 + tree_index % 3 * .3
			)
			art.foliage(tree)
	batch_static_models(islands)


func battle_sync_casualties(battle_data: Dictionary) -> void:
	for actor in battle_actors:
		if not is_instance_valid(actor):
			continue
		var side = int(actor.get_meta("side"))
		var remaining = (
			(float(battle_data["player_hp"]) / maxf(1, float(battle_data["player_max"])))
			if side == 0
			else (float(battle_data["enemy_hp"]) / maxf(1, float(battle_data["enemy_max"])))
		)
		actor.visible = (
			int(actor.get_meta("rank", 0))
			< ceili(clampf(remaining, 0, 1) * int(actor.get_meta("total", 1)))
		)


func battle_target(actor: Node3D) -> Node3D:
	var candidates: Array = []
	for other in battle_actors:
		if (
			is_instance_valid(other)
			and other.visible
			and other.get_meta("side") != actor.get_meta("side")
		):
			candidates.append(other)
	if candidates.is_empty():
		return null
	candidates.sort_custom(
		func(a, b):
			return (
				actor.position.distance_squared_to(a.position)
				< actor.position.distance_squared_to(b.position)
			)
	)
	return candidates[(int(actor.get_meta("rank", 0)) + battle_volley) % mini(3, candidates.size())]


func battle_pulse(battle_data: Dictionary) -> void:
	if mode != "battle":
		return
	battle_volley += 1
	if battle_data["stage"] == "sea":
		play_battle_sound("cannon")
		naval_volley()
		return
	var has_archer = battle_actors.any(
		func(actor): return is_instance_valid(actor) and actor.visible and actor.get_meta("archer")
	)
	if has_archer:
		play_battle_sound("bow")
	if battle_actors.any(
		func(actor):
			return (
				is_instance_valid(actor)
				and actor.visible
				and actor.get_meta("unit_type", "") == "catapult"
			)
	):
		play_battle_sound("cannon")
	var sound_generation = battle_generation
	get_tree().create_timer(.34).timeout.connect(
		func():
			if mode == "battle" and sound_generation == battle_generation:
				play_battle_sound("impact")
	)
	for actor in battle_actors:
		if not is_instance_valid(actor) or not actor.visible:
			continue
		var target = battle_target(actor)
		if not is_instance_valid(target):
			continue
		face_unit_toward(actor, target)
		var rank = int(actor.get_meta("rank", 0))
		var delay = float(rank % 4) * .055
		var ranged = bool(actor.get_meta("archer"))
		var unit_type: String = actor.get_meta("unit_type", "")
		var animation_name = (
			"sit"
			if unit_type == "cavalry"
			else ("holding-right-shoot" if ranged else "attack-melee-right")
		)
		for animation in actor.find_children("*", "AnimationPlayer", true, false):
			if animation.has_animation(animation_name):
				animation.play(animation_name)
		if unit_type == "catapult":
			var start = actor.position + Vector3(0, 1.1, 0)
			var finish = target.position + Vector3(0, .4, 0)
			launch_projectile(start, finish, delay, true, true)
			var recoil = actor.create_tween()
			recoil.tween_interval(delay)
			recoil.tween_property(actor, "rotation:x", -.10, .12)
			recoil.tween_property(actor, "rotation:x", 0.0, .35)
		elif ranged:
			var start = actor.position + Vector3(0, 1.15, 0)
			var finish = target.position + Vector3(0, 1.0, 0)
			launch_projectile(start, finish, delay, false)
		else:
			var origin: Vector3 = actor.get_meta("origin")
			if unit_type == "cavalry" and actor.has_meta("horse_animation"):
				var horse_animation: AnimationPlayer = actor.get_meta("horse_animation")
				horse_animation.play("AnimalArmature|Gallop")
				var horse_timer = actor.create_tween()
				horse_timer.tween_interval(.65 + delay)
				horse_timer.tween_callback(horse_animation.play.bind("AnimalArmature|Idle"))
			var direction = (
				Vector3(target.position.x - origin.x, 0, target.position.z - origin.z).normalized()
			)
			var step = minf(
				2.0 if unit_type == "cavalry" else 1.0,
				maxf(.15, origin.distance_to(target.position) - 1.15)
			)
			var motion = actor.create_tween()
			motion.tween_interval(delay)
			(
				motion
				. tween_property(actor, "position", origin + direction * step, .18)
				. set_trans(Tween.TRANS_QUAD)
				. set_ease(Tween.EASE_OUT)
			)
			if rank % 2 == battle_volley % 2:
				motion.tween_callback(
					spawn_impact.bind((origin + target.position) * .5 + Vector3(0, .8, 0), false)
				)
			motion.tween_property(actor, "position", origin, .38)
	# The existing simulation resolves damage in pulses. Keep both sides visible until the volley lands.
	var casualty_data = battle_data.duplicate(true)
	var generation = battle_generation
	var timer = get_tree().create_timer(.85)
	timer.timeout.connect(
		func():
			if mode == "battle" and is_instance_valid(content) and battle_generation == generation:
				battle_sync_casualties(casualty_data)
	)


func face_unit_toward(actor: Node3D, target: Node3D) -> void:
	var direction = target.global_position - actor.global_position
	direction.y = 0
	if direction.length_squared() < .0001:
		return
	# Mini Characters and Mini Forest models use +Z as their visible forward axis.
	actor.rotation.y = atan2(direction.x, direction.z)


func play_battle_sound(kind: String) -> void:
	if not battle_audio.has(kind):
		var sample_rate = 22050
		var duration = .27 if kind == "cannon" else (.16 if kind == "impact" else .12)
		var frames = int(sample_rate * duration)
		var bytes = PackedByteArray()
		bytes.resize(frames * 2)
		var rng = RandomNumberGenerator.new()
		rng.seed = 789 + kind.length() * 43
		for i in range(frames):
			var t = float(i) / sample_rate
			var fade = pow(1.0 - float(i) / frames, 2.0)
			var noise = rng.randf_range(-1, 1)
			var tone = sin(TAU * (70.0 if kind == "cannon" else 950.0) * t)
			var value = (
				(noise * (.8 if kind == "bow" else .5) + tone * (.45 if kind != "bow" else .08))
				* fade
			)
			bytes.encode_s16(i * 2, clampi(int(value * 12000), -32768, 32767))
		var stream = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = sample_rate
		stream.data = bytes
		battle_audio[kind] = stream
	var player = AudioStreamPlayer.new()
	player.stream = battle_audio[kind]
	player.volume_db = -18 if kind == "cannon" else -23
	content.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func effect_material(color: Color) -> StandardMaterial3D:
	var key = color.to_html()
	if battle_fx_materials.has(key):
		return battle_fx_materials[key]
	var result = StandardMaterial3D.new()
	result.albedo_color = color
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.emission_enabled = true
	result.emission = color
	result.emission_energy_multiplier = .65
	battle_fx_materials[key] = result
	return result


func launch_projectile(
	start: Vector3, finish: Vector3, delay: float, cannon: bool, stone: bool = false
) -> void:
	var projectile = Node3D.new()
	projectile.position = start
	projectile.visible = false
	content.add_child(projectile)
	if cannon:
		var ball = MeshInstance3D.new()
		var sphere = SphereMesh.new()
		sphere.radius = .36 if stone else .15
		sphere.height = sphere.radius * 2
		ball.mesh = sphere
		ball.material_override = (
			art.surface("stone", Color("#8b8174")) if stone else material(Color("#34383a"))
		)
		projectile.add_child(ball)
	else:
		var shaft = MeshInstance3D.new()
		var mesh = CylinderMesh.new()
		mesh.top_radius = .025
		mesh.bottom_radius = .025
		mesh.height = 1.1
		shaft.mesh = mesh
		shaft.rotation.x = PI * .5
		shaft.material_override = material(Color("#513a27"))
		projectile.add_child(shaft)
		var tip = MeshInstance3D.new()
		var point = CylinderMesh.new()
		point.top_radius = 0
		point.bottom_radius = .07
		point.height = .2
		tip.mesh = point
		tip.rotation.x = -PI * .5
		tip.position.z = -.6
		tip.material_override = effect_material(Color("#e1d4b1"))
		projectile.add_child(tip)
		var feather = box(projectile, Vector3(0, 0, .45), Vector3(.22, .035, .18), Color("#e4d6ba"))
		feather.material_override = effect_material(Color("#e4d6ba"))
	var travel = .65 if cannon else .58
	var flight = projectile.create_tween()
	flight.tween_interval(delay)
	flight.tween_callback(projectile.show)
	flight.tween_method(
		update_projectile.bind(
			projectile, start, finish, 4.5 if stone else (3.0 if cannon else 2.5)
		),
		0.0,
		1.0,
		travel
	)
	flight.tween_callback(spawn_impact.bind(finish, cannon))
	flight.tween_callback(projectile.queue_free)


func update_projectile(
	t: float, projectile: Node3D, start: Vector3, finish: Vector3, arc: float
) -> void:
	if not is_instance_valid(projectile):
		return
	projectile.position = start.lerp(finish, t) + Vector3(0, sin(PI * t) * arc, 0)
	var velocity = finish - start + Vector3(0, PI * cos(PI * t) * arc, 0)
	if velocity.length_squared() > .001:
		projectile.look_at(projectile.global_position + velocity.normalized(), Vector3.UP)


func spawn_impact(point: Vector3, heavy: bool) -> void:
	if mode != "battle":
		return
	var effect = Node3D.new()
	effect.position = point
	content.add_child(effect)
	var pieces = 9 if heavy else 5
	for i in range(pieces):
		var spark = MeshInstance3D.new()
		var shape = SphereMesh.new()
		shape.radius = .11 if heavy else .055
		shape.height = shape.radius * 2
		spark.mesh = shape
		spark.material_override = effect_material(
			Color("#ffc77d") if i % 2 == 0 else Color("#f5ebc7")
		)
		effect.add_child(spark)
		var angle_value = TAU * float(i) / pieces + battle_volley * .37
		var direction = Vector3(cos(angle_value), .3 + float(i % 3) * .3, sin(angle_value))
		var tween = spark.create_tween().set_parallel(true)
		tween.tween_property(spark, "position", direction * (1.2 if heavy else .65), .35)
		tween.tween_property(spark, "scale", Vector3.ZERO, .35)
	var life = effect.create_tween()
	life.tween_interval(.4)
	life.tween_callback(effect.queue_free)


func naval_volley() -> void:
	for ship in flotilla:
		if not is_instance_valid(ship):
			continue
		var enemy = ship.position.z < 0
		var start = ship.position + Vector3(0, 1.0, 0)
		var finish = Vector3(
			ship.position.x + sin(float(battle_volley)) * 1.0, .4, 7.0 if enemy else -8.0
		)
		spawn_impact(start, true)
		launch_projectile(start, finish, float((int(ship.position.x) + 8) % 3) * .07, true)


func _process(delta: float) -> void:
	time += delta
	if mode == "city":
		animate_town()
	for i in range(flotilla.size()):
		var ship: Node3D = flotilla[i]
		ship.rotation.z = sin(time * 1.3 + i) * .025
		ship.position.y = sin(time * 1.6 + i) * .06


func recolor(root: Node3D, color: Color) -> void:
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material(color)


func batch_static_models(parent: Node3D) -> void:
	var groups: Dictionary = {}
	for node in parent.find_children("*", "MeshInstance3D", true, false):
		var key = (
			str(node.mesh.get_instance_id())
			+ str(node.material_override.get_instance_id() if node.material_override else 0)
		)
		if not groups.has(key):
			groups[key] = {"mesh": node.mesh, "material": node.material_override, "transforms": []}
		groups[key]["transforms"].append(
			parent.global_transform.affine_inverse() * node.global_transform
		)
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	for group in groups.values():
		var instance = MultiMeshInstance3D.new()
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = group["mesh"]
		multi.instance_count = group["transforms"].size()
		for i in range(multi.instance_count):
			multi.set_instance_transform(i, group["transforms"][i])
		instance.multimesh = multi
		instance.material_override = group["material"]
		parent.add_child(instance)


func merge_static_batches() -> void:
	var groups: Dictionary = {}
	var inverse = content.global_transform.affine_inverse()
	for node in content.find_children("*", "MultiMeshInstance3D", true, false):
		var multi: MultiMesh = node.multimesh
		var key = (
			str(multi.mesh.get_instance_id())
			+ ":"
			+ str(node.material_override.get_instance_id() if node.material_override else 0)
		)
		if not groups.has(key):
			groups[key] = {"mesh": multi.mesh, "material": node.material_override, "transforms": []}
		var transform_value = inverse * node.global_transform
		for index in range(multi.instance_count):
			groups[key]["transforms"].append(transform_value * multi.get_instance_transform(index))
		node.get_parent().remove_child(node)
		node.queue_free()
	for group in groups.values():
		var instance = MultiMeshInstance3D.new()
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = group["mesh"]
		multi.instance_count = group["transforms"].size()
		for index in range(multi.instance_count):
			multi.set_instance_transform(index, group["transforms"][index])
		instance.multimesh = multi
		instance.material_override = group["material"]
		content.add_child(instance)


func city_signature(city: Dictionary) -> String:
	var construction: Array = []
	for job in city["jobs"]:
		if job["kind"] == "building":
			construction.append([job["lot"], job["type"]])
	return JSON.stringify(
		[
			city["position"],
			city.get("owner", ""),
			city["lots"],
			city["units"],
			city["fleet"],
			city.get("roads", []),
			city.get("expansion_stage", 0),
			city.get("cleared_trees", []),
			(
				city["jobs"]
				. filter(func(job): return job["kind"] == "clearing")
				. map(func(job): return job["position"])
			),
			construction
		]
	)


func select_building(index: int) -> void:
	selected_lot = index
	if is_instance_valid(selection_marker):
		selection_marker.free()
	if index < 0 or index >= city_data["lots"].size():
		return
	var lot: Dictionary = city_data["lots"][index]
	selection_marker = Node3D.new()
	selection_marker.position = ground(Vector2(lot["position"][0], lot["position"][1]))
	content.add_child(selection_marker)
	selection_ring(
		selection_marker, Land.radius(lot.get("planned_type", lot["type"])), Color("#e8cd8d")
	)


func spawn_townsfolk() -> void:
	var roads: Array = city_data.get("roads", []).filter(func(road): return road.size() >= 2)
	if roads.is_empty():
		return
	for i in range(14):
		var road: Array = roads[i % roads.size()]
		var actor = model(content, "mini-characters/character-male-a.glb", Vector3.ZERO, 1.12)
		var player = actor.find_child("AnimationPlayer", true, false)
		if player and player.has_animation("walk"):
			player.play("walk")
		walkers.append(
			{"node": actor, "road": road, "offset": i * .071, "speed": .015 + (i % 3) * .004}
		)
	# Smoke and pedestrians are cosmetic and leave simulation time unchanged.
	for lot in city_data["lots"]:
		if lot["type"] not in ["housing", "village", "hall"]:
			continue
		var point = Vector2(lot["position"][0], lot["position"][1])
		for i in range(3):
			var puff = MeshInstance3D.new()
			var mesh = SphereMesh.new()
			mesh.radius = .22
			mesh.height = .44
			mesh.radial_segments = 8
			mesh.rings = 4
			puff.mesh = mesh
			var mat = material(Color(.64, .65, .61, .2)).duplicate()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			puff.material_override = mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			content.add_child(puff)
			smoke.append({"node": puff, "origin": ground(point, 5.4), "phase": i / 3.0})


func animate_town() -> void:
	for item in walkers:
		var road: Array = item["road"]
		var progress = fposmod(time * item["speed"] + item["offset"], 2.0)
		var returning = progress > 1.0
		if returning:
			progress = 2 - progress
		var distance_value = progress * (road.size() - 1)
		var segment = mini(road.size() - 2, int(distance_value))
		var a = Vector2(road[segment][0], road[segment][1])
		var b = Vector2(road[segment + 1][0], road[segment + 1][1])
		var direction = (b - a).normalized()
		var lane = direction.orthogonal() * (.35 if returning else -.35)
		var point = a.lerp(b, distance_value - segment) + lane
		item["node"].position = ground(point, .1)
		item["node"].rotation.y = atan2(b.x - a.x, b.y - a.y) + (PI if returning else 0)
	for item in smoke:
		var phase = fposmod(time * .16 + item["phase"], 1.0)
		item["node"].position = item["origin"] + Vector3(phase * .8, phase * 3, phase * .4)
		item["node"].scale = Vector3.ONE * (.5 + phase * 2.5)
		item["node"].material_override.albedo_color.a = (1 - phase) * .17
