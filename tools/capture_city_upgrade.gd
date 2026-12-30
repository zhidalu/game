extends SceneTree
const Sim = preload("res://scripts/kingdom_sim.gd")
const Settlement = preload("res://scripts/settlement_scene.gd")
func _initialize():
 run.call_deferred()
func run():
 root.size = Vector2i(1440,900)
 var scene = Settlement.new()
 root.add_child(scene)
 var sim = Sim.new()
 sim.state = sim.initial_state()
 for i in range(sim.state["cities"].size()):
  var city = sim.state["cities"][i]
  if city["owner"] == "faction_10" and city["type"] == "capital":
   var before = Time.get_ticks_msec()
   scene.city(city)
   scene.distance = 115
   scene.pitch = .75
   scene.update_camera()
   print("CITY_RENDER_MS ",Time.get_ticks_msec()-before," LOTS ",city["lots"].size(), " POP ",city["population"])
   for frame in range(30): await process_frame
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../../city-upgrade/empire-city.png"))
   break
 quit()
