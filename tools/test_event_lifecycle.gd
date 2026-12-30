extends SceneTree
const Controller = preload("res://scripts/game_controller.gd")
var failures: Array[String] = []
var game: Node3D
func _initialize() -> void:
    call_deferred("run_checks")
func check(condition: bool, detail: String) -> void:
    if not condition:
        failures.append(detail)
func settle() -> void:
    await process_frame
    await process_frame
func run_checks() -> void:
    game = Controller.new()
    root.add_child(game)
    game.set_process(false)
    await settle()
    var sim = game.sim
    sim.state = sim.initial_state()
    sim.active_save_slot = 0
    sim.state["event_queue"] = []
    game.show_world()
    for day in [7, 14, 21, 28]:
        sim.state["day"] = day
        sim.trigger_weekly_event()
    var queued = sim.state["event_queue"].size()
    check(queued >= 4, "Weekly events must be generated")
    var resources = sim.state["resources"].duplicate(true)
    var first: Dictionary = sim.state["event_queue"][0]
    check(not sim.resolve_event(first["id"], "invalid").is_empty(), "Invalid event choice must be rejected")
    check(sim.state["resources"] == resources, "Invalid choice must leave resources unchanged")
    game.show_next_event()
    var old_window = game.event_window
    var clock_before = sim.state["clock"]
    game._process(120.0)
    check(sim.state["clock"] == clock_before, "Event dialog must pause simulation")
    game.close_event_window()
    check(sim.state["event_queue"].size() == queued, "Close button must not choose a result")
    sim.state["resources"]["food"] = 0
    game.resolve_event_choice(first["id"], "relief")
    check(game.event_window == old_window and old_window.visible, "Insufficient resources must retain event")
    check(not game.event_error_label.text.is_empty(), "Failure must be shown inside event dialog")
    var revision = sim.revision
    game.resolve_event_choice(first["id"], "ration")
    check(game.event_window == null, "Resolved event must clear active window")
    check(sim.revision > revision, "Resolved event must notify interface")
    await settle()
    check(not is_instance_valid(old_window), "Resolved event window must be freed")
    while not sim.state["event_queue"].is_empty():
        game.show_next_event()
        var event: Dictionary = sim.state["event_queue"][0]
        game.resolve_event_choice(event["id"], event["choices"][-1]["id"])
        await settle()
    var window_count = game.root_ui.get_child_count()
    for index in range(15):
        sim.queue_event({"id":"repeat_%d" % index, "type":"harvest", "title":"Test", "detail":"", "choices":[{"id":"store", "name":"Store", "detail":"+160"}]})
        game.show_next_event()
        game.resolve_event_choice("repeat_%d" % index, "store")
        await settle()
    check(game.root_ui.get_child_count() == window_count, "Repeated events must not accumulate root windows")
    sim.queue_event({"id":"persist", "type":"trade", "title":"Test", "detail":"", "choices":[{"id":"welcome", "name":"Accept", "detail":""}]})
    check(sim.save_slot(8), "Test save should succeed")
    var gold = int(sim.state["resources"]["gold"])
    check(sim.resolve_event("persist", "welcome").is_empty(), "Trade event must resolve")
    check(sim.load_slot(8), "Resolved event must remain loadable")
    check(sim.state["event_queue"].is_empty(), "Resolved events must not reappear after loading")
    check(int(sim.state["resources"]["gold"]) == gold + 110, "Event reward must persist exactly once")
    check(not sim.resolve_event("persist", "welcome").is_empty(), "Repeated event resolution must be rejected")
    sim.delete_slot(8)
    sim.active_save_slot = 0
    # Check actual invasion creation, supply accounting, battle progression and completion.
    sim.state = sim.initial_state()
    sim.state["day"] = 14
    # Guarantee a credible invasion under the new strength/personality decision rules.
    for city in sim.state["cities"]:
        if city["owner"] != "player":
            sim.add_unit(city["units"], "shield", 1, 24)
    sim.ai_war_tick()
    var invaders: Array = sim.state["orders"].filter(func(order): return order.get("ai_enemy", false))
    check(not invaders.is_empty(), "An invasion must be created at a reachable land border")
    if not invaders.is_empty():
        var order: Dictionary = invaders[0]
        check(order["points"].size() >= 2, "Enemy route must be visible")
        check(sim.owned(int(order["target"])), "Invasion must target player territory")
        var food = sim.state["resources"]["food"]
        sim.consume_field_rations()
        check(sim.state["resources"]["food"] == food, "Enemy troops must not consume player food")
        sim.arrive(order)
        var battle: Dictionary = sim.state["battles"][-1]
        check(battle.get("ai_enemy", false), "Invasion must create a defensive battle")
        game.open_battle(battle)
        for index in range(1000):
            sim.battle_tick(battle, 2.0)
            if battle["over"]:
                break
        check(battle["over"], "Defensive battle must reach an ending")
        check(order["status"] == "done", "Resolved invasion must clear active order")
        game.show_battle_result(battle)
        var before = sim.state["clock"]
        game._process(120.0)
        check(sim.state["clock"] == before, "Battle result must pause simulation")
        game.show_world()
        check(game.battle_result_overlay == null, "Return to map must clear result overlay")
    var normalized = sim.state.duplicate(true)
    normalized["event_queue"] = [null, {"id":"broken", "type":"unknown", "choices":[] }]
    normalized = sim.normalize_state(normalized, sim.initial_state())
    check(normalized["event_queue"].is_empty(), "Malformed saved events must not block progress")
    game.queue_free()
    await settle()
    if failures.is_empty():
        print("Event lifecycle, modal pause, persistence, invasion supply and combat completion passed.")
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        quit(1)
