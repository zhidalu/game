extends SceneTree

const Simulation = preload("res://scripts/kingdom_sim.gd")
const Court = preload("res://scripts/court_system.gd")
var failures: Array[String] = []


func _initialize() -> void:
	var sim = Simulation.new()
	sim.state = sim.initial_state()
	sim.active_save_slot = 0
	var city_id = int(Simulation.WORLD["start"])
	var other_city = int(Simulation.WORLD["home_port"])
	var nation = str(Simulation.WORLD["factions"][1]["id"])
	sim.state["resources"] = {"gold": 20000, "food": 20000, "wood": 20000, "iron": 20000}
	check(sim.state["court"]["officials"].size() == 12, "Initial court must have twelve unique officials")
	var legacy: Dictionary = sim.state.duplicate(true)
	legacy.erase("court")
	var migrated = sim.normalize_state(JSON.parse_string(JSON.stringify(legacy)), sim.initial_state())
	check(migrated.has("court") and migrated["cities"][city_id]["population"] == legacy["cities"][city_id]["population"], "Legacy migration must preserve city data")
	check(Court.act(sim, "appoint", {"id": 0, "city": city_id}).is_empty(), "Appoint governor")
	check(Court.assignment(sim, 0).ends_with("太守"), "Governor assignment visible")
	var governed_income = sim.city_income(city_id)
	check(Court.act(sim, "appoint", {"id": 0, "post": "finance"}).is_empty(), "Move governor to central post")
	check(int(Court.config(sim, city_id)["governor"]) == -1, "One official cannot occupy two posts")
	check(Court.act(sim, "appoint", {"id": 1, "city": city_id}).is_empty(), "Appoint replacement governor")
	check(governed_income["gold"] > 0 and Court.speed(sim, city_id) > 1, "Governor has real economic and construction effects")
	check(Court.act(sim, "appoint", {"id": 2, "city": city_id, "general": true}).is_empty(), "Appoint official as commander")
	check(int(sim.state["cities"][city_id]["general"]["official"]) == 2, "Commander attached to garrison")
	check(Court.act(sim, "appoint", {"id": 2, "post": "marshal"}).is_empty(), "Transfer commander to marshal")
	check(sim.state["cities"][city_id]["general"].is_empty(), "Commander removed after transfer")
	check(Court.army_bonus(sim) > 1, "Marshal improves military strength")
	check(Court.act(sim, "hire", {"id": 5}).is_empty(), "Recruit candidate")
	var gold = int(sim.state["resources"]["gold"])
	check(not Court.act(sim, "hire", {"id": 5}).is_empty() and sim.state["resources"]["gold"] == gold, "Double recruitment cannot spend money")
	var config = Court.config(sim, city_id)
	check(Court.act(sim, "delegate", {"city": city_id, "strategy": "agriculture", "daily_budget": 500, "reserve_food": 120, "tax_limit": 15}).is_empty(), "Set city delegation")
	check(Court.config(sim, other_city)["strategy"] == "manual", "Delegation cannot leak to another city")
	sim.state["tax"]["rate"] = 30
	var capped = sim.city_income(city_id)
	config["tax_limit"] = 30
	check(int(sim.city_income(city_id)["tax"]) > int(capped["tax"]), "Local tax cap affects actual income")
	sim.state["cities"][city_id]["jobs"] = []
	Court.automate(sim, city_id)
	check(int(config["spent"]) <= 500, "Delegated spending respects budget")
	check(not sim.state["cities"][city_id]["jobs"].is_empty(), "Delegation schedules a real construction job")
	var job_count = sim.state["cities"][city_id]["jobs"].size()
	Court.automate(sim, city_id)
	check(sim.state["cities"][city_id]["jobs"].size() == job_count, "Delegation avoids duplicate work")
	sim.tick(120)
	check(not sim.state["court"]["reports"].any(func(r): return r["title"] == "委任执行" and r["status"] == "施工中"), "Completed delegated job clears pending report status")
	config["strategy"] = "manual"
	sim.state["event_queue"] = []
	check(Court.act(sim, "waterworks", {"city": city_id}).is_empty(), "Start waterworks")
	check(not Court.act(sim, "waterworks", {"city": city_id}).is_empty(), "Waterworks cannot be queued twice")
	check(Court.act(sim, "reform", {"id": "irrigation"}).is_empty(), "Start reform")
	for index in range(9):
		sim.state["day"] += 1
		Court.daily(sim)
	check(int(config["waterworks"]) == 1, "Waterworks finishes")
	check("irrigation" in sim.state["court"]["reforms"] and sim.state["court"]["reform"].is_empty(), "Reform finishes and clears active state")
	check(not sim.state["court"]["reports"].any(func(r): return r["title"] in ["改革启动", "水利工程开工"] and r["status"] == "执行中"), "Project reports transition to completed")
	sim.state["event_queue"] = []
	var event = {"id": "test_flood", "type": "flood", "city": city_id, "title": "Test flood", "detail": "", "choices": [{"id": "reinforce", "name": "Reinforce", "detail": ""}, {"id": "wait", "name": "Wait", "detail": ""}]}
	sim.queue_event(event)
	gold = int(sim.state["resources"]["gold"])
	check(sim.resolve_event("test_flood", "reinforce").is_empty(), "Flood decision accepted")
	check(sim.state["resources"]["gold"] == gold - 80, "Flood decision consumes actual resources")
	check(not sim.resolve_event("test_flood", "reinforce").is_empty(), "Resolved flood cannot execute again")
	var population = int(sim.state["cities"][city_id]["population"])
	for index in range(4):
		sim.state["day"] += 1
		Court.daily(sim)
	check(sim.state["cities"][city_id]["population"] == population, "Prepared flood protection prevents population loss")
	check(not sim.state["court"]["projects"].any(func(p): return p["kind"] == "flood"), "Flood project terminates")
	sim.state["orders"] = []
	sim.state["diplomacy"][nation] = 100
	check(Court.act(sim, "treaty", {"nation": nation, "kind": "truce"}).is_empty(), "Sign truce")
	check(Court.protected_nation(sim, nation), "Truce protects both countries")
	gold = int(sim.state["resources"]["gold"])
	check(not Court.act(sim, "treaty", {"nation": nation, "kind": "truce"}).is_empty() and gold == sim.state["resources"]["gold"], "Duplicate treaty rejected without cost")
	check(Court.act(sim, "treaty", {"nation": nation, "kind": "defense"}).is_empty(), "Sign defense pact")
	var units = sim.unit_count(sim.state["cities"][city_id]["units"])
	Court.support_defense(sim, city_id, "different_enemy")
	check(sim.unit_count(sim.state["cities"][city_id]["units"]) == units + 2, "Defense partner provides real troops")
	sim.state["day"] += 61
	Court.advance_diplomacy(sim)
	check(not Court.protected_nation(sim, nation), "Treaties expire")
	var old_name = sim.state["court"]["ruler"]["name"]
	check(Court.act(sim, "ruler", {"id": "study"}).is_empty(), "Ruler activity works")
	check(not Court.act(sim, "ruler", {"id": "study"}).is_empty(), "Ruler activity cooldown enforced")
	var city_owner = sim.state["cities"][city_id]["owner"]
	check(Court.act(sim, "abdicate").is_empty(), "Adult heir can inherit")
	check(sim.state["court"]["ruler"]["name"] != old_name and sim.state["court"]["ruler"]["generation"] == 2, "Succession creates next ruler")
	check(sim.state["cities"][city_id]["owner"] == city_owner and "irrigation" in sim.state["court"]["reforms"], "Succession preserves realm and reforms")
	var roundtrip = sim.normalize_state(JSON.parse_string(JSON.stringify(sim.state)), sim.initial_state())
	check(roundtrip["court"]["ruler"]["generation"] == 2 and int(roundtrip["court"]["assignments"][str(city_id)]["waterworks"]) == 1, "Court survives JSON save/load")
	check(sim.save_slot(8) and sim.load_slot(8), "Court integrates with actual save slots")
	check(sim.state["court"]["ruler"]["generation"] == 2, "Slot restores ruler")
	sim.delete_slot(8)
	if failures.is_empty():
		print("Court appointments, delegation, reforms, event chains, treaties, succession and save migration passed.")
		quit()
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func check(value: bool, detail: String) -> void:
	if not value:
		failures.append(detail)
