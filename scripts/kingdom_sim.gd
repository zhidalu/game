extends RefCounted

const Development = preload("res://scripts/city_development.gd")
const Court = preload("res://scripts/court_system.gd")
const Land = preload("res://scripts/settlement_land.gd")
const WORLD = preload("res://scripts/world_data.gd").DATA
const SAVE_PATH = "user://archipelago_v9.json"
const LEGACY_SAVE_PATH = "user://archipelago_v7.json"
const OLDER_SAVE_PATH = "user://archipelago_v3.json"
const SAVE_SLOT_COUNT = 8
const DAY_SECONDS = 60.0
const OBJECTIVES = [
	{"id": "settle", "name": "稳固根基", "detail": "建设 2 个生产建筑", "target": 2, "reward": 180},
	{"id": "population", "name": "人口汇聚", "detail": "王国人口达到 6000", "target": 6000, "reward": 260},
	{"id": "frontier", "name": "边境推进", "detail": "控制 5 座城池", "target": 5, "reward": 420},
	{"id": "fleet", "name": "海上航线", "detail": "拥有 2 艘战船", "target": 2, "reward": 320}
]
const NATION_TRAITS = ["农耕传统", "林业传统", "矿业传统", "海商传统", "军团传统"]
const POLICIES = {
	"development": {"name": "开垦令", "detail": "每日额外获得木材和粮食，建设速度更快"},
	"military": {"name": "军备令", "detail": "军队战力提高，驻军粮草消耗增加"},
	"trade": {"name": "商贸令", "detail": "商路和关税收入提高，居民税收略降"},
	"relief": {"name": "赈济令", "detail": "每日人口额外增长5、民心恢复1，国库支出8金"},
	"settlement": {"name": "移民开垦令", "detail": "每日人口额外增长8，每座城消耗4粮、国库支出12金"},
	"garrison": {"name": "军屯令", "detail": "驻军每日粮耗减少30%，每城金币收入减少5"}
}
const GENERAL_TEMPLATES = [
	{"name": "艾文·石盾", "trait": "坚守", "bonus": "防守时减少损失"},
	{"name": "塞拉·长弓", "trait": "远射", "bonus": "弓箭手伤害提高"},
	{"name": "德里克·疾风", "trait": "突袭", "bonus": "骑兵冲锋更强"}
]
const BUILDINGS = {
	"chapel": Development.BUILDINGS["chapel"],
	"tavern": Development.BUILDINGS["tavern"],
	"smithy": Development.BUILDINGS["smithy"],
	"windmill": Development.BUILDINGS["windmill"],
	"watermill": Development.BUILDINGS["watermill"],
	"archery": Development.BUILDINGS["archery"],
	"watchtower": Development.BUILDINGS["watchtower"],
	"granary": Development.BUILDINGS["granary"],
	"hall":
	{"name": "议政厅", "gold": 90, "wood": 55, "iron": 18, "seconds": 28.0, "role": "提高税收与建设上限"},
	"housing":
	{"name": "居民区", "gold": 38, "wood": 32, "iron": 0, "seconds": 16.0, "role": "增加 400 人口容量"},
	"farm":
	{"name": "农田区", "gold": 30, "wood": 25, "iron": 0, "seconds": 16.0, "role": "每日增加 16 粮食"},
	"market":
	{"name": "市集", "gold": 50, "wood": 28, "iron": 4, "seconds": 20.0, "role": "每日增加 14 金币"},
	"lumber":
	{"name": "伐木场", "gold": 35, "wood": 15, "iron": 5, "seconds": 17.0, "role": "每日增加 14 木材"},
	"mine":
	{"name": "矿场", "gold": 48, "wood": 22, "iron": 0, "seconds": 22.0, "role": "每日增加 10 铁矿"},
	"barracks":
	{"name": "军营区", "gold": 60, "wood": 36, "iron": 12, "seconds": 24.0, "role": "提供征兵，2级开放骑兵和投石车，3级开放王家卫士"},
	"walls":
	{"name": "城防营", "gold": 70, "wood": 28, "iron": 25, "seconds": 26.0, "role": "每级增加 15% 守军防御"},
	"village":
	{
		"name": "村庄",
		"gold": 75,
		"wood": 65,
		"iron": 5,
		"seconds": 26.0,
		"role": "新增 600 人口容量，每日产出 8 金币和 10 粮食"
	},
	"shipyard":
	{
		"name": "港口区",
		"gold": 90,
		"wood": 70,
		"iron": 20,
		"seconds": 30.0,
		"role": "海岸或通航河岸专用，建造运输船和战船"
	}
}
const UNITS = {
	"militia":
	{
		"name": "民兵",
		"power": 14,
		"gold": 18,
		"food": 6,
		"iron": 0,
		"tier": 1,
		"model": "mini-characters/character-soldier.glb",
		"weapon": "weapon-spear",
		"role": "长枪步兵"
	},
	"shield":
	{
		"name": "盾剑兵",
		"power": 23,
		"gold": 30,
		"food": 8,
		"iron": 5,
		"tier": 1,
		"model": "mini-characters/character-knight.glb",
		"weapon": "weapon-sword",
		"role": "近战前排"
	},
	"archer":
	{
		"name": "弓箭手",
		"power": 21,
		"gold": 28,
		"food": 7,
		"iron": 3,
		"tier": 1,
		"model": "mini-forest/character-archer.glb",
		"weapon": "weapon-bow",
		"role": "远程射击"
	},
	"raider":
	{
		"name": "重矛兵",
		"power": 29,
		"gold": 40,
		"food": 8,
		"iron": 8,
		"tier": 2,
		"model": "mini-characters/character-raider.glb",
		"weapon": "weapon-spear",
		"role": "反冲锋"
	},
	"cavalry":
	{
		"name": "骑兵",
		"power": 42,
		"gold": 70,
		"food": 16,
		"wood": 0,
		"iron": 12,
		"tier": 2,
		"seconds": 20.0,
		"model": "mini-characters/character-knight.glb",
		"weapon": "weapon-spear",
		"role": "快速冲锋，侧翼包抄时攻击增强"
	},
	"catapult":
	{
		"name": "投石车",
		"power": 48,
		"gold": 85,
		"food": 8,
		"wood": 55,
		"iron": 18,
		"tier": 2,
		"seconds": 28.0,
		"model": "castle-kit/siege-catapult.glb",
		"role": "后排投射巨石，攻城时克制城防"
	},
	"royal":
	{
		"name": "王家卫士",
		"power": 38,
		"gold": 52,
		"food": 10,
		"iron": 12,
		"tier": 3,
		"model": "mini-characters/character-knight.glb",
		"weapon": "weapon-sword",
		"role": "重甲精锐"
	}
}
const SHIPS = {
	"transport":
	{"name": "运输帆船", "gold": 65, "wood": 65, "iron": 8, "seconds": 22.0, "capacity": 6, "power": 0},
	"warship":
	{
		"name": "护航战船",
		"gold": 100,
		"wood": 90,
		"iron": 30,
		"seconds": 32.0,
		"capacity": 0,
		"power": 45
	}
}
var state: Dictionary
var revision = 0
var route_graph: Dictionary = {}
var notice = ""
var active_save_slot := 1


func _init() -> void:
	for route in WORLD["routes"]:
		var a = int(route["a"])
		var b = int(route["b"])
		if not route_graph.has(a):
			route_graph[a] = []
		if not route_graph.has(b):
			route_graph[b] = []
		route_graph[a].append({"to": b, "route": route, "reverse": false})
		route_graph[b].append({"to": a, "route": route, "reverse": true})
	state = load_state()


func initial_state() -> Dictionary:
	# The precomputed layout avoids rebuilding every city at startup.
	# Regenerate it with tools/bake_initial_state.gd after changing world generation.
	var path = "res://assets/world/initial_state.bin"
	if FileAccess.file_exists(path):
		var file = FileAccess.open(path, FileAccess.READ)
		var baked = file.get_var() if file != null else null
		if baked is Dictionary and baked.get("world_hash", "") == JSON.stringify(WORLD).sha256_text():
			var saved_state = baked.get("state")
			if saved_state is Dictionary and saved_state.get("cities", []).size() == WORLD["regions"].size():
				# Older baked worlds predate diplomacy, objectives, and governors.
				saved_state.merge({
					"objectives": {"settle": false, "population": false, "frontier": false, "fleet": false},
					"diplomacy": {},
					"trade_routes": [],
					"policy": "development",
					"event_queue": []
				}, false)
				if not saved_state.has("event_queue"):
					saved_state["event_queue"] = []
				for city in saved_state["cities"]:
					if not city.has("city_profile_v7"):
						diversify_city(city, saved_state["cities"].find(city))
					if not city.has("specialization"):
						city["specialization"] = city_specialization(city)
					if not city.has("general"):
						city["general"] = {}
				return prepare_development(Court.prepare(saved_state))
	return prepare_development(Court.prepare(generate_initial_state()))


func generate_initial_state() -> Dictionary:
	var cities: Array = []
	for i in range(WORLD["regions"].size()):
		var source: Dictionary = WORLD["regions"][i]
		var city = source.duplicate(true)
		city["lots"] = [
			{"type": "hall", "level": 1},
			{"type": "housing", "level": 1},
			{"type": "housing", "level": 1},
			{"type": "farm", "level": 1},
			{"type": "market", "level": 1},
			{"type": "barracks", "level": 1}
		]
		for j in range(6):
			city["lots"].append({"type": "empty", "level": 0})
		city["units"] = [
			{"type": "militia", "level": 1, "count": 2}, {"type": "shield", "level": 1, "count": 1}
		]
		city["fleet"] = {
			"transport": 0, "warship": 1 if source["coastal"] and source["owner"] != "player" else 0
		}
		city["jobs"] = []
		if source["type"] == "capital":
			city["lots"][6] = {"type": "lumber", "level": 1}
			city["lots"][7] = {"type": "mine", "level": 1}
		city["population"] = mini(1600, int(city["population"]))
		city["loyalty"] = 90
		city["specialization"] = city_specialization(city)
		city["general"] = {}
		if source["owner"] == "player":
			city["units"] = [
				{"type": "militia", "level": 1, "count": 4},
				{"type": "shield", "level": 1, "count": 2},
				{"type": "archer", "level": 1, "count": 2}
			]
		diversify_city(city, i)
		Land.prepare(city)
		Land.prepare_forest(city)
		Development.enrich(city, i, str(WORLD["regions"][i]["owner"]))
		cities.append(city)
	return {
		"version": 3,
		"clock": 0.0,
		"day": 1,
		"resources": {"gold": 580, "food": 360, "wood": 330, "iron": 160},
		"cities": cities,
		"orders": [],
		"next_order": 1,
		"battles": [],
		"selected": WORLD["start"],
		"logs": ["三大陆三十国。灰松诸城迎来新王。"],
		"ai_day": 0,
		"trade": initial_trade(),
		"tax": {"rate": 20, "last_revenue": 0},
		"objectives": {"settle": false, "population": false, "frontier": false, "fleet": false},
		"diplomacy": {},
		"trade_routes": [],
		"policy": "development",
		"event_queue": []
	}


func initial_trade() -> Dictionary:
	var nations = {}
	var number = 0
	for faction in WORLD["factions"]:
		if faction["id"] == "player":
			continue
		var inventory = {}
		for resource in ["food", "wood", "iron"]:
			var offset = {"food": 0, "wood": 1, "iron": 2}[resource]
			inventory[resource] = 100 + ((number * 83 + offset * 137) % 420)
		nations[faction["id"]] = {
			"stock": inventory,
			"gold": 800 + (number * 139) % 900,
			"tariff": 5 + (number % 5) * 5,
			"index": number
		}
		number += 1
	return {
		"nations": nations,
		"tariff": 10,
		"last_revenue": 0,
		"prices": {"food": 2.0, "wood": 3.0, "iron": 5.0}
	}


func market_quote(nation_id: String, resource: String, buying: bool, amount: int) -> Dictionary:
	var nations: Dictionary = state["trade"]["nations"]
	if not nations.has(nation_id) or resource not in ["food", "wood", "iron"] or amount <= 0:
		return {}
	var nation: Dictionary = nations[nation_id]
	var stock = int(nation["stock"][resource])
	var scarcity = clampf(1.35 - float(stock) / 1000.0, .65, 1.5)
	var unit_price = float(state["trade"]["prices"][resource]) * scarcity
	unit_price *= 1.0 - float(diplomacy_score(nation_id)) / 1000.0
	var base = maxi(1, ceili(unit_price * amount * (1.0 if buying else .8)))
	var rate = int(state["trade"]["tariff"]) if buying else int(nation["tariff"])
	var duty = ceili(base * float(rate) / 100.0)
	return {"base": base, "duty": duty, "total": base + duty if buying else base}


func trade_resource(nation_id: String, resource: String, buying: bool, amount: int) -> String:
	var quote = market_quote(nation_id, resource, buying, amount)
	if quote.is_empty() or amount > 1000:
		return "交易条件无效。"
	var nation: Dictionary = state["trade"]["nations"][nation_id]
	if not state["cities"].any(func(city): return city["owner"] == nation_id):
		return "该国已失去所有城池，无法交易。"
	if buying:
		if int(nation["stock"][resource]) < amount:
			return "对方库存不足。"
		if int(state["resources"]["gold"]) < int(quote["total"]):
			return "国库金币不足。"
		state["resources"]["gold"] -= int(quote["total"])
		state["resources"]["gold"] += int(quote["duty"])
		state["resources"][resource] += amount
		nation["stock"][resource] -= amount
		nation["gold"] += int(quote["base"])
	else:
		if int(state["resources"][resource]) < amount:
			return "本国库存不足。"
		if int(nation["gold"]) < int(quote["base"]):
			return "对方国库不足。"
		state["resources"]["gold"] += int(quote["total"])
		state["resources"][resource] -= amount
		nation["stock"][resource] += amount
		nation["gold"] -= int(quote["total"])
	var direction = 1.0 if buying else -1.0
	state["trade"]["prices"][resource] = clampf(float(state["trade"]["prices"][resource]) * (1.0 + direction * minf(.15, amount / 2000.0)), .5, 15.0)
	log_event("与%s交易%d单位%s。" % [owner_name(nation_id), amount, {"food":"粮食", "wood":"木材", "iron":"铁矿"}[resource]])
	save()
	return ""


func set_tariff(rate: int) -> void:
	state["trade"]["tariff"] = clampi(rate, 0, 50)
	log_event("本国商贸关税调整为%d%%。" % int(state["trade"]["tariff"]))
	save()


func set_tax_rate(rate: int) -> void:
	state["tax"]["rate"] = clampi(rate, 0, 30)
	log_event("本国居民税率调整为%d%%。" % int(state["tax"]["rate"]))
	save()


func advance_market() -> void:
	var trade: Dictionary = state["trade"]
	var day = int(state["day"])
	for resource in ["food", "wood", "iron"]:
		var wave = sin(float(day) * .37 + {"food": 0.0, "wood": 2.1, "iron": 4.2}[resource]) * .045
		var anchor = {"food": 2.0, "wood": 3.0, "iron": 5.0}[resource]
		var current = float(trade["prices"][resource])
		trade["prices"][resource] = clampf(current * (1.0 + wave) + (anchor - current) * .025, .5, 15.0)
	for nation_id in trade["nations"]:
		var nation: Dictionary = trade["nations"][nation_id]
		var cities = state["cities"].filter(func(city): return city["owner"] == nation_id).size()
		if cities == 0:
			continue
		var index = int(nation["index"])
		for resource in ["food", "wood", "iron"]:
			var speciality = ["food", "wood", "iron"][index % 3] == resource
			var production = cities * (5 if speciality else 2)
			var demand = 3 + (index + day) % 5
			nation["stock"][resource] = clampi(int(nation["stock"][resource]) + production - demand, 0, 1500)
		nation["gold"] = mini(10000, int(nation["gold"]) + cities * 8)
	var rate = int(trade["tariff"])
	var merchant_volume = maxi(0, 100 - int(rate * 0.8))
	trade["last_revenue"] = int(merchant_volume * rate / 100)
	state["resources"]["gold"] += int(trade["last_revenue"])
	for nation_id in state.get("trade_routes", []):
		if nation_id in trade["nations"] and state["cities"].any(func(city): return city["owner"] == nation_id):
			var route_income = 12 + diplomacy_score(nation_id) / 10
			if "naval" in state["court"]["reforms"]:
				route_income += 6
			state["resources"]["gold"] += int(route_income)
			trade["last_revenue"] += int(route_income)


func load_state() -> Dictionary:
	var defaults = initial_state()
	var source = save_slot_path(1)
	if not FileAccess.file_exists(source):
		source = SAVE_PATH if FileAccess.file_exists(SAVE_PATH) else LEGACY_SAVE_PATH
	if not FileAccess.file_exists(source):
		source = OLDER_SAVE_PATH
	if not FileAccess.file_exists(source):
		return defaults
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(source))
	var normalized = normalize_state(parsed, defaults)
	if source != save_slot_path(1):
		write_save_slot(1, normalized)
	return normalized


func normalize_state(parsed: Variant, defaults: Dictionary) -> Dictionary:
	if not parsed is Dictionary or parsed.get("version", 0) != 3:
		return defaults
	if not parsed.get("cities", []) is Array or parsed["cities"].size() != WORLD["regions"].size():
		return defaults
	if not defaults.has("objectives"):
		defaults["objectives"] = {"settle": false, "population": false, "frontier": false, "fleet": false}
	if not defaults.has("diplomacy"):
		defaults["diplomacy"] = {}
	if not defaults.has("trade_routes"):
		defaults["trade_routes"] = []
	if not defaults.has("policy"):
		defaults["policy"] = "development"
	if not defaults.has("event_queue"):
		defaults["event_queue"] = []
	for key in defaults:
		if not parsed.has(key):
			parsed[key] = defaults[key]
	if not parsed["objectives"] is Dictionary:
		parsed["objectives"] = defaults["objectives"].duplicate(true)
	else:
		for objective in OBJECTIVES:
			if not parsed["objectives"].has(objective["id"]):
				parsed["objectives"][objective["id"]] = false
	if not parsed["diplomacy"] is Dictionary:
		parsed["diplomacy"] = defaults["diplomacy"].duplicate(true)
	if not parsed["trade_routes"] is Array:
		parsed["trade_routes"] = []
	if str(parsed.get("policy", "development")) not in POLICIES:
		parsed["policy"] = "development"
	if not parsed.get("event_queue", []) is Array:
		parsed["event_queue"] = []
	var event_ids: Dictionary = {}
	var valid_events: Array = []
	for event in parsed["event_queue"]:
		if not event is Dictionary or str(event.get("id", "")).is_empty():
			continue
		if event_ids.has(str(event["id"])) or not event.get("choices", []) is Array:
			continue
		var choices: Array = []
		for choice in event.get("choices", []):
			if choice is Dictionary and event_choice_supported(str(event.get("type", "")), str(choice.get("id", ""))):
				choice["name"] = str(choice.get("name", choice["id"]))
				choice["detail"] = str(choice.get("detail", ""))
				choices.append(choice)
		if choices.is_empty():
			continue
		event["choices"] = choices
		event["title"] = str(event.get("title", "王国事件"))
		event["detail"] = str(event.get("detail", ""))
		event_ids[str(event["id"])] = true
		valid_events.append(event)
	parsed["event_queue"] = valid_events
	for city in parsed["cities"]:
		if not city.has("specialization"):
			city["specialization"] = city_specialization(city)
		if not city.has("general"):
			city["general"] = {}
	if not parsed["tax"] is Dictionary:
		parsed["tax"] = defaults["tax"].duplicate(true)
	else:
		parsed["tax"]["rate"] = clampi(int(parsed["tax"].get("rate", 20)), 0, 30)
		parsed["tax"]["last_revenue"] = maxi(0, int(parsed["tax"].get("last_revenue", 0)))
	if not parsed["trade"] is Dictionary:
		parsed["trade"] = defaults["trade"].duplicate(true)
	else:
		for key in defaults["trade"]:
			if not parsed["trade"].has(key):
				parsed["trade"][key] = defaults["trade"][key].duplicate(true) if defaults["trade"][key] is Dictionary else defaults["trade"][key]
		parsed["trade"]["tariff"] = clampi(int(parsed["trade"].get("tariff", 10)), 0, 50)
		parsed["trade"]["last_revenue"] = maxi(0, int(parsed["trade"].get("last_revenue", 0)))
	for i in range(parsed["cities"].size()):
		# Each city owns all nested mutable arrays after loading.
		parsed["cities"][i] = parsed["cities"][i].duplicate(true)
		if not parsed["cities"][i].get("city_profile_v7", false):
			var legacy = legacy_layout(WORLD["regions"][i])
			var existing: Dictionary = parsed["cities"][i]
			if (
				(
					JSON.parse_string(JSON.stringify(existing["lots"]))
					== JSON.parse_string(JSON.stringify(legacy["lots"]))
				)
				and (
					JSON.parse_string(JSON.stringify(existing.get("roads", [])))
					== JSON.parse_string(JSON.stringify(legacy["roads"]))
				)
				and existing["jobs"].is_empty()
			):
				for key in ["lots", "roads", "population", "prosperity", "cleared_trees"]:
					existing[key] = (
						defaults["cities"][i][key].duplicate(true)
						if defaults["cities"][i][key] is Array
						else defaults["cities"][i][key]
					)
			else:
				existing["prosperity"] = (
					"繁华城镇"
					if (
						existing["lots"].filter(func(lot): return lot["type"] != "empty").size()
						>= 12
					)
					else "发展城镇"
				)
			existing["city_profile_v7"] = true
		for key in defaults["cities"][i]:
			if not parsed["cities"][i].has(key) and key not in ["cleared_trees", "urban_profile_v1"]:
				parsed["cities"][i][key] = defaults["cities"][i][key]
		Land.prepare(parsed["cities"][i])
		Land.prepare_forest(parsed["cities"][i])
		parsed["cities"][i]["name"] = WORLD["regions"][i]["name"]
		parsed["cities"][i]["type"] = parsed["cities"][i].get("type", WORLD["regions"][i]["type"])
	for battle in parsed.get("battles", []):
		battle["announced"] = false
		if not parsed["orders"].any(func(order): return int(order["id"]) == int(battle["order_id"]) and order["status"] != "done"):
			battle["over"] = true
	for order in parsed["orders"]:
		if bool(order.get("ai_enemy", false)) and order.get("points", []).size() < 2:
			var source = int(order["source"])
			var target = int(order["target"])
			order["points"] = [parsed["cities"][source]["position"].duplicate(), parsed["cities"][target]["position"].duplicate()]
	normalize_capitals(parsed["cities"])
	for order in parsed.get("orders", []):
		if not order is Dictionary:
			continue
		var has_supply_data = order.has("ration_reserve")
		if not has_supply_data:
			order["ration_reserve"] = 0
		order["ration_legacy"] = bool(order.get("ration_legacy", not has_supply_data))
		order["unfed_days"] = int(order.get("unfed_days", 0))
		order["supplied"] = bool(order.get("supplied", true))
		order["march_days_charged"] = int(order.get("march_days_charged", 0))
		order["battle_days_charged"] = int(order.get("battle_days_charged", 0))
		order["returning"] = bool(order.get("returning", false))
		order["return_days_charged"] = int(order.get("return_days_charged", 0))
	return prepare_development(Court.prepare(parsed))


func prepare_development(data: Dictionary) -> Dictionary:
	for i in range(data["cities"].size()):
		Development.enrich(data["cities"][i], i, str(WORLD["regions"][i]["owner"]))
	return data


func normalize_capitals(cities: Array) -> void:
	for faction in WORLD["factions"]:
		var owner = str(faction["id"])
		var owned_indices: Array[int] = []
		var capital_candidates: Array[int] = []
		for i in range(cities.size()):
			if cities[i]["owner"] != owner:
				continue
			owned_indices.append(i)
			if cities[i].get("type", "town") == "capital":
				capital_candidates.append(i)
		if owned_indices.is_empty():
			continue
		var chosen = -1
		if owner == "player" and int(WORLD["start"]) in owned_indices:
			chosen = int(WORLD["start"])
		else:
			for index in WORLD["capitals"]:
				var preferred = int(index)
				if preferred in capital_candidates and WORLD["regions"][preferred]["owner"] == owner:
					chosen = preferred
					break
		if chosen < 0 and not capital_candidates.is_empty():
			chosen = capital_candidates[0]
		if chosen < 0:
			chosen = owned_indices[0]
		for index in owned_indices:
			cities[index]["type"] = "capital" if index == chosen else "town"


func save() -> bool:
	if active_save_slot == 0:
		return true
	return save_slot(active_save_slot)


func save_root() -> String:
	return "user://test_save_slots" if "--test-isolated" in OS.get_cmdline_user_args() else "user://save_slots"


func save_slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_root(), slot]


func save_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	if not write_save_slot(slot, state):
		return false
	active_save_slot = slot
	return true


func write_save_slot(slot: int, save_data: Dictionary) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	var root = save_root()
	var absolute_root = ProjectSettings.globalize_path(root)
	var make_directory = DirAccess.make_dir_recursive_absolute(absolute_root)
	if make_directory != OK and make_directory != ERR_ALREADY_EXISTS:
		return false
	var destination_path = save_slot_path(slot)
	var temporary_path = destination_path + ".tmp"
	var file = FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(save_data))
	file.close()
	var destination = ProjectSettings.globalize_path(destination_path)
	var temporary = ProjectSettings.globalize_path(temporary_path)
	var previous = destination + ".previous"
	if FileAccess.file_exists(destination_path):
		DirAccess.copy_absolute(destination, destination + ".bak")
		if FileAccess.file_exists(previous):
			DirAccess.remove_absolute(previous)
		if DirAccess.rename_absolute(destination, previous) != OK:
			DirAccess.remove_absolute(temporary)
			return false
	if DirAccess.rename_absolute(temporary, destination) != OK:
		if FileAccess.file_exists(previous):
			DirAccess.rename_absolute(previous, destination)
		DirAccess.remove_absolute(temporary)
		return false
	if FileAccess.file_exists(previous):
		DirAccess.remove_absolute(previous)
	return true


func list_save_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for slot in range(1, SAVE_SLOT_COUNT + 1):
		var path = save_slot_path(slot)
		var entry: Dictionary = {"slot": slot, "exists": FileAccess.file_exists(path)}
		if entry["exists"]:
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary and int(parsed.get("version", 0)) == 3 and parsed.get("cities", []) is Array and parsed["cities"].size() == WORLD["regions"].size():
				entry["valid"] = true
				entry["day"] = int(parsed.get("day", 1))
				var selected = clampi(int(parsed.get("selected", WORLD["start"])), 0, WORLD["regions"].size() - 1)
				entry["city"] = str(parsed["cities"][selected].get("name", "王国")) if parsed["cities"][selected] is Dictionary else "王国"
			else:
				entry["valid"] = false
		else:
			entry["valid"] = true
		slots.append(entry)
	return slots


func load_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	var path = save_slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or int(parsed.get("version", 0)) != 3:
		return false
	if not parsed.get("cities", []) is Array or parsed["cities"].size() != WORLD["regions"].size():
		return false
	var loaded = normalize_state(parsed, initial_state())
	state = loaded
	active_save_slot = slot
	revision += 1
	return true


func delete_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	var path = save_slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	var result = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var backup_path = path + ".bak"
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path))
	var temporary_path = path + ".tmp"
	if FileAccess.file_exists(temporary_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
	if result == OK and active_save_slot == slot:
		active_save_slot = 0
	return result == OK


func log_event(text: String) -> void:
	state["logs"].push_front("第%d天  %s" % [int(state["day"]), text])
	state["logs"] = state["logs"].slice(0, 30)


func objective_progress(objective_id: String) -> int:
	match objective_id:
		"settle":
			var count = 0
			for city in state["cities"]:
				if city["owner"] == "player":
					for lot in city["lots"]:
						if lot["type"] in ["farm", "lumber", "mine"]:
							count += 1
				return count
		"population":
			var population = 0
			for city in state["cities"]:
				if city["owner"] == "player":
					population += int(city["population"])
			return population
		"frontier":
			return state["cities"].filter(func(city): return city["owner"] == "player").size()
		"fleet":
			var ships = 0
			for city in state["cities"]:
				if city["owner"] == "player":
					ships += int(city["fleet"].get("warship", 0))
			return ships
	return 0


func objective_status(objective: Dictionary) -> String:
	var progress = objective_progress(str(objective["id"]))
	return "%d / %d" % [mini(progress, int(objective["target"])), int(objective["target"])]


func claim_objective(objective_id: String) -> String:
	for objective in OBJECTIVES:
		if objective["id"] != objective_id:
			continue
		if bool(state["objectives"].get(objective_id, false)):
			return "该目标已经领取。"
		if objective_progress(objective_id) < int(objective["target"]):
			return "目标尚未完成。"
		state["objectives"][objective_id] = true
		state["resources"]["gold"] += int(objective["reward"])
		log_event("完成目标%s，获得%d金币。" % [objective["name"], int(objective["reward"])])
		revision += 1
		save()
		return ""
	return "目标不存在。"


func diplomacy_score(nation_id: String) -> int:
	return clampi(int(state["diplomacy"].get(nation_id, 0)), -100, 100)


func improve_diplomacy(nation_id: String) -> String:
	if nation_id.is_empty() or nation_id == "player":
		return "无法选择该国家。"
	var nation = state["trade"]["nations"].get(nation_id, {})
	if nation.is_empty() or int(state["resources"]["gold"]) < 60:
		return "需要 60 金币才能派出使团。"
	state["resources"]["gold"] -= 60
	state["diplomacy"][nation_id] = mini(100, diplomacy_score(nation_id) + 12)
	log_event("已向%s派出使团，关系改善至%d。" % [owner_name(nation_id), diplomacy_score(nation_id)])
	revision += 1
	save()
	return ""
	revision += 1


func establish_trade_pact(nation_id: String) -> String:
	if nation_id.is_empty() or nation_id == "player":
		return "无法选择该国家。"
	if nation_id in state["trade_routes"]:
		return "已经与该国建立商路。"
	if diplomacy_score(nation_id) < 20:
		return "关系达到 20 后才能签订商约。"
	if int(state["resources"]["gold"]) < 140:
		return "签订商约需要 140 金币。"
	state["resources"]["gold"] -= 140
	state["trade_routes"].append(nation_id)
	log_event("已与%s签订商约，商路开始运行。" % owner_name(nation_id))
	revision += 1
	save()
	return ""


func set_policy(policy_id: String) -> String:
	if not POLICIES.has(policy_id):
		return "政策不存在。"
	if str(state.get("policy", "development")) == policy_id:
		return "当前已经执行该政策。"
	state["policy"] = policy_id
	Court.chronicle(self, "颁布" + str(POLICIES[policy_id]["name"]) + "。")
	log_event("王国颁布%s。" % POLICIES[policy_id]["name"])
	revision += 1
	save()
	return ""


func recruit_general(city_id: int) -> String:
	if not owned(city_id):
		return "只能在本国城池招募将领。"
	var city: Dictionary = state["cities"][city_id]
	if not city.get("general", {}).is_empty():
		return "这座城已经有一名将领。"
	if int(state["resources"]["gold"]) < 180:
		return "招募将领需要 180 金币。"
	var template = GENERAL_TEMPLATES[(city_id + int(state["day"])) % GENERAL_TEMPLATES.size()]
	state["resources"]["gold"] -= 180
	city["general"] = template.duplicate(true)
	log_event("%s招募了将领%s。" % [city["name"], template["name"]])
	revision += 1
	save()
	return ""


func owner_name(owner: String) -> String:
	for faction in WORLD["factions"]:
		if faction["id"] == owner:
			return faction["name"]
	return "自由城"


func building_level(city_id: int, type: String) -> int:
	var value = 0
	for lot in state["cities"][city_id]["lots"]:
		if lot["type"] == type:
			value = maxi(value, int(lot["level"]))
	return value


func owned(city_id: int) -> bool:
	return (
		city_id >= 0
		and city_id < state["cities"].size()
		and state["cities"][city_id]["owner"] == "player"
	)


func affordable(cost: Dictionary) -> bool:
	for resource in ["gold", "wood", "iron", "food"]:
		if int(state["resources"][resource]) < int(cost.get(resource, 0)):
			return false
	return true


func pay(cost: Dictionary) -> void:
	for resource in ["gold", "wood", "iron", "food"]:
		state["resources"][resource] -= int(cost.get(resource, 0))


func construction_cost(type: String, level: int) -> Dictionary:
	var data: Dictionary = BUILDINGS[type]
	return {
		"gold": int(data["gold"]) * level,
		"wood": int(data["wood"]) * level,
		"iron": int(data["iron"]) * level,
		"seconds": float(data["seconds"]) * level
	}


func lot_job(city_id: int, lot_id: int) -> Dictionary:
	for job in state["cities"][city_id]["jobs"]:
		if job["kind"] == "building" and int(job["lot"]) == lot_id:
			return job
	return {}


func construct(city_id: int, lot_id: int, type: String) -> String:
	if not owned(city_id):
		return "只能建设本国城池。"
	var city: Dictionary = state["cities"][city_id]
	if lot_id < 0 or lot_id >= city["lots"].size() or not BUILDINGS.has(type):
		return "地块不存在。"
	var lot: Dictionary = city["lots"][lot_id]
	if not lot_job(city_id, lot_id).is_empty():
		return "该地块正在施工。"
	if lot["type"] != "empty" and lot["type"] != type:
		return "请在空地建设。"
	if lot["type"] == "empty":
		var point = Vector2(lot["position"][0], lot["position"][1])
		var error = Land.construction_error(city, type, point, lot_id)
		if not error.is_empty():
			return error
	var level = int(lot["level"]) + 1
	if level > 3:
		return "建筑已达到 3 级。"
	if type != "hall" and level > building_level(city_id, "hall") + 1:
		return "请先升级议政厅。"
	var cost = construction_cost(type, level)
	if not affordable(cost):
		return "国库资源不足。"
	pay(cost)
	cost["seconds"] = float(cost["seconds"]) / Court.speed(self, city_id)
	city["jobs"].append(
		{
			"kind": "building",
			"lot": lot_id,
			"type": type,
			"level": level,
			"remaining": cost["seconds"],
			"duration": cost["seconds"]
		}
	)
	log_event("%s开始%s%s。" % [city["name"], "升级" if level > 1 else "建造", BUILDINGS[type]["name"]])
	save()
	return ""


func demolish_building(city_id: int, lot_id: int) -> String:
	if not owned(city_id):
		return "只能拆除本国城池建筑。"
	var city: Dictionary = state["cities"][city_id]
	if lot_id < 0 or lot_id >= city["lots"].size():
		return "地块不存在。"
	var lot: Dictionary = city["lots"][lot_id]
	var type = str(lot.get("type", "empty"))
	if type.is_empty() or type == "empty" or not BUILDINGS.has(type):
		return "这里没有可拆除的建筑。"
	if type == "hall":
		return "议政厅不能拆除。"
	if not lot_job(city_id, lot_id).is_empty():
		return "建筑正在施工，完成后才能拆除。"
	var level = int(lot.get("level", 1))
	var cost = construction_cost(type, level)
	for resource in ["gold", "wood", "iron"]:
		state["resources"][resource] += int(cost.get(resource, 0) * 0.35)
	lot["type"] = "empty"
	lot["level"] = 0
	lot.erase("planned_type")
	log_event("%s拆除了%s，回收部分建材。" % [city["name"], BUILDINGS[type]["name"]])
	save()
	return ""


func population_capacity(city_id: int) -> int:
	var capacity = 800
	for lot in state["cities"][city_id]["lots"]:
		if lot["type"] == "housing":
			capacity += 400 * int(lot["level"])
		if lot["type"] == "village":
			capacity += 600 * int(lot["level"])
	return capacity


func city_income(city_id: int) -> Dictionary:
	var city: Dictionary = state["cities"][city_id]
	var hall_level = building_level(city_id, "hall")
	var tax_rate = int(state.get("tax", {}).get("rate", 20))
	if state.has("court") and owned(city_id):
		tax_rate = mini(tax_rate, int(Court.config(self, city_id)["tax_limit"]))
	var tax_base = int(city["population"]) / 150 + hall_level * 5
	tax_base += building_level(city_id, "village") * 3
	var loyalty_factor = 0.5 + float(city.get("loyalty", 100)) / 200.0
	var tax_income = int(float(tax_base) * float(tax_rate) / 20.0 * loyalty_factor)
	var result = {"gold": 4 + tax_income, "tax": tax_income, "food": 0, "wood": 0, "iron": 0}
	for lot in city["lots"]:
		var level = int(lot["level"])
		match lot["type"]:
			"market":
				result["gold"] += 14 * level
			"farm":
				result["food"] += 16 * level
			"lumber":
				result["wood"] += 14 * level
			"mine":
				result["iron"] += 10 * level
			"shipyard":
				result["gold"] += 6 * level + 4 * maxi(0, level - 1)
			"village":
				result["gold"] += 8 * level
				result["food"] += 10 * level
	var specialization = str(city.get("specialization", city_specialization(city)))
	match specialization:
		"农业重镇":
			result["food"] += 6
		"林业重镇":
			result["wood"] += 6
		"矿业重镇":
			result["iron"] += 5
		"海贸港城":
			result["gold"] += 10
		"边境要塞":
			result["gold"] += 4
	result["gold"] = int(result["gold"] * float(city["bonus"][0]))
	var garrison_food = unit_count(city["units"])
	if str(state.get("policy", "development")) == "military":
		garrison_food = ceili(float(garrison_food) * 1.2)
	result["food"] = int(result["food"] * float(city["bonus"][1])) - garrison_food
	result["iron"] = int(result["iron"] * float(city["bonus"][2]))
	result = Development.income(self, city_id, result)
	if state.has("court"):
		result = Court.income(self, city_id, result)
	if str(state.get("policy", "")) == "garrison":
		result["food"] += floori(garrison_food * .3)
		result["gold"] -= 5
	return result


func unit_count(units: Array) -> int:
	var count = 0
	for unit in units:
		count += int(unit["count"])
	return count


func power(units: Array) -> float:
	var result = 0.0
	for unit in units:
		result += (
			float(UNITS[unit["type"]]["power"])
			* pow(2.35, int(unit["level"]) - 1)
			* int(unit["count"])
		)
	return result


func add_unit(units: Array, type: String, level: int, count: int = 1) -> void:
	for unit in units:
		if unit["type"] == type and int(unit["level"]) == level:
			unit["count"] += count
			return
	units.append({"type": type, "level": level, "count": count})


func recruit(city_id: int, type: String) -> String:
	if not owned(city_id) or not UNITS.has(type):
		return "请选择本国兵营。"
	var city: Dictionary = state["cities"][city_id]
	var data: Dictionary = UNITS[type]
	if building_level(city_id, "barracks") < int(data["tier"]):
		return "兵营等级不足。"
	if int(city["population"]) < 110:
		return "可征召人口不足。"
	if not affordable(data):
		return "征兵资源不足。"
	pay(data)
	city["population"] -= 10
	var duration = float(data.get("seconds", 12.0)) * maxf(.55, 1.0 - building_level(city_id, "barracks") * .1)
	duration /= Court.speed(self, city_id, true) * (1.0 + Development.total_level(self, city_id, "smithy") * .04 + (Development.total_level(self, city_id, "archery") * .15 if type == "archer" else 0.0))
	city["jobs"].append({"kind": "unit", "type": type, "remaining": duration, "duration": duration})
	log_event("%s正在训练%s。" % [city["name"], data["name"]])
	save()
	return ""


func recruit_batch(city_id: int, type: String, amount: int) -> String:
	if amount < 1 or amount > 10:
		return "训练数量需要在 1 至 10 支之间。"
	for index in range(amount):
		var error = recruit(city_id, type)
		if not error.is_empty():
			return "已安排%d支，剩余数量无法继续：%s" % [index, error] if index > 0 else error
	return ""


func merge(city_id: int, index: int) -> String:
	if not owned(city_id):
		return "只能整编本国驻军。"
	var units: Array = state["cities"][city_id]["units"]
	if index < 0 or index >= units.size():
		return "部队不存在。"
	var unit: Dictionary = units[index]
	if int(unit["count"]) < 2 or int(unit["level"]) >= 3:
		return "需要两支同级部队，最高为 3 级。"
	var cost = {"iron": 7 * int(unit["level"])}
	if not affordable(cost):
		return "铁矿不足。"
	pay(cost)
	var type: String = unit["type"]
	var next_level = int(unit["level"]) + 1
	unit["count"] -= 2
	if int(unit["count"]) == 0:
		units.remove_at(index)
	add_unit(units, type, next_level)
	log_event(
		"%s完成整编，%s提升至%d级。" % [state["cities"][city_id]["name"], UNITS[type]["name"], next_level]
	)
	save()
	return ""


func build_ship(city_id: int, type: String) -> String:
	if not owned(city_id) or not SHIPS.has(type):
		return "请选择本国港口。"
	if building_level(city_id, "shipyard") == 0:
		return "先在海岸或通航河岸建设港口船坞。"
	var data: Dictionary = SHIPS[type]
	if not affordable(data):
		return "造船资源不足。"
	pay(data)
	state["cities"][city_id]["jobs"].append(
		{"kind": "ship", "type": type, "remaining": data["seconds"], "duration": data["seconds"]}
	)
	log_event("%s开始建造%s。" % [state["cities"][city_id]["name"], data["name"]])
	save()
	return ""


func route_plan(source: int, target: int) -> Dictionary:
	if source == target:
		return {"error": "请选择另一座城池。"}
	if not owned(source):
		return {"error": "出发城市必须属于本国。"}
	var cities: Array = state["cities"]
	if target < 0 or target >= cities.size():
		return {"error": "目标城市不存在。"}
	if cities[target]["owner"] != "player" and Court.protected_nation(self, str(cities[target]["owner"])):
		return {"error": "该国受停战、共同防御或附庸条约保护，无法进攻。"}
	var selected_edge: Dictionary = {}
	var selected_length = INF
	var sea_route_blocked = false
	for edge in route_graph.get(source, []):
		if int(edge["to"]) != target:
			continue
		var route: Dictionary = edge["route"]
		if route["sea"] and (
			not (cities[source]["coastal"] or cities[source].get("river_access", false))
			or not (cities[target]["coastal"] or cities[target].get("river_access", false))
			or building_level(source, "shipyard") == 0
		):
			sea_route_blocked = true
			continue
		var points: Array = route["points"]
		var length = 0.0
		for i in range(1, points.size()):
			length += Vector2(points[i][0], points[i][1]).distance_to(
				Vector2(points[i - 1][0], points[i - 1][1])
			)
		if length < selected_length:
			selected_edge = edge
			selected_length = length
	if selected_edge.is_empty():
		if sea_route_blocked:
			return {"error": "跨海或沿大河调兵，出发城必须有建成的港口，且两城都要临海或通航河流。"}
		return {"error": "军队每次只能前往一座直接相邻的城池。先调到相邻城池，再继续行军。"}
	var route: Dictionary = selected_edge["route"]
	var path: Array = route["points"].duplicate(true)
	if selected_edge["reverse"]:
		path.reverse()
	var sea = bool(route["sea"])
	var duration = maxf(6.0, selected_length / (55.0 if sea else 35.0))
	if not sea and "roads" in state["court"]["reforms"]:
		duration *= .85
	return {
		"error": "",
		"points": path,
		"segments": [{"to": target, "sea": sea}],
		"sea": sea,
		"fleet_port": target if sea else -1,
		"duration": duration,
		"source": source,
		"target": target
	}


func dispatch(source: int, target: int, allocations: Array) -> String:
	var plan = route_plan(source, target)
	if not plan.get("error", "").is_empty():
		return plan["error"]
	var city: Dictionary = state["cities"][source]
	var army: Array = []
	if allocations.size() != city["units"].size():
		return "驻军已变化，请重新选择兵力。"
	for i in range(allocations.size()):
		var amount = int(allocations[i])
		if amount < 0 or amount > int(city["units"][i]["count"]):
			return "可调兵力不足。"
		if amount > 0:
			var unit: Dictionary = city["units"][i].duplicate(true)
			unit["count"] = amount
			army.append(unit)
	if army.is_empty():
		return "请选择出征部队。"
	var general = city.get("general", {}).duplicate(true)
	var fleet = {"transport": 0, "warship": 0}
	if plan["sea"]:
		fleet = city["fleet"].duplicate(true)
		if int(fleet["transport"]) * 6 < unit_count(army):
			return "运输船容量不足，每艘可搭载 6 支小队。"
		if int(fleet["warship"]) < 1:
			return "跨海出征需要至少 1 艘护航战船。"
	var march_days = maxi(1, ceili(float(plan["duration"]) / DAY_SECONDS))
	var supply = unit_count(army) * (march_days + 2)
	if int(state["resources"]["food"]) < supply:
		return "出征至少预留%d粮（%d天行军、1天战斗和1天撤退），当前库存%d。" % [
			supply, march_days, int(state["resources"]["food"])
		]
	state["resources"]["food"] -= supply
	for i in range(allocations.size()):
		city["units"][i]["count"] -= int(allocations[i])
	city["units"] = city["units"].filter(func(u): return int(u["count"]) > 0)
	city["general"] = {}
	if plan["sea"]:
		city["fleet"] = {"transport": 0, "warship": 0}
	state["orders"].append(
		{
			"id": int(state["next_order"]),
			"source": source,
			"target": target,
			"units": army,
			"general": general,
			"fleet": fleet,
			"fleet_port": plan["fleet_port"],
			"points": plan["points"],
			"segments": plan["segments"],
			"sea": plan["sea"],
			"elapsed": 0.0,
			"duration": plan["duration"],
			"ration_reserve": supply,
			"unfed_days": 0,
			"supplied": true,
			"march_days_charged": 0,
			"battle_days_charged": 0,
			"returning": false,
			"return_days_charged": 0,
			"status": "marching"
		}
	)
	state["next_order"] += 1
	log_event(
		(
			"%s部队向%s进军，预计%d秒抵达。"
			% [city["name"], state["cities"][target]["name"], ceili(plan["duration"])]
		)
	)
	save()
	return ""


func tick(delta: float) -> void:
	state["clock"] += delta
	var next_day = int(float(state["clock"]) / DAY_SECONDS) + 1
	while next_day > int(state["day"]):
		state["day"] += 1
		advance_day()
	for city_id in range(state["cities"].size()):
		var city: Dictionary = state["cities"][city_id]
		for j in range(city["jobs"].size() - 1, -1, -1):
			var job: Dictionary = city["jobs"][j]
			job["remaining"] = maxf(0, float(job["remaining"]) - delta)
			if (
				job["kind"] == "expansion"
				and not job.get("wall_cleared", false)
				and float(job["remaining"]) <= float(job["duration"]) * .65
			):
				var new_trees = 0
				for id in job.get("trees", []):
					if not id in city["cleared_trees"]:
						city["cleared_trees"].append(id)
						new_trees += 1
				state["resources"]["wood"] += new_trees * 6
				job["wall_cleared"] = true
				log_event(city["name"] + "的拓建墙线已完成开荒，开始修筑外围城墙。")
			if float(job["remaining"]) <= 0:
				if job.has("court_report"):
					Court.close_report(self, int(job["court_report"]))
					Court.report(self, "委任工程完成", city["name"] + "的委任工程或训练已经完成。", city_id)
				match job["kind"]:
					"building":
						var lot: Dictionary = city["lots"][int(job["lot"])]
						lot["type"] = job["type"]
						lot["level"] = int(job["level"])
						lot.erase("planned_type")
					"clearing":
						for id in job["trees"]:
							if not id in city["cleared_trees"]:
								city["cleared_trees"].append(id)
						state["resources"]["wood"] += job["trees"].size() * 6
					"expansion":
						city["expansion_stage"] = int(job["stage"])
					"unit":
						add_unit(city["units"], job["type"], 1)
					"ship":
						city["fleet"][job["type"]] += 1
				city["jobs"].remove_at(j)
				revision += 1
				log_event(
					(
						"%s的%s已完成。"
						% [
							city["name"],
							(
								"建设"
								if job["kind"] == "building"
								else (
									{
										"unit": "训练",
										"ship": "造船",
										"clearing": "伐木开荒",
										"expansion": "城池拓建"
									}
									. get(job["kind"], "工程")
								)
							)
						]
					)
				)
	for order in state["orders"]:
		if order["status"] != "marching":
			continue
		order["elapsed"] = minf(float(order["duration"]), float(order["elapsed"]) + delta)
		if float(order["elapsed"]) >= float(order["duration"]):
			arrive(order)
	state["orders"] = state["orders"].filter(func(o): return o["status"] != "done")


func arrive(order: Dictionary) -> void:
	if order.get("status", "") != "marching":
		return
	if not bool(order.get("ai_enemy", false)) and not bool(order.get("ration_legacy", false)):
		var expected_days = maxi(1, ceili(float(order["duration"]) / DAY_SECONDS))
		var charged_days = int(order.get("march_days_charged", 0))
		if bool(order.get("returning", false)):
			charged_days = int(order.get("return_days_charged", 0))
		var remaining_days = maxi(0, expected_days - charged_days)
		if remaining_days > 0:
			consume_order_rations(order, unit_count(order["units"]) * remaining_days)
		if bool(order.get("returning", false)):
			order["return_days_charged"] = expected_days
		else:
			order["march_days_charged"] = expected_days
	var target = int(order["target"])
	var city: Dictionary = state["cities"][target]
	if bool(order.get("ai_enemy", false)) and city["owner"] != "player":
		var owner = str(order.get("owner", state["cities"][int(order["source"])]["owner"]))
		if city["owner"] == owner:
			for unit in order["units"]:
				add_unit(city["units"], unit["type"], int(unit["level"]), int(unit["count"]))
		else:
			var source_city: Dictionary = state["cities"][int(order["source"])]
			if source_city["owner"] == owner:
				for unit in order["units"]:
					add_unit(source_city["units"], unit["type"], int(unit["level"]), int(unit["count"]))
		order["status"] = "done"
		log_event("敌军目标归属已改变，本次入侵结束。")
		revision += 1
		return
	if city["owner"] == "player" and not bool(order.get("ai_enemy", false)):
		for unit in order["units"]:
			add_unit(city["units"], unit["type"], int(unit["level"]), int(unit["count"]))
		dock_fleet(order, target)
		city["general"] = order.get("general", {}).duplicate(true)
		settle_order_rations(order)
		order["status"] = "done"
		log_event("援军已抵达%s。" % city["name"])
	else:
		order["status"] = "battle"
		var defending = bool(order.get("ai_enemy", false))
		var player_power = power(city["units"]) if defending else power(order["units"])
		var enemy_power = power(order["units"]) if defending else power(city["units"])
		var wall_bonus = Development.defense(self, target)
		var player_health = player_power * 5 * (wall_bonus if defending else 1.0)
		var enemy_health = enemy_power * 5 * (1.0 if defending else wall_bonus)
		state["battles"].append(
			{
				"order_id": order["id"],
				"target": target,
				"stage": "sea" if order["sea"] and int(city["fleet"]["warship"]) > 0 else "land",
				"time": 0.0,
				"tactic": "guard",
				"player_hp": player_health,
				"enemy_hp": enemy_health,
				"player_max": player_health,
				"enemy_max": enemy_health,
				"naval_hp": maxf(1, int(order["fleet"]["warship"]) * 100),
				"naval_enemy_hp": maxf(1, int(city["fleet"]["warship"]) * 100),
				"naval_max": maxf(1, int(order["fleet"]["warship"]) * 100),
				"naval_enemy_max": maxf(1, int(city["fleet"]["warship"]) * 100),
				"over": false,
				"won": false,
				"ai_enemy": bool(order.get("ai_enemy", false))
			}
		)
		log_event("军队抵达%s，战斗开始。" % city["name"])
	revision += 1


func dock_fleet(order: Dictionary, fallback: int) -> void:
	var port = int(order.get("fleet_port", fallback))
	if port < 0 or not owned(port):
		port = fallback
	if not owned(port):
		return
	for type in SHIPS:
		state["cities"][port]["fleet"][type] += int(order["fleet"][type])


func order_by_id(id: int) -> Dictionary:
	for order in state["orders"]:
		if int(order["id"]) == id:
			return order
	return {}


func battle_tick(battle: Dictionary, delta: float) -> bool:
	if battle["over"]:
		return false
	battle["time"] += delta
	if float(battle["time"]) < 1.4:
		return false
	battle["time"] = 0.0
	var order = order_by_id(int(battle["order_id"]))
	if order.is_empty():
		battle["over"] = true
		battle["won"] = false
		revision += 1
		return true
	var city: Dictionary = state["cities"][int(battle["target"])]
	if battle["stage"] == "sea":
		battle["naval_enemy_hp"] -= int(order["fleet"]["warship"]) * 32
		battle["naval_hp"] -= int(city["fleet"]["warship"]) * 23
		if float(battle["naval_enemy_hp"]) <= 0:
			city["fleet"]["warship"] = 0
			order["fleet"]["warship"] = maxi(1, ceili(float(battle["naval_hp"]) / 100))
			battle["stage"] = "land"
			revision += 1
		elif float(battle["naval_hp"]) <= 0:
			finish_battle(battle, false)
	elif bool(order.get("ai_enemy", false)):
		var offense = {"guard": .9, "advance": 1.4, "flank": 1.15}.get(battle.get("tactic", "guard"), .9)
		var defense = {"guard": .65, "advance": 1.2, "flank": .85}.get(battle.get("tactic", "guard"), .65)
		battle["enemy_hp"] -= power(city["units"]) * offense * .8 * Court.army_bonus(self)
		battle["player_hp"] -= power(order["units"]) * defense * .7
		if float(battle["enemy_hp"]) <= 0 or float(battle["player_hp"]) <= 0:
			finish_battle(battle, float(battle["player_hp"]) > 0)
	else:
		var offense = {"guard": .9, "advance": 1.4, "flank": 1.15}[battle["tactic"]]
		var defense = {"guard": .65, "advance": 1.2, "flank": .85}[battle["tactic"]]
		var attacking_power = power(order["units"]) * Court.army_bonus(self)
		for unit in order["units"]:
			var contribution = power([unit])
			for defender in city["units"]:
				if unit["type"] == "cavalry" and defender["type"] in ["archer", "catapult"]:
					attacking_power += contribution * .18
				if unit["type"] == "raider" and defender["type"] == "cavalry":
					attacking_power += contribution * .22
			if unit["type"] == "catapult":
				attacking_power += (
					contribution * (.30 + .10 * building_level(int(battle["target"]), "walls"))
				)
			elif unit["type"] == "cavalry" and battle["tactic"] == "flank":
				attacking_power += contribution * .35
		if not bool(order.get("supplied", true)):
			attacking_power *= .7
		if str(state.get("policy", "development")) == "military":
			attacking_power *= 1.12
		var general: Dictionary = order.get("general", {})
		if not general.is_empty():
			attacking_power *= 1.08
			attacking_power *= 1.0 + float(general.get("command", 0)) / 1000.0
			if general.get("trait", "") == "远射" and order["units"].any(func(unit): return unit["type"] == "archer"):
				attacking_power *= 1.08
			if general.get("trait", "") == "突袭" and battle["tactic"] == "flank":
				attacking_power *= 1.12
		battle["enemy_hp"] -= attacking_power * offense * .8
		battle["player_hp"] -= power(city["units"]) * defense * .7
		if float(battle["enemy_hp"]) <= 0 or float(battle["player_hp"]) <= 0:
			finish_battle(battle, float(battle["player_hp"]) > 0)
	return true


func finish_battle(battle: Dictionary, won: bool) -> void:
	if battle["over"]:
		return
	battle["over"] = true
	battle["won"] = won
	var order = order_by_id(int(battle["order_id"]))
	if order.is_empty():
		return
	var city: Dictionary = state["cities"][int(battle["target"])]
	var enemy = str(order.get("owner", city["owner"]))
	Court.battle_result(self, battle, enemy)
	if not bool(order.get("ai_enemy", false)) and int(order.get("battle_days_charged", 0)) == 0:
		consume_order_rations(order, unit_count(order["units"]))
		order["battle_days_charged"] = 1
	if bool(order.get("ai_enemy", false)):
		if won:
			order["status"] = "done"
			log_event("%s守住了敌军进攻。" % city["name"])
		else:
			var enemy_owner = str(order.get("owner", state["cities"][int(order["source"])]["owner"]))
			city["owner"] = enemy_owner
			city["jobs"] = []
			city["general"] = {}
			city["loyalty"] = 48
			city["units"] = order["units"].duplicate(true)
			order["status"] = "done"
			log_event("%s被%s攻陷，边境版图发生变化。" % [city["name"], owner_name(city["owner"])])
		normalize_capitals(state["cities"])
		revision += 1
		save()
		return
	if won:
		var previous_owner = str(city["owner"])
		if city.get("type", "town") == "capital":
			city["type"] = "town"
			var successor = -1
			var successor_population = -1
			for i in range(state["cities"].size()):
				var candidate: Dictionary = state["cities"][i]
				if i == int(battle["target"]) or candidate["owner"] != previous_owner:
					continue
				var score = int(candidate["population"]) + building_level(i, "hall") * 500
				if score > successor_population:
					successor = i
					successor_population = score
			if successor >= 0:
				state["cities"][successor]["type"] = "capital"
				log_event("%s失去王都，迁都至%s。" % [owner_name(previous_owner), state["cities"][successor]["name"]])
		city["owner"] = "player"
		city["loyalty"] = 62
		city["jobs"] = []
		city["units"] = order["units"].duplicate(true)
		city["general"] = order.get("general", {}).duplicate(true)
		if (
			float(battle["player_hp"]) < float(battle["player_max"]) * .45
			and not city["units"].is_empty()
		):
			city["units"][0]["count"] = maxi(1, int(city["units"][0]["count"]) - 1)
		dock_fleet(order, int(battle["target"]))
		settle_order_rations(order)
		log_event("%s已并入灰松版图。" % city["name"])
	else:
		# Surviving troops retreat along their original route and remain represented on the map.
		var survivors = float(battle["player_hp"]) > 0
		if battle["stage"] == "sea":
			survivors = float(battle["naval_hp"]) > 0
			order["fleet"]["warship"] = maxi(0, ceili(float(battle["naval_hp"]) / 100))
		if survivors and owned(int(order["source"])):
			order["points"].reverse()
			order["target"] = order["source"]
			order["fleet_port"] = order["source"]
			order["returning"] = true
			order["return_days_charged"] = 0
			order["elapsed"] = 0.0
			order["status"] = "marching"
			log_event("部队沿原路撤回。")
			save()
			return
		settle_order_rations(order)
		log_event("对%s的进攻失败，出征部队损失。" % city["name"])
	order["status"] = "done"
	revision += 1
	save()


func advance_day() -> void:
	var daily_income = {"gold": 0, "food": 0, "wood": 0, "iron": 0}
	var daily_tax = 0
	var tax_rate = int(state.get("tax", {}).get("rate", 20))
	var policy = str(state.get("policy", "development"))
	for i in range(state["cities"].size()):
		var city: Dictionary = state["cities"][i]
		if city["owner"] == "player":
			var income = city_income(i)
			for resource in daily_income:
				daily_income[resource] += int(income[resource])
			daily_tax += int(income["tax"])
			var local_tax_rate = mini(tax_rate, int(Court.config(self, i)["tax_limit"]))
			var population_growth = maxi(0, 12 - maxi(0, local_tax_rate - 20)) + Development.total_level(self, i, "tavern") * 2
			city["loyalty"] = mini(100, int(city["loyalty"]) + mini(2, Development.total_level(self, i, "chapel")))
			if policy == "relief":
				population_growth += 5
			elif policy == "settlement" and int(state["resources"]["food"]) >= 4:
				population_growth += 8
				state["resources"]["food"] -= 4
			city["population"] = mini(population_capacity(i), int(city["population"]) + population_growth)
			if policy == "relief":
				city["loyalty"] = mini(100, int(city["loyalty"]) + 1)
			if local_tax_rate > 25:
				city["loyalty"] = maxi(0, int(city["loyalty"]) - ceili(float(local_tax_rate - 25) / 5.0))
		else:
			var target_strength = 12 if city["type"] == "capital" else 8
			if building_level(i, "barracks") < (2 if city["type"] == "capital" else 1):
				for lot in city["lots"]:
					if lot.get("type", "") == "barracks": lot["level"] = 2 if city["type"] == "capital" else 1
			if int(state["day"]) % 2 == 0 and unit_count(city["units"]) < target_strength:
				var available = ["militia", "shield", "archer"]
				if building_level(i, "barracks") >= 2:
					available.append_array(["raider", "cavalry", "catapult"])
				add_unit(city["units"], available[(i + int(state["day"]) / 2) % available.size()], 1)
	for resource in ["gold", "wood", "iron"]:
		state["resources"][resource] = maxi(
			0, int(state["resources"][resource]) + int(daily_income[resource])
		)
	if policy == "development":
		state["resources"]["wood"] += 18
		state["resources"]["food"] += 18
	elif policy == "trade":
		state["resources"]["gold"] += 15
	elif policy == "relief":
		state["resources"]["gold"] = maxi(0, int(state["resources"]["gold"]) - 8)
	elif policy == "settlement":
		state["resources"]["gold"] = maxi(0, int(state["resources"]["gold"]) - 12)
	var available_food = int(state["resources"]["food"]) + int(daily_income["food"])
	if available_food < 0:
		state["resources"]["food"] = 0
		for city in state["cities"]:
			if city["owner"] == "player" and unit_count(city["units"]) > 0:
				city["loyalty"] = maxi(0, int(city["loyalty"]) - 2)
		log_event("国库粮食短缺%d，驻军城池民心各下降2。" % -available_food)
	else:
		state["resources"]["food"] = available_food
	Court.daily(self)
	state["tax"]["last_revenue"] = daily_tax
	consume_field_rations()
	advance_market()
	if int(state["day"]) % 7 == 0:
		trigger_weekly_event()
	revision += 1
	save()


func trigger_weekly_event() -> void:
	var event_id = int(state["day"]) / 7
	var cycle = event_id % 4
	if cycle == 0:
		queue_event({"id": "harvest_%d" % event_id, "type": "harvest", "title": "丰收季", "detail": "气候稳定，农田迎来丰收。", "choices": [{"id": "store", "name": "储粮入库", "detail": "获得 160 粮草。"}, {"id": "festival", "name": "举办庆典", "detail": "获得 70 粮草，各城民心提升。"}]})
	elif cycle == 1:
		queue_event({"id": "drought_%d" % event_id, "type": "disaster", "title": "旱灾来袭", "detail": "南部农田缺水，粮食产出受到影响。", "choices": [{"id": "relief", "name": "开仓赈济", "detail": "消耗 90 粮草，保住民心。"}, {"id": "ration", "name": "严格配给", "detail": "节省粮草，但各城民心下降。"}]})
	elif cycle == 2:
		queue_event({"id": "storm_%d" % event_id, "type": "disaster", "title": "边境风暴", "detail": "暴风雨损坏了木制设施和道路。", "choices": [{"id": "repair", "name": "立即修复", "detail": "消耗 60 木材，恢复生产。"}, {"id": "wait", "name": "暂缓修复", "detail": "保留木材，但民心下降。"}]})
	else:
		queue_event({"id": "caravan_%d" % event_id, "type": "trade", "title": "商队来访", "detail": "远方商队希望在王国停留。", "choices": [{"id": "welcome", "name": "欢迎入境", "detail": "获得 110 金币。"}, {"id": "tax", "name": "提高关税", "detail": "获得 70 金币和 40 木材。"}]})
	ai_war_tick()


func queue_event(event: Dictionary) -> void:
	if not state.get("event_queue", []).any(func(item): return item.get("id", "") == event.get("id", "")):
		state["event_queue"].append(event)
		log_event("发生事件：%s。" % event["title"])


func event_choice_supported(type: String, choice_id: String) -> bool:
	var supported = {"harvest": ["store", "festival"], "disaster": ["relief", "ration", "repair", "wait"], "trade": ["welcome", "tax"], "invasion": ["mobilize", "watch"]}
	supported["flood"] = ["reinforce", "evacuate", "wait"]
	supported["audit"] = ["investigate", "dismiss"]
	return choice_id in supported.get(type, [])


func resolve_event(event_id: String, choice_id: String) -> String:
	var queue: Array = state.get("event_queue", [])
	var event: Dictionary = {}
	for item in queue:
		if str(item.get("id", "")) == event_id:
			event = item
			break
	if event.is_empty():
		return "事件已经结束。"
	if not event.get("choices", []).any(func(choice): return str(choice.get("id", "")) == choice_id):
		return "无效的事件选择。"
	var type = str(event.get("type", ""))
	if type in ["flood", "audit"]:
		var error = Court.resolve(self, event, choice_id)
		if not error.is_empty():
			return error
		queue.erase(event)
		revision += 1
		save()
		return ""
	match type + ":" + choice_id:
		"harvest:store": state["resources"]["food"] += 160
		"harvest:festival":
			state["resources"]["food"] += 70
			for city in state["cities"]:
				if city["owner"] == "player": city["loyalty"] = mini(100, int(city["loyalty"]) + 3)
		"disaster:relief":
			if int(state["resources"]["food"]) < 90: return "粮草不足，无法赈济。"
			state["resources"]["food"] -= 90
		"disaster:ration":
			for city in state["cities"]:
				if city["owner"] == "player": city["loyalty"] = maxi(0, int(city["loyalty"]) - 4)
		"disaster:repair":
			if int(state["resources"]["wood"]) < 60: return "木材不足，无法修复。"
			state["resources"]["wood"] -= 60
		"disaster:wait":
			for city in state["cities"]:
				if city["owner"] == "player": city["loyalty"] = maxi(0, int(city["loyalty"]) - 2)
		"trade:welcome": state["resources"]["gold"] += 110
		"trade:tax":
			state["resources"]["gold"] += 70
			state["resources"]["wood"] += 40
		"invasion:mobilize":
			if int(state["resources"]["gold"]) < 120: return "金币不足，无法紧急动员。"
			state["resources"]["gold"] -= 120
			var frontier = int(event.get("city", WORLD["start"]))
			if frontier < 0 or frontier >= state["cities"].size() or not owned(frontier):
				frontier = -1
				for index in range(state["cities"].size()):
					if owned(index):
						frontier = index
						break
			if frontier < 0:
				state["resources"]["gold"] += 120
				return "已无可动员的本国城池，请选择其他处理方式。"
			add_unit(state["cities"][frontier]["units"], "militia", 1, 3)
			state["cities"][frontier]["loyalty"] = mini(100, int(state["cities"][frontier]["loyalty"]) + 4)
		"invasion:watch":
			for city in state["cities"]:
				if city["owner"] == "player": city["loyalty"] = maxi(0, int(city["loyalty"]) - 3)
		_:
			return "无效的事件选择。"
	queue.erase(event)
	log_event("已处理事件%s。" % event["title"])
	state["event_queue"] = queue
	revision += 1
	save()
	return ""


func ai_war_tick() -> void:
	var candidates: Array = []
	var invasion_city = -1
	var invasion_source = -1
	var invasion_route: Dictionary = {}
	for source in route_graph:
		for edge in route_graph[source]:
			var target = int(edge["to"])
			if str(state["cities"][int(source)]["owner"]) == "player" or str(state["cities"][target]["owner"]) != "player":
				continue
			if bool(edge["route"]["sea"]):
				continue
			var attacker = str(state["cities"][int(source)]["owner"])
			if Court.protected_nation(self, attacker):
				continue
			var attack_power = power(state["cities"][int(source)]["units"])
			var defense_power = power(state["cities"][target]["units"])
			if attack_power < defense_power * Court.aggression(self, attacker) * .6:
				continue
			invasion_route = edge
			invasion_city = int(source)
			invasion_source = target
			break
		if invasion_city >= 0: break
	if invasion_city >= 0:
		queue_event({"id": "invasion_%d" % int(state["day"]), "type": "invasion", "city": invasion_source, "title": "敌国边境集结", "detail": "%s在%s附近集结军队，边境可能遭到入侵。" % [owner_name(state["cities"][invasion_city]["owner"]), state["cities"][invasion_city]["name"]], "choices": [{"id": "mobilize", "name": "紧急动员", "detail": "消耗 120 金币，边境驻军获得援军。"}, {"id": "watch", "name": "继续观望", "detail": "节省国库，但边境城民心下降。"}]})
		if int(state["day"]) % 14 == 0 and not state["orders"].any(func(order): return bool(order.get("ai_enemy", false)) and order["status"] in ["marching", "battle"]):
			var enemy_units: Array = []
			for unit in state["cities"][invasion_city]["units"]:
				var amount = int(unit["count"]) / 2
				if amount > 0:
					var detachment = unit.duplicate(true)
					detachment["count"] = amount
					enemy_units.append(detachment)
					unit["count"] -= amount
			if enemy_units.is_empty():
				return
			var invasion_points: Array = invasion_route["route"]["points"].duplicate(true)
			if invasion_route["reverse"]:
				invasion_points.reverse()
			Court.support_defense(self, invasion_source, str(state["cities"][invasion_city]["owner"]))
			state["orders"].append({"id": int(state["next_order"]), "source": invasion_city, "target": invasion_source, "units": enemy_units, "general": {}, "fleet": {"transport": 0, "warship": 0}, "fleet_port": -1, "points": invasion_points, "segments": [{"to": invasion_source, "sea": false}], "sea": false, "elapsed": 0.0, "duration": 10.0, "ration_reserve": 0, "unfed_days": 0, "supplied": true, "march_days_charged": 0, "battle_days_charged": 0, "returning": false, "return_days_charged": 0, "status": "marching", "ai_enemy": true, "owner": str(state["cities"][invasion_city]["owner"])})
			state["next_order"] += 1
			log_event("%s的敌军向%s进军。" % [state["cities"][invasion_city]["name"], state["cities"][invasion_source]["name"]])
	for source in route_graph:
		for edge in route_graph[source]:
			var target = int(edge["to"])
			var attacker = str(state["cities"][int(source)]["owner"])
			var defender = str(state["cities"][target]["owner"])
			if attacker == defender or attacker == "player" or defender == "player": continue
			if bool(Court.treaty(self, attacker).get("vassal", false)) or bool(Court.treaty(self, defender).get("vassal", false)):
				continue
			if bool(edge["route"]["sea"]) and (building_level(int(source), "shipyard") == 0 or int(state["cities"][int(source)]["fleet"]["warship"]) == 0):
				continue
			if int(source) < target: candidates.append([int(source), target])
	if candidates.is_empty(): return
	var pair = candidates[int(state["day"]) % candidates.size()]
	var attacker_city: Dictionary = state["cities"][pair[0]]
	var defender_city: Dictionary = state["cities"][pair[1]]
	var attack_power = power(attacker_city["units"]) * (1.0 + building_level(pair[0], "barracks") * .12)
	var defense_power = power(defender_city["units"]) * (1.0 + building_level(pair[1], "walls") * .15)
	if attack_power > defense_power * Court.aggression(self, str(attacker_city["owner"])):
		var previous = defender_city["owner"]
		defender_city["owner"] = attacker_city["owner"]
		normalize_capitals(state["cities"])
		Court.chronicle(self, "%s吞并了%s。" % [owner_name(attacker_city["owner"]), defender_city["name"]])
		log_event("%s征服了%s，%s的版图扩大。" % [owner_name(attacker_city["owner"]), defender_city["name"], owner_name(attacker_city["owner"])])
	else:
		log_event("%s与%s在边境交战，守军暂时守住了城池。" % [owner_name(attacker_city["owner"]), defender_city["name"]])


func consume_order_rations(order: Dictionary, amount: int) -> bool:
	if amount <= 0:
		return true
	var remaining = amount
	var reserve = int(order.get("ration_reserve", 0))
	var from_reserve = mini(reserve, remaining)
	order["ration_reserve"] = reserve - from_reserve
	remaining -= from_reserve
	var from_stock = mini(int(state["resources"]["food"]), remaining)
	state["resources"]["food"] -= from_stock
	remaining -= from_stock
	var previous_supply = bool(order.get("supplied", true))
	order["supplied"] = remaining == 0
	if remaining == 0:
		order["unfed_days"] = 0
		if not previous_supply:
			log_event("远征军已恢复粮草补给。")
	else:
		order["unfed_days"] = int(order.get("unfed_days", 0)) + 1
		if previous_supply:
			log_event("远征部队粮草不足，军队攻击力下降30%。")
	return remaining == 0


func consume_field_rations() -> void:
	for order in state["orders"]:
		if bool(order.get("ai_enemy", false)):
			continue
		if order["status"] not in ["marching", "battle"]:
			continue
		var daily_need = unit_count(order["units"])
		if daily_need <= 0:
			continue
		if bool(order.get("ration_legacy", false)):
			var available = int(state["resources"]["food"]) >= daily_need
			if available:
				state["resources"]["food"] -= daily_need
			order["supplied"] = available
			if not available:
				order["unfed_days"] = int(order.get("unfed_days", 0)) + 1
				if int(order["unfed_days"]) == 1:
					log_event("旧存档远征军粮草不足，军队攻击力下降30%。")
		else:
			consume_order_rations(order, daily_need)
		if order["status"] == "battle":
			order["battle_days_charged"] = int(order.get("battle_days_charged", 0)) + 1
		elif bool(order.get("returning", false)):
			order["return_days_charged"] = int(order.get("return_days_charged", 0)) + 1
		else:
			order["march_days_charged"] = int(order.get("march_days_charged", 0)) + 1


func settle_order_rations(order: Dictionary) -> void:
	if bool(order.get("ai_enemy", false)) or bool(order.get("ration_legacy", false)):
		return
	var remaining = int(order.get("ration_reserve", 0))
	if remaining > 0:
		state["resources"]["food"] += remaining
		order["ration_reserve"] = 0


func place_building(city_id: int, type: String, point: Vector2, rotation_value: float) -> String:
	if not owned(city_id):
		return "只能建设本国领地。"
	if not BUILDINGS.has(type):
		return "建筑不存在。"
	var city: Dictionary = state["cities"][city_id]
	var error = Land.construction_error(city, type, point)
	if not error.is_empty():
		return error
	var index = city["lots"].size()
	city["lots"].append(
		{
			"type": "empty",
			"planned_type": type,
			"level": 0,
			"position": [point.x, point.y],
			"rotation": rotation_value
		}
	)
	error = construct(city_id, index, type)
	if not error.is_empty():
		city["lots"].pop_back()
	return error


func add_road(city_id: int, start: Vector2, finish: Vector2) -> String:
	if not owned(city_id):
		return "只能建设本国道路。"
	var length = start.distance_to(finish)
	if length < 2 or length > 90:
		return "道路长度需要在 2 至 90 米之间。"
	var city: Dictionary = state["cities"][city_id]
	for i in range(ceili(length) + 1):
		var point = start.lerp(finish, float(i) / ceili(length))
		if absf(point.x) > Land.limit(city) or absf(point.y) > Land.limit(city):
			return "道路超出辖区。"
		if not Land.trees_in(city, point, .6).is_empty():
			return "道路上有林木，请先伐木开荒。"
		if Land.water_distance(city, point) < 1:
			return "道路不能穿过水域。"
		if Land.wall_distance(point, city) < 1.2:
			var gateway = false
			for gate in Land.gates(city, true):
				if point.distance_to(gate) < 3.2:
					gateway = true
			if not gateway:
				return "穿越城墙的道路需要经过城门。"
	var cost = {"gold": ceili(length * .4), "wood": ceili(length * .15)}
	if not affordable(cost):
		return "修路资源不足。"
	pay(cost)
	city["roads"].append([[start.x, start.y], [finish.x, finish.y]])
	log_event(city["name"] + "修建了新道路。")
	save()
	return ""


const EXPANSIONS = [
	{"gold": 420, "wood": 220, "iron": 60, "seconds": 90.0},
	{"gold": 900, "wood": 420, "iron": 150, "seconds": 150.0}
]


func expand_city(city_id: int) -> String:
	if not owned(city_id):
		return "只能拓建本国城池。"
	var city: Dictionary = state["cities"][city_id]
	var stage = int(city.get("expansion_stage", 0))
	if stage >= EXPANSIONS.size():
		return "已完成全部拓建。"
	if city["jobs"].any(func(job): return job["kind"] == "expansion"):
		return "本城正在拓建。"
	var cost: Dictionary = EXPANSIONS[stage]
	if not affordable(cost):
		return "拓建资源不足。"
	pay(cost)
	var trees: Array = []
	var r = 73.0 + stage * 24.0
	for tree in Land.forest(city):
		var point: Vector2 = tree["point"]
		if (
			absf(maxf(absf(point.x), absf(point.y)) - r) < 4
			and not tree["id"] in city["cleared_trees"]
		):
			trees.append(tree["id"])
	city["jobs"].append(
		{
			"kind": "expansion",
			"stage": stage + 1,
			"trees": trees,
			"wall_cleared": false,
			"remaining": cost["seconds"],
			"duration": cost["seconds"]
		}
	)
	log_event(city["name"] + "开始拓建，先清理墙线林木，再修筑城墙并开放辖区。")
	save()
	return ""


func clear_land(city_id: int, point: Vector2) -> String:
	if not owned(city_id):
		return "只能在本国领地伐木。"
	var city: Dictionary = state["cities"][city_id]
	if absf(point.x) + 8 > Land.limit(city) or absf(point.y) + 8 > Land.limit(city):
		return "开荒范围超出辖区，请先拓建。"
	var trees = Land.trees_in(city, point, 8)
	for job in city["jobs"]:
		if job["kind"] == "clearing":
			for id in job["trees"]:
				trees.erase(id)
	if trees.is_empty():
		return "这里没有待清理的树木，或已安排伐木队。"
	var duration = 5.0 + trees.size() * 2.0
	city["jobs"].append(
		{
			"kind": "clearing",
			"trees": trees,
			"position": [point.x, point.y],
			"remaining": duration,
			"duration": duration
		}
	)
	log_event("%s安排伐木开荒，清理%d棵树，完成获得%d木材。" % [city["name"], trees.size(), trees.size() * 6])
	save()
	return ""


func diversify_city(city: Dictionary, index: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = index * 7919 + 31
	var capital = city["type"] == "capital"
	var tier = 2 if capital else (1 if int(city["population"]) > 1200 else 0)
	city["city_profile_v7"] = true
	city["prosperity"] = ["荒凉边城", "发展城镇", "繁华王都"][tier]
	city["specialization"] = city_specialization(city)
	var types: Array = ["hall", "housing", "farm", "barracks"]
	if tier >= 1:
		types.append_array(["market", "housing", "village"])
	if tier == 2:
		types.append_array(["housing", "market", "lumber", "mine", "housing"])
	elif city["terrain"] == "森林":
		types.append("lumber")
	elif city["terrain"] == "丘陵":
		types.append("mine")
	if city["owner"] == "player":
		for required in ["market", "barracks"]:
			if not required in types:
				types.append(required)
	city["lots"] = []
	for i in range(types.size()):
		var base: Array = Land.INITIAL_POSITIONS[i % Land.INITIAL_POSITIONS.size()]
		city["lots"].append(
			{
				"type": types[i],
				"level": 2 if tier == 2 and i < 3 else 1,
				"position": [base[0] + rng.randf_range(-3, 3), base[1] + rng.randf_range(-3, 3)],
				"rotation": rng.randf_range(-.5, .5)
			}
		)
	city["free_layout"] = true
	city["roads"] = [
		[[0, -14], [1, 0], [-2, 15], [-9, 29], [-22, 39]],
		[[1, 0], [17, 4], [30, 18], [34, 30]],
		[[-2, 15], [-19, 20], [-31, 26]],
		[[1, 0], [-17, -8], [-30, -10]]
	]
	city["population"] = [450, 1000, 2200][tier] + rng.randi_range(0, 250)


func city_specialization(city: Dictionary) -> String:
	if bool(city.get("coastal", false)) or bool(city.get("river_access", false)):
		return "海贸港城"
	match str(city.get("terrain", "平原")):
		"森林":
			return "林业重镇"
		"丘陵", "山地":
			return "矿业重镇"
		"沙漠":
			return "边境要塞"
	return "农业重镇"


func nation_trait(nation_id: String) -> String:
	var index = 0
	if nation_id != "player":
		index = int(str(nation_id).replace("faction_", ""))
	return NATION_TRAITS[index % NATION_TRAITS.size()]


func legacy_layout(source: Dictionary) -> Dictionary:
	var city = source.duplicate(true)
	city["lots"] = []
	for type in ["hall", "housing", "housing", "farm", "market", "barracks"]:
		city["lots"].append({"type": type, "level": 1})
	for i in range(6):
		city["lots"].append({"type": "empty", "level": 0})
	if source["type"] == "capital":
		city["lots"][6] = {"type": "lumber", "level": 1}
		city["lots"][7] = {"type": "mine", "level": 1}
	city["jobs"] = []
	Land.prepare(city)
	return city
