extends RefCounted

var scene: Node3D
var surfaces: Dictionary = {}
var foliage_surfaces: Dictionary = {}
var foliage_meshes: Dictionary = {}


func _init(host: Node3D) -> void:
	scene = host


func surface(kind: String, color: Color) -> Material:
	var key = kind + color.to_html()
	if surfaces.has(key):
		return surfaces[key]
	var value = ShaderMaterial.new()
	value.shader = load("res://scripts/building_surface.gdshader")
	value.set_shader_parameter("tint", color)
	value.set_shader_parameter(
		"surface_texture",
		load(
			(
				"res://assets/terrain/"
				+ (
					{
						"stone": "brick",
						"roof": "roof",
						"earth": "soil",
						"plaster": "plaster",
						"paving": "paving"
					}
					. get(kind, "brick")
				)
				+ ".jpg"
			)
		)
	)
	value.set_shader_parameter("texture_scale", 1.3 if kind == "roof" else .75)
	surfaces[key] = value
	return value


func solid(
	parent: Node3D, point: Vector3, size: Vector3, kind: String, color: Color
) -> MeshInstance3D:
	var mesh = scene.box(parent, point, size, color)
	mesh.material_override = surface(kind, color)
	return mesh


func house(
	parent: Node3D, point: Vector3, level: int = 1, size_value: float = 1.7, variant: int = 0
) -> Node3D:
	var style = scene.civilization_index()
	if style == 0:
		var tall = level >= 2 or variant % 4 == 0
		var path = "kaykit-medieval/building_home_B_blue.gltf" if tall else "kaykit-medieval/building_home_A_blue.gltf"
		return scene.model(parent, path, local_ground(parent, point), size_value * 2.75 / (.875 if tall else .792))
	var home = Node3D.new()
	home.name = "CivilizationHouse%d" % style
	home.position = local_ground(parent, point)
	parent.add_child(home)
	var width = size_value * 2.5
	var floors = 2 if level >= 2 else 1
	var wall_color = [Color.WHITE, Color("#d4c5a0"), Color("#c3d4cf"), Color("#d7b577")][style]
	for floor_index in range(floors):
		var y = floor_index * 1.55
		solid(home, Vector3(0, y + .77, 0), Vector3(width, 1.55, width * .85), "plaster", wall_color)
		for side in [-1.0, 1.0]:
			for offset in [-.28, .28]:
				solid(home, Vector3(offset * width, y + .95, side * width * .43), Vector3(.36, .54, .09), "wood", Color("#454c4c"))
		if style == 1:
			for side in [-1.0, 1.0]:
				solid(home, Vector3(side * width * .46, y + .77, 0), Vector3(.13, 1.6, width * .9), "wood", Color("#655343"))
	var roof_y = floors * 1.55
	if style == 3:
		solid(home, Vector3(0, roof_y, 0), Vector3(width * 1.08, .18, width * .94), "stone", wall_color)
		for side in [-1.0, 1.0]:
			solid(home, Vector3(side * width * .51, roof_y + .22, 0), Vector3(.14, .45, width * .94), "plaster", wall_color)
			solid(home, Vector3(0, roof_y + .22, side * width * .44), Vector3(width, .45, .14), "plaster", wall_color)
	else:
		var roof_path = "fantasy-town-kit/roof-high-gable.glb" if style == 1 else "fantasy-town-kit/roof-gable.glb"
		var roof = scene.model(home, roof_path, Vector3(0, roof_y, 0), width)
		for mesh in roof.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = surface("roof", Color("#9e6546") if style == 1 else Color("#4c7f87"))
	if style == 2:
		var awning = scene.model(home, "fantasy-town-kit/overhang.glb", Vector3(0, 1.35, width * .57), width * .7)
		awning.rotation.y = PI * .5
	solid(home, Vector3(0, .56, width * .44), Vector3(.5, 1.12, .12), "wood", Color("#64503b"))
	return home


func fence(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var steps = maxi(1, ceili(a.distance_to(b) / 1.6))
	for i in range(steps):
		var point = a.lerp(b, (float(i) + .5) / steps)
		var model = scene.model(
			parent, "fantasy-town-kit/fence.glb", point, 1, atan2(b.x - a.x, b.z - a.z) + PI * .5
		)
		model.scale = Vector3(1.0, 1.0, a.distance_to(b) / steps)


func yard(parent: Node3D, radius_value: float) -> void:
	fence(parent, Vector3(-radius_value, 0, -radius_value), Vector3(radius_value, 0, -radius_value))
	fence(parent, Vector3(-radius_value, 0, -radius_value), Vector3(-radius_value, 0, radius_value))
	for i in range(3):
		solid(
			parent,
			Vector3(radius_value - .6, .06, -radius_value + .8 + i * .55),
			Vector3(.8, .12, .32),
			"earth",
			Color("#70614b")
		)
		for j in range(3):
			scene.box(
				parent,
				Vector3(radius_value - .85 + j * .23, .18, -radius_value + .8 + i * .55),
				Vector3(.14, .25, .15),
				Color("#68724c")
			)


func district_description(type: String, level: int) -> String:
	match type:
		"housing":
			return "%d 栋住宅、公共水井与内部巷道，升级增加住宅密度。" % (2 + level * 2)
		"village":
			return "%d 户农舍、菜圃与村中水井，升级扩充村落。" % (3 + level)
		"market":
			return "商铺、货栈和 %d 个摊位，设有装卸通道。" % (3 + level)
		"barracks":
			return "两翼营房、军械库与操练场，升级扩充训练设施。"
		"farm":
			return "成片耕地、农舍与运输小路，二级增建风车。"
		"shipyard":
			return "港务房、仓库与装卸场，沿岸连接栈桥和泊位。"
	return "整组设施统一建设与升级，三级完成全部扩建。"


func district_house(
	parent: Node3D,
	point: Vector3,
	level: int,
	size_value: float,
	variant: int,
	rotation_value: float = 0.0
) -> Node3D:
	var home = house(parent, point, level, size_value, variant)
	home.rotation.y = rotation_value
	home.scale.y = home.scale.x
	return home


func local_ground(parent: Node3D, point: Vector3) -> Vector3:
	if scene.mode != "city" or scene.city_data.is_empty():
		return point
	var world_point = parent.to_global(point)
	return parent.to_local(scene.ground(Vector2(world_point.x, world_point.z)))


func district_lane(parent: Node3D, a: Vector3, b: Vector3, width: float = 1.2) -> void:
	var geometry = SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side = Vector3(-(b - a).z, 0, (b - a).x).normalized() * width * .5
	var steps = maxi(1, ceili(a.distance_to(b)))
	for step in range(steps):
		var start = a.lerp(b, float(step) / steps)
		var finish = a.lerp(b, float(step + 1) / steps)
		var points = [start - side, start + side, finish - side, finish + side]
		for index in [0, 1, 2, 1, 3, 2]:
			var point = local_ground(parent, points[index]) + Vector3(0, .045, 0)
			geometry.set_normal(Vector3.UP)
			geometry.set_uv(Vector2(point.x, point.z) * .6)
			geometry.add_vertex(point)
	var mesh = MeshInstance3D.new()
	mesh.mesh = geometry.commit()
	mesh.material_override = surface("paving", Color("#9c947e"))
	parent.add_child(mesh)


func residential_district(root: Node3D, level: int, rural: bool, variant: int) -> void:
	var count = 3 + level if rural else 2 + level * 2
	var ring_radius = 5.0 if rural else 3.9
	for i in range(count):
		var angle = TAU * i / count + .35
		var point = Vector3(sin(angle), 0, cos(angle)) * ring_radius
		district_house(root, point, level, .85 if rural else .72, variant + i, angle + PI)
		district_lane(root, point * .7, point * .22, .85)
		if rural:
			solid(
				root,
				point * .73 + Vector3(.3, .08, 0),
				Vector3(.6, .16, .8),
				"earth",
				Color("#686e46")
			)
	scene.model(
		root,
		"kaykit-medieval/building_well_blue.gltf",
		local_ground(root, Vector3.ZERO),
		1.5 if rural else 1.4
	)
	for side in [-1.0, 1.0]:
		var garden = local_ground(root, Vector3(side * 1.5, 0, -.65))
		solid(root, garden + Vector3(0, .08, 0), Vector3(.7, .16, 1.2), "stone", Color("#797e64"))
		scene.model(root, "nature-kit/flower_purpleA.glb", garden + Vector3(0, .14, 0), .6)
	district_lane(root, Vector3(0, 0, 1), Vector3(0, 0, 6.2 if rural else 5.1))
	if level >= 2:
		scene.model(root, "fantasy-town-kit/cart.glb", Vector3(1.5, 0, .2), .85)
	if level >= 3:
		scene.model(root, "fantasy-town-kit/stall-green.glb", Vector3(-1.4, 0, .2), 1.0)


func build_lot(root: Node3D, lot: Dictionary) -> void:
	var level = int(lot["level"])
	var type: String = lot["type"]
	var variant = absi(int(root.position.x * 3 + root.position.z * 7))
	match type:
		"housing":
			residential_district(root, level, false, variant)
		"village":
			residential_district(root, level, true, variant)
		"hall":
			scene.model(
				root, "kaykit-medieval/building_castle_blue.gltf", local_ground(root, Vector3(0, 0, -.6)), 1.9 + level * .16
			)
			district_lane(root, Vector3(0, 0, 1), Vector3(0, 0, 4), 2.2)
			for side in [-1, 1]:
				scene.model(root, "castle-kit/flag.glb", local_ground(root, Vector3(side * 2.9, 0, 2.5)), 1.4)
		"market":
			scene.model(
				root,
				"kaykit-medieval/building_market_blue.gltf",
				local_ground(root, Vector3(0, 0, -1.1)),
				2.4 + level * .1
			)
			district_lane(root, Vector3(0, 0, 0), Vector3(0, 0, 5), 1.6)
			for i in range(level + 1):
				var side = -1.0 if i % 2 == 0 else 1.0
				scene.model(
					root,
					"fantasy-town-kit/stall-green.glb",
					local_ground(root, Vector3(side * 3.4, 0, 1.5 + floori(i / 2.0) * 1.7)),
					1.1
				)
			scene.model(
				root, "fantasy-town-kit/cart.glb", local_ground(root, Vector3(2.8, 0, 3.2)), 1.0
			)
		"barracks":
			scene.model(
				root,
				"kaykit-medieval/building_barracks_blue.gltf",
				local_ground(root, Vector3(0, 0, -1.7)),
				2.9
			)
			district_lane(root, Vector3(0, 0, 0), Vector3(0, 0, 4.8), 2.0)
			for i in range(2 + level):
				var x = -2.0 + i * 1.0
				scene.model(root, "mini-characters/shield-round.glb", Vector3(x, .9, 2.6), 1.1)
				scene.model(root, "mini-characters/weapon-spear.glb", Vector3(x, 0, 2.8), 1.5)
			fence(root, Vector3(-4.2, 0, 3.8), Vector3(-1.0, 0, 3.8))
			fence(root, Vector3(1.0, 0, 3.8), Vector3(4.2, 0, 3.8))
			scene.model(root, "castle-kit/flag.glb", Vector3(4, 0, 2.2), 1.6)
		"farm":
			district_house(root, Vector3(-3, 0, -2.4), 1, 1.1, 1)
			for field in range(2):
				for row in range(6):
					var z = -3.8 + row * 1.4
					var x = 1.0 + field * 2.4
					solid(
						root, Vector3(x, .035, z), Vector3(2.0, .07, .9), "earth", Color("#716044")
					)
					for col in range(5):
						var stalk = scene.box(
							root,
							Vector3(x - .75 + col * .36, .22 + level * .06, z),
							Vector3(.12, .4 + level * .12, .18),
							Color("#9f9b55")
						)
						stalk.rotation.z = sin(row + col) * .1
			district_lane(root, Vector3(-.8, 0, -4), Vector3(-.8, 0, 4.8), .8)
			scene.model(root, "fantasy-town-kit/cart.glb", Vector3(-3, 0, 1.0), 1.0)
			if level >= 2:
				scene.model(
					root, "fantasy-town-kit/windmill.glb", Vector3(-3.2, 0, 3.0), .85 + level * .08
				)
			fence(root, Vector3(-4.3, 0, 4.7), Vector3(3.8, 0, 4.7))
		"lumber", "mine":
			var path = (
				"kaykit-medieval/building_lumbermill_blue.gltf"
				if type == "lumber"
				else "kaykit-medieval/building_mine_blue.gltf"
			)
			scene.model(root, path, Vector3.ZERO, 2.7)
			scene.model(root, "fantasy-town-kit/cart.glb", Vector3(1.6, 0, 2.2), 1.2)
		"shipyard":
			district_house(root, Vector3(-2.5, 0, -1.7), level, 1.15, 1)
			district_house(root, Vector3(2.5, 0, -1.7), level, 1.05, 2)
			district_lane(root, Vector3(0, 0, -3.4), Vector3(0, 0, 4.8), 2.2)
			for i in range(5 + level * 2):
				var side = -1.0 if i % 2 == 0 else 1.0
				scene.model(
					root,
					"pirate-kit/barrel.glb",
					Vector3(side * (2.0 + (i % 3) * .5), 0, .8 + floori(i / 3.0) * .8),
					.42
				)
			scene.model(root, "fantasy-town-kit/cart.glb", Vector3(3.2, 0, 2.8), .9)
		"walls":
			scene.tower(root, Vector3(-1.7, 0, 0), level, 1.3)
			scene.tower(root, Vector3(1.7, 0, 0), level, 1.3)
			house(root, Vector3(0, 0, 1.4), 1, 1.1, 2)
		"chapel", "tavern", "smithy", "windmill", "watermill", "archery", "watchtower", "granary":
			special_district(root, type, level)


func special_district(root: Node3D, type: String, level: int) -> void:
	var models = {
		"chapel": ["church", 3.5], "tavern": ["tavern", 3.2],
		"smithy": ["blacksmith", 3.4], "windmill": ["windmill", 3.3],
		"watermill": ["watermill", 3.6], "archery": ["archeryrange", 3.7],
		"watchtower": ["tower_catapult" if level >= 3 else ("tower_B" if level == 2 else "tower_A"), 2.9],
		"granary": ["home_B", 3.3]
	}
	var definition = models[type]
	scene.model(root, "kaykit-medieval/building_%s_blue.gltf" % definition[0], local_ground(root, Vector3(0, 0, -1)), float(definition[1]) * (1.0 + (level - 1) * .045))
	district_lane(root, Vector3(0, 0, 0), Vector3(0, 0, 4), 1.5)
	match type:
		"chapel":
			for side in [-1, 1]:
				scene.model(root, "nature-kit/flower_purpleA.glb", local_ground(root, Vector3(side * 2.5, 0, 2)), 1.1)
		"tavern":
			scene.model(root, "fantasy-town-kit/stall-green.glb", local_ground(root, Vector3(-2.7, 0, 2.2)), 1.15)
			scene.model(root, "fantasy-town-kit/cart.glb", local_ground(root, Vector3(2.8, 0, 1.8)), 1.0)
		"smithy", "granary", "watermill", "windmill":
			for i in range(3 + level):
				var point = Vector3(-2.4 + (i % 3) * .85, 0, 2.1 + (i / 3) * .85)
				scene.model(root, "pirate-kit/barrel.glb", local_ground(root, point), .5)
			scene.model(root, "fantasy-town-kit/cart.glb", local_ground(root, Vector3(2.6, 0, 2)), 1.0)
		"archery":
			fence(root, Vector3(-4, 0, 3.6), Vector3(-1, 0, 3.6))
			fence(root, Vector3(1, 0, 3.6), Vector3(4, 0, 3.6))
		"watchtower":
			scene.model(root, "castle-kit/flag.glb", local_ground(root, Vector3(2.2, 0, 1)), 1.7)
	if level >= 2 and type in ["tavern", "smithy", "granary"]:
		district_house(root, Vector3(2.5, 0, -1.8), 1, .5, 1, PI * .5)


func foliage(parent: Node3D) -> void:
	for mesh in parent.find_children("*", "MeshInstance3D", true, false):
		var original_mesh: Mesh = mesh.mesh
		if not foliage_meshes.has(original_mesh):
			var dressed_mesh = original_mesh.duplicate()
			for index in range(original_mesh.get_surface_count()):
				var original = original_mesh.surface_get_material(index)
				if not foliage_surfaces.has(original):
					var value = ShaderMaterial.new()
					value.shader = load("res://scripts/foliage.gdshader")
					if original is StandardMaterial3D:
						value.set_shader_parameter("use_palette", original.albedo_texture != null)
						var color = original.albedo_color
						var material_name = original.resource_name.to_lower()
						if (
							"wood" in material_name
							or "bark" in material_name
							or "dirt" in material_name
						):
							color = Color("#66513b")
						elif "leaf" in material_name or "grass" in material_name:
							color = Color("#466936")
						value.set_shader_parameter("base_color", color)
						if original.albedo_texture:
							value.set_shader_parameter("palette", original.albedo_texture)
					foliage_surfaces[original] = value
				dressed_mesh.surface_set_material(index, foliage_surfaces[original])
			foliage_meshes[original_mesh] = dressed_mesh
		mesh.mesh = foliage_meshes[original_mesh]
		mesh.material_override = null
