extends RefCounted

const POSTS = {"finance": "财政大臣", "agriculture": "农务大臣", "marshal": "军事统领"}
const STRATEGIES = {"manual": "亲自治理", "agriculture": "农业发展", "commerce": "商贸发展", "frontier": "边境军屯", "settlement": "移民开垦"}
const REFORMS = {
	"irrigation": {"name": "水利改革", "gold": 240, "wood": 100, "iron": 20, "days": 8, "detail": "农田每日额外产粮 4；洪灾损失降低。"},
	"accounts": {"name": "财政清查", "gold": 200, "wood": 30, "iron": 0, "days": 6, "detail": "税收效率提高 10%；官员贪腐损失减半。"},
	"roads": {"name": "驿路整修", "gold": 260, "wood": 120, "iron": 30, "days": 10, "detail": "陆路行军时间缩短 15%；建设速度提高 10%。"},
	"naval": {"name": "通海商法", "gold": 280, "wood": 80, "iron": 20, "days": 10, "detail": "每级港口每日额外收入 8 金；贸易协定收入提高。"}
}
const DIRECTIONS = {"study": "研习政务", "inspect": "巡察领地", "diplomacy": "接见使节", "command": "检阅军队"}
const PERSONALITIES = ["审慎守成", "重商务实", "尚武扩张", "重信友善"]
const SPECIALTIES = ["善治水", "精通农事", "熟悉海贸", "严整军纪", "营造能手", "廉洁奉公"]


static func prepare(state: Dictionary) -> Dictionary:
	if not state.get("court") is Dictionary:
		state["court"] = {}
	var court: Dictionary = state["court"]
	var defaults = {
		"officials": [], "posts": {"finance": -1, "agriculture": -1, "marshal": -1},
		"assignments": {}, "reforms": [], "reform": {}, "reports": [], "next_report": 1,
		"chronicle": [], "projects": [], "treaties": {}, "profiles": {}, "prisoners": [],
		"ruler": {"name": "阿尔登", "age_start": 32, "born_day": 1, "generation": 1, "government": 45, "military": 40, "diplomacy": 40, "prestige": 20, "legitimacy": 80, "last_action": -7},
		"heirs": [{"id": 0, "name": "艾琳", "age_start": 20, "born_day": 1, "government": 42, "military": 35, "diplomacy": 48, "education": "government"}, {"id": 1, "name": "罗恩", "age_start": 16, "born_day": 1, "government": 32, "military": 52, "diplomacy": 35, "education": "military"}],
		"successor": 0, "last_salary": 0, "last_tribute": 0, "last_day": 0
	}
	for key in defaults:
		if not court.has(key) or typeof(court[key]) != typeof(defaults[key]):
			court[key] = defaults[key].duplicate(true) if defaults[key] is Dictionary or defaults[key] is Array else defaults[key]
	for key in defaults["ruler"]:
		if not court["ruler"].has(key):
			court["ruler"][key] = defaults["ruler"][key]
	for key in POSTS:
		if not court["posts"].has(key):
			court["posts"][key] = -1
	if court["officials"].is_empty():
		var names = ["伊莎·溪谷", "奥文·石桥", "米拉·白帆", "赫伯·铁杉", "莉雅·晨星", "达伦·鹰眼", "诺拉·金麦", "凯恩·河湾", "艾达·林风", "洛克·赤岩", "薇拉·月泉", "西蒙·长堤"]
		for i in range(names.size()):
			court["officials"].append({"id": i, "name": names[i], "government": 38 + (i * 17) % 51, "economy": 35 + (i * 23 + 11) % 56, "command": 32 + (i * 19 + 7) % 58, "integrity": 40 + (i * 13 + 9) % 59, "loyalty": 60 + (i * 7) % 35, "specialty": SPECIALTIES[i % SPECIALTIES.size()], "experience": 0, "rank": 1, "recruited": i < 4})
	for i in range(state["cities"].size()):
		var id = str(i)
		if not court["assignments"].get(id) is Dictionary:
			court["assignments"][id] = {}
		var config: Dictionary = court["assignments"][id]
		var city_defaults = {"governor": -1, "strategy": "manual", "daily_budget": 60, "reserve_food": 120, "tax_limit": 30, "recruit_limit": 12, "spent": 0, "plan": [], "last": "等待委任", "waterworks": 0}
		for key in city_defaults:
			if not config.has(key):
				config[key] = city_defaults[key].duplicate(true) if city_defaults[key] is Array else city_defaults[key]
	return state


static func official(sim, id: int) -> Dictionary:
	for person in sim.state["court"]["officials"]:
		if int(person["id"]) == id:
			return person
	return {}


static func config(sim, city_id: int) -> Dictionary:
	return sim.state["court"]["assignments"].get(str(city_id), {})


static func governor(sim, city_id: int) -> Dictionary:
	if not sim.owned(city_id):
		return {}
	return official(sim, int(config(sim, city_id).get("governor", -1)))


static func post(sim, key: String) -> Dictionary:
	return official(sim, int(sim.state["court"]["posts"].get(key, -1)))


static func age(sim, person: Dictionary) -> int:
	return int(person.get("age_start", 20)) + maxi(0, int(sim.state["day"]) - int(person.get("born_day", 1))) / 120


static func assignment(sim, id: int) -> String:
	for order in sim.state["orders"]:
		if order.get("status", "done") in ["marching", "battle"] and int(order.get("general", {}).get("official", -1)) == id:
			return "行军将领"
	for key in POSTS:
		if int(sim.state["court"]["posts"][key]) == id:
			return POSTS[key]
	for city_id in range(sim.state["cities"].size()):
		if sim.owned(city_id) and int(sim.state["cities"][city_id].get("general", {}).get("official", -1)) == id:
			return sim.state["cities"][city_id]["name"] + "将领"
		if sim.owned(city_id) and int(config(sim, city_id)["governor"]) == id:
			return sim.state["cities"][city_id]["name"] + "太守"
	return "候任"


static func report(sim, title: String, detail: String, city_id: int = -1, status: String = "已完成", important: bool = false) -> int:
	var court: Dictionary = sim.state["court"]
	court["reports"].push_front({"id": int(court["next_report"]), "day": int(sim.state["day"]), "title": title, "detail": detail, "city": city_id, "status": status, "read": false, "important": important})
	court["next_report"] += 1
	court["reports"] = court["reports"].slice(0, 100)
	if important:
		chronicle(sim, title + "。" + detail)
	return int(court["next_report"]) - 1


static func close_report(sim, id: int, status: String = "已完成") -> void:
	for item in sim.state["court"]["reports"]:
		if int(item["id"]) == id:
			item["status"] = status


static func chronicle(sim, text: String) -> void:
	var items: Array = sim.state["court"]["chronicle"]
	items.push_front({"day": int(sim.state["day"]), "text": text, "generation": int(sim.state["court"]["ruler"]["generation"])})
	sim.state["court"]["chronicle"] = items.slice(0, 200)


static func unassign(sim, id: int) -> void:
	for city in sim.state["cities"]:
		if int(city.get("general", {}).get("official", -1)) == id:
			city["general"] = {}
	for key in POSTS:
		if int(sim.state["court"]["posts"][key]) == id:
			sim.state["court"]["posts"][key] = -1
	for item in sim.state["court"]["assignments"].values():
		if int(item["governor"]) == id:
			item["governor"] = -1


static func act(sim, action: String, data: Dictionary = {}) -> String:
	var court: Dictionary = sim.state["court"]
	var error = ""
	match action:
		"hire":
			var person = official(sim, int(data.get("id", -1)))
			if person.is_empty() or person["recruited"]:
				return "该人才已经入仕或不存在。"
			if not sim.affordable({"gold": 100}):
				return "招贤需要 100 金币。"
			sim.pay({"gold": 100})
			person["recruited"] = true
			person["loyalty"] = maxi(60, int(person["loyalty"]))
			report(sim, "招贤完成", person["name"] + "已加入朝廷。")
		"appoint":
			var id = int(data.get("id", -1))
			var person = official(sim, id)
			if id >= 0 and (person.is_empty() or not person["recruited"]):
				return "请先招募该官员。"
			if id >= 0 and assignment(sim, id) == "行军将领":
				return "该将领正在行军或交战，抵达友城后才能调任。"
			var city_id = int(data.get("city", -1))
			var key = str(data.get("post", ""))
			if city_id >= 0 and not sim.owned(city_id):
				return "只能任命本国城池的太守。"
			if city_id < 0 and key not in POSTS:
				return "职位不存在。"
			if id >= 0:
				unassign(sim, id)
			if city_id >= 0:
				if bool(data.get("general", false)):
					sim.state["cities"][city_id]["general"] = {"name": person["name"], "trait": "严整", "bonus": "统率增强军力，出征积累履历", "command": int(person.get("command", 0)), "official": id} if id >= 0 else {}
				else:
					config(sim, city_id)["governor"] = id
			else:
				court["posts"][key] = id
			report(sim, "人事任免", (person.get("name", "空缺") + "就任" + assignment(sim, id)) if id >= 0 else "职位已撤任。", city_id)
		"delegate":
			var city_id = int(data.get("city", -1))
			if not sim.owned(city_id):
				return "请选择本国城池。"
			var strategy = str(data.get("strategy", "manual"))
			if strategy not in STRATEGIES:
				return "发展方针不存在。"
			var settings = config(sim, city_id)
			settings["strategy"] = strategy
			settings["daily_budget"] = clampi(int(data.get("daily_budget", settings["daily_budget"])), 0, 500)
			settings["reserve_food"] = clampi(int(data.get("reserve_food", settings["reserve_food"])), 0, 5000)
			settings["tax_limit"] = clampi(int(data.get("tax_limit", settings["tax_limit"])), 0, 30)
			settings["recruit_limit"] = clampi(int(data.get("recruit_limit", settings["recruit_limit"])), 0, 50)
			settings["last"] = "委任已更新，下一游戏日检查执行条件。"
			report(sim, "城池方针已更新", STRATEGIES[strategy], city_id)
		"reform":
			var id = str(data.get("id", ""))
			if id not in REFORMS or id in court["reforms"]:
				return "改革不存在或已经完成。"
			if not court["reform"].is_empty():
				return "已有改革执行中，请等待完成。"
			if not sim.affordable(REFORMS[id]):
				return "改革所需物资不足。"
			sim.pay(REFORMS[id])
			var report_id = report(sim, "改革启动", REFORMS[id]["name"], -1, "执行中")
			court["reform"] = {"id": id, "start": int(sim.state["day"]), "finish": int(sim.state["day"]) + int(REFORMS[id]["days"]), "report": report_id}
		"waterworks":
			var city_id = int(data.get("city", -1))
			if not sim.owned(city_id):
				return "请选择本国城池。"
			if int(config(sim, city_id)["waterworks"]) >= 3:
				return "水利已经达到三级。"
			if court["projects"].any(func(p): return p["kind"] == "waterworks" and int(p["city"]) == city_id):
				return "本城已有水利工程在执行。"
			if not sim.affordable({"gold": 120, "wood": 60, "iron": 10}):
				return "水利工程需要 120 金、60 木、10 铁。"
			sim.pay({"gold": 120, "wood": 60, "iron": 10})
			var report_id = report(sim, "水利工程开工", "四日后完成，每级农田产粮增加 2，洪灾损失降低。", city_id, "执行中")
			court["projects"].append({"kind": "waterworks", "city": city_id, "finish": int(sim.state["day"]) + 4, "report": report_id})
		"ruler":
			var direction = str(data.get("id", ""))
			if direction not in DIRECTIONS:
				return "君主活动不存在。"
			if int(sim.state["day"]) - int(court["ruler"]["last_action"]) < 7:
				return "君主每七日可以安排一次活动。"
			if not sim.affordable({"gold": 40}):
				return "本次活动需要 40 金币。"
			sim.pay({"gold": 40})
			court["ruler"]["last_action"] = int(sim.state["day"])
			var attribute = {"study": "government", "inspect": "government", "diplomacy": "diplomacy", "command": "military"}[direction]
			court["ruler"][attribute] = mini(100, int(court["ruler"][attribute]) + 3)
			court["ruler"]["prestige"] = mini(100, int(court["ruler"]["prestige"]) + 2)
			if direction == "inspect":
				court["ruler"]["legitimacy"] = mini(100, int(court["ruler"]["legitimacy"]) + 1)
				for city in sim.state["cities"]:
					if city["owner"] == "player":
						city["loyalty"] = mini(100, int(city["loyalty"]) + 2)
			if direction == "diplomacy":
				for nation in sim.state["trade_routes"]:
					sim.state["diplomacy"][nation] = mini(100, sim.diplomacy_score(nation) + 2)
			report(sim, DIRECTIONS[direction], "能力增加 3，声望增加 2。")
		"educate", "successor":
			var heir = heir_by_id(sim, int(data.get("id", -1)))
			if heir.is_empty():
				return "继承人不存在。"
			if action == "educate":
				var subject = str(data.get("subject", "government"))
				if subject not in ["government", "military", "diplomacy"]:
					return "教育方向无效。"
				heir["education"] = subject
			else:
				court["successor"] = int(heir["id"])
		"abdicate":
			var heir = heir_by_id(sim, int(court["successor"]))
			if heir.is_empty() or age(sim, heir) < 18:
				return "请先指定年满十八岁的继承人。"
			succession(sim)
		"treaty":
			error = sign_treaty(sim, str(data.get("nation", "")), str(data.get("kind", "")))
		"ransom":
			var id = int(data.get("id", -1))
			var prisoner: Dictionary = {}
			for item in court["prisoners"]:
				if int(item["id"]) == id:
					prisoner = item
			if prisoner.is_empty():
				return "俘虏已经释放。"
			var treasury: Dictionary = sim.state["trade"]["nations"].get(prisoner["nation"], {})
			if int(treasury.get("gold", 0)) < 100 or not nation_alive(sim, prisoner["nation"]):
				return "对方目前无法支付 100 金赎金。"
			treasury["gold"] -= 100
			sim.state["resources"]["gold"] += 100
			sim.state["diplomacy"][prisoner["nation"]] = mini(100, sim.diplomacy_score(prisoner["nation"]) + 5)
			court["prisoners"].erase(prisoner)
			report(sim, "赎俘完成", prisoner["name"] + "获释，收到赎金 100。")
		"read":
			for item in court["reports"]:
				item["read"] = true
		_:
			return "命令不存在。"
	if not error.is_empty():
		return error
	sim.revision += 1
	sim.save()
	return ""


static func heir_by_id(sim, id: int) -> Dictionary:
	for heir in sim.state["court"]["heirs"]:
		if int(heir["id"]) == id:
			return heir
	return {}


static func succession(sim) -> void:
	var court: Dictionary = sim.state["court"]
	var heir = heir_by_id(sim, int(court["successor"]))
	if heir.is_empty() or age(sim, heir) < 18:
		return
	var previous: Dictionary = court["ruler"]
	var legitimacy = clampi(int(previous["legitimacy"]) - 10 + int(heir["government"]) / 10, 30, 100)
	court["ruler"] = {"name": heir["name"], "age_start": age(sim, heir), "born_day": int(sim.state["day"]), "generation": int(previous["generation"]) + 1, "government": int(heir["government"]), "military": int(heir["military"]), "diplomacy": int(heir["diplomacy"]), "prestige": int(previous["prestige"]) / 2, "legitimacy": legitimacy, "last_action": int(sim.state["day"]) - 7}
	for city in sim.state["cities"]:
		if city["owner"] == "player":
			city["loyalty"] = clampi(int(city["loyalty"]) - maxi(0, 75 - legitimacy) / 5, 0, 100)
	for person in court["officials"]:
		person["loyalty"] = clampi(int(person["loyalty"]) - maxi(0, 75 - legitimacy) / 4, 0, 100)
	var generation = int(court["ruler"]["generation"])
	court["heirs"] = [{"id": generation * 2, "name": "艾琳" + str(generation) + "世", "age_start": 14, "born_day": int(sim.state["day"]), "government": 38, "military": 35, "diplomacy": 42, "education": "government"}, {"id": generation * 2 + 1, "name": "罗恩" + str(generation) + "世", "age_start": 12, "born_day": int(sim.state["day"]), "government": 33, "military": 46, "diplomacy": 36, "education": "military"}]
	court["successor"] = generation * 2
	report(sim, "新君继位", "%s传位于%s，合法性 %d，领地与国策继续执行。" % [previous["name"], heir["name"], legitimacy], -1, "已完成", true)


static func income(sim, city_id: int, result: Dictionary) -> Dictionary:
	if not sim.owned(city_id):
		return result
	var court: Dictionary = sim.state["court"]
	var person = governor(sim, city_id)
	var finance = post(sim, "finance")
	var agriculture = post(sim, "agriculture")
	var tax_multiplier = 1.0
	if not person.is_empty():
		tax_multiplier += float(person["government"]) / 500.0
		var loss = float(100 - int(person["integrity"])) / 500.0
		tax_multiplier -= loss * (.5 if "accounts" in court["reforms"] else 1.0)
		result["food"] += int(person["economy"]) / 15
		result["gold"] += int(person["economy"]) / 15
	if not finance.is_empty():
		tax_multiplier += float(finance["economy"]) / 600.0
	if "accounts" in court["reforms"]:
		tax_multiplier += .1
	var old_tax = int(result["tax"])
	if str(sim.state.get("policy", "")) == "trade":
		tax_multiplier *= .9
	result["tax"] = int(old_tax * tax_multiplier)
	result["gold"] += int(result["tax"]) - old_tax
	var farms = sim.building_level(city_id, "farm")
	result["food"] += farms * (int(config(sim, city_id)["waterworks"]) * 2 + (4 if "irrigation" in court["reforms"] else 0))
	if not agriculture.is_empty():
		result["food"] += farms * (int(agriculture["economy"]) / 20)
	if person.get("specialty", "") == "精通农事":
		result["food"] += farms * 2
	if person.get("specialty", "") == "熟悉海贸":
		result["gold"] += sim.building_level(city_id, "shipyard") * 4
	if "naval" in court["reforms"]:
		result["gold"] += sim.building_level(city_id, "shipyard") * 8
	result["gold"] += maxi(0, int(court["ruler"]["government"]) - 45) / 15
	var penalty = int(config(sim, city_id).get("disrupted_until", 0)) > int(sim.state["day"])
	if penalty:
		result["food"] = int(result["food"] * .7) if int(result["food"]) > 0 else result["food"]
		result["gold"] = int(result["gold"] * .85)
	return result


static func speed(sim, city_id: int, training: bool = false) -> float:
	var person = governor(sim, city_id)
	var bonus = 0.0
	if not person.is_empty():
		bonus += float(person["command"] if training else person["government"]) / 400.0
		if person["specialty"] == ("严整军纪" if training else "营造能手"):
			bonus += .1
	if training:
		var marshal = post(sim, "marshal")
		bonus += float(marshal.get("command", 0)) / 600.0
	elif "roads" in sim.state["court"]["reforms"]:
		bonus += .1
	if not training and sim.state.get("policy", "") == "development":
		bonus += .1
	return 1.0 + bonus


static func army_bonus(sim) -> float:
	return 1.0 + float(post(sim, "marshal").get("command", 0)) / 800.0 + float(maxi(0, int(sim.state["court"]["ruler"]["military"]) - 40)) / 500.0


static func daily(sim) -> void:
	var court: Dictionary = sim.state["court"]
	var day = int(sim.state["day"])
	if int(court["last_day"]) == day:
		return
	court["last_day"] = day
	for city_id in range(sim.state["cities"].size()):
		var settings = config(sim, city_id)
		settings["spent"] = 0
		if not sim.owned(city_id):
			settings["governor"] = -1
			settings["strategy"] = "manual"
			continue
		if settings["strategy"] != "manual":
			automate(sim, city_id)
	var salary = 0
	for person in court["officials"]:
		if assignment(sim, int(person["id"])) == "候任":
			continue
		salary += 3 * int(person["rank"])
		person["experience"] += 1
		if day % 7 == 0 and int(sim.state["resources"]["gold"]) >= salary:
			person["loyalty"] = mini(100, int(person["loyalty"]) + 1)
		if int(person["experience"]) >= 30 * int(person["rank"]) and int(person["rank"]) < 3:
			person["experience"] = 0
			person["rank"] += 1
			for key in ["government", "economy", "command"]:
				person[key] = mini(100, int(person[key]) + 3)
			report(sim, "官员晋升", person["name"] + "治理有功，能力各提高 3，俸禄增加。")
	var paid = mini(salary, int(sim.state["resources"]["gold"]))
	sim.state["resources"]["gold"] -= paid
	court["last_salary"] = paid
	if paid < salary:
		for person in court["officials"]:
			if assignment(sim, int(person["id"])) != "候任":
				person["loyalty"] = maxi(0, int(person["loyalty"]) - 2)
		if day % 7 == 0:
			report(sim, "俸禄拖欠", "国库不足，任职官员忠诚下降。", -1, "待改善")
	if day % 7 == 0:
		for heir in court["heirs"]:
			var subject = str(heir["education"])
			heir[subject] = mini(100, int(heir[subject]) + 1)
	var reform: Dictionary = court["reform"]
	if not reform.is_empty() and day >= int(reform["finish"]):
		close_report(sim, int(reform.get("report", -1)))
		var id = str(reform["id"])
		if id in REFORMS and id not in court["reforms"]:
			court["reforms"].append(id)
			report(sim, "改革完成", REFORMS[id]["name"] + "正式生效。", -1, "已完成", true)
		court["reform"] = {}
	for project in court["projects"].duplicate():
		if day < int(project["finish"]):
			continue
		complete_project(sim, project)
		court["projects"].erase(project)
	advance_diplomacy(sim)
	if day % 21 == 0:
		start_flood(sim)
	if day % 28 == 0:
		start_audit(sim)
		refresh_candidates(sim)
	if age(sim, court["ruler"]) >= 70:
		succession(sim)
	if day % 7 == 0:
		check_disloyalty(sim)


static func refresh_candidates(sim) -> void:
	var people: Array = sim.state["court"]["officials"]
	if people.filter(func(p): return not p["recruited"]).size() >= 6:
		return
	var first = ["艾文", "米拉", "西娅", "罗文", "莉娜", "达伦", "诺拉", "凯恩"]
	var last = ["榆湾", "银溪", "松岗", "白岩", "长堤", "麦田", "石桥", "海岬"]
	for index in range(2):
		var id = people.size()
		people.append({"id": id, "name": "%s·%s%d" % [first[id % first.size()], last[(id / first.size()) % last.size()], id / 64 + 1], "government": 38 + (id * 17) % 51, "economy": 35 + (id * 23 + 11) % 56, "command": 32 + (id * 19 + 7) % 58, "integrity": 40 + (id * 13 + 9) % 59, "loyalty": 60 + (id * 7) % 35, "specialty": SPECIALTIES[id % SPECIALTIES.size()], "experience": 0, "rank": 1, "recruited": false})
	report(sim, "人才来投", "两名新人才进入在野名册，可前往朝廷招募。")


static func plan(sim, city_id: int) -> Array:
	var settings = config(sim, city_id)
	var types = {"agriculture": ["farm", "village", "housing", "hall"], "commerce": ["market", "housing", "shipyard", "hall"], "frontier": ["farm", "walls", "barracks", "hall"], "settlement": ["village", "farm", "lumber", "housing", "hall"]}.get(settings["strategy"], [])
	var result: Array = []
	for type in types:
		if type == "shipyard" and not (sim.state["cities"][city_id].get("coastal", false) or sim.state["cities"][city_id].get("river_access", false)):
			continue
		var level = sim.building_level(city_id, type)
		if level >= 3:
			continue
		if type != "hall" and level + 1 > sim.building_level(city_id, "hall") + 1:
			continue
		result.append({"type": type, "level": level + 1, "cost": sim.construction_cost(type, level + 1)})
	result.sort_custom(func(a, b): return int(a["level"]) < int(b["level"]))
	return result


static func automate(sim, city_id: int) -> void:
	var settings = config(sim, city_id)
	var person = governor(sim, city_id)
	settings["plan"] = plan(sim, city_id)
	if person.is_empty():
		settings["last"] = "等待任命太守。"
		return
	var city: Dictionary = sim.state["cities"][city_id]
	if not city["jobs"].is_empty():
		settings["last"] = "等待本城工程或训练完成。"
		return
	if int(sim.state["resources"]["food"]) < int(settings["reserve_food"]):
		settings["last"] = "国库粮食低于储备下限，暂停自动支出。"
		return
	if int(settings["daily_budget"]) == 0:
		settings["last"] = "每日预算为零。"
		return
	for item in settings["plan"]:
		var cost: Dictionary = item["cost"]
		if int(cost["gold"]) > int(settings["daily_budget"]) or int(sim.state["resources"]["gold"]) - int(cost["gold"]) < 100 or not sim.affordable(cost):
			continue
		var type = str(item["type"])
		var before = int(sim.state["resources"]["gold"])
		for lot_id in range(city["lots"].size()):
			if city["lots"][lot_id]["type"] == type and int(city["lots"][lot_id]["level"]) == int(item["level"]) - 1:
				if sim.construct(city_id, lot_id, type).is_empty():
					delegated_result(sim, city_id, type, before)
					return
		if int(item["level"]) > 1:
			continue
		for position in sim.Land.INITIAL_POSITIONS:
			var point = Vector2(float(position[0]), float(position[1]))
			if sim.Land.construction_error(city, type, point).is_empty():
				if sim.place_building(city_id, type, point, 0).is_empty():
					delegated_result(sim, city_id, type, before)
					return
		settings["last"] = "预定位置尚不能建设，请先伐木、拓建或手动规划。"
	if settings["strategy"] == "frontier" and sim.unit_count(city["units"]) < int(settings["recruit_limit"]) and int(sim.state["resources"]["food"]) >= int(settings["reserve_food"]) + 6 and int(settings["daily_budget"]) >= 18 and int(sim.state["resources"]["gold"]) >= 118:
		if sim.recruit(city_id, "militia").is_empty():
			settings["spent"] = 18
			settings["last"] = "按驻军上限征募一支民兵，支出 18 金。"
			return
	if settings["last"] != "预定位置尚不能建设，请先伐木、拓建或手动规划。":
		settings["last"] = "预算、资源或等级条件不足，等待下一日。"


static func delegated_result(sim, city_id: int, type: String, before: int) -> void:
	var settings = config(sim, city_id)
	settings["spent"] = before - int(sim.state["resources"]["gold"])
	settings["last"] = "已安排%s，支出 %d 金。" % [sim.BUILDINGS[type]["name"], int(settings["spent"])]
	var report_id = report(sim, "委任执行", settings["last"], city_id, "施工中")
	var jobs: Array = sim.state["cities"][city_id]["jobs"]
	if not jobs.is_empty():
		jobs[-1]["court_report"] = report_id


static func start_flood(sim) -> void:
	var choices: Array = []
	for city_id in range(sim.state["cities"].size()):
		if sim.owned(city_id) and (sim.state["cities"][city_id].get("river_access", false) or sim.state["cities"][city_id].get("coastal", false)):
			choices.append(city_id)
	if choices.is_empty():
		return
	var city_id = int(choices[(int(sim.state["day"]) / 21) % choices.size()])
	sim.queue_event({"id": "flood_%d" % int(sim.state["day"]), "type": "flood", "city": city_id, "title": "河汛预警", "detail": sim.state["cities"][city_id]["name"] + "连续降雨，三日后将迎来洪峰。水利、太守能力与应急措施影响结果。", "choices": [{"id": "reinforce", "name": "加固堤防", "detail": "投入 80 金、40 木，大幅降低损失。"}, {"id": "evacuate", "name": "疏散居民", "detail": "投入 30 粮，保护人口，生产仍可能受损。"}, {"id": "wait", "name": "依靠现有设施", "detail": "依靠水利、改革和太守组织应对。"}]})


static func start_audit(sim) -> void:
	for city_id in range(sim.state["cities"].size()):
		var person = governor(sim, city_id)
		if not person.is_empty() and int(person["integrity"]) < 65:
			sim.queue_event({"id": "audit_%d" % int(sim.state["day"]), "type": "audit", "city": city_id, "title": "地方账目疑云", "detail": sim.state["cities"][city_id]["name"] + "出现税款短缺，需要调查官员账目。", "choices": [{"id": "investigate", "name": "派员核查", "detail": "投入 60 金，两日后核查并追缴亏空。"}, {"id": "dismiss", "name": "暂缓核查", "detail": "保留国库，地方生产与税收短期受影响。"}]})
			return


static func resolve(sim, event: Dictionary, choice: String) -> String:
	var city_id = int(event.get("city", -1))
	if not sim.owned(city_id):
		report(sim, "地方事件终止", "涉事城池已易主。", city_id, "已结束")
		return ""
	var kind = str(event["type"])
	var cost: Dictionary = {}
	if kind == "flood":
		cost = {"gold": 80, "wood": 40} if choice == "reinforce" else ({"food": 30} if choice == "evacuate" else {})
	elif kind == "audit":
		cost = {"gold": 60} if choice == "investigate" else {}
	if not sim.affordable(cost):
		return "所选方案物资不足，请选择其他方案。"
	sim.pay(cost)
	var report_id = report(sim, event["title"], "命令已下达，将在%d日后结算并呈报。" % (3 if kind == "flood" else 2), city_id, "执行中")
	sim.state["court"]["projects"].append({"kind": kind, "city": city_id, "choice": choice, "official": int(config(sim, city_id)["governor"]), "finish": int(sim.state["day"]) + (3 if kind == "flood" else 2), "report": report_id})
	return ""


static func complete_project(sim, project: Dictionary) -> void:
	var city_id = int(project["city"])
	close_report(sim, int(project.get("report", -1)), "已完成" if sim.owned(city_id) else "已终止")
	if not sim.owned(city_id):
		report(sim, "地方工程终止", "城池已经易主。", city_id, "已结束")
		return
	var settings = config(sim, city_id)
	var city: Dictionary = sim.state["cities"][city_id]
	var kind = str(project["kind"])
	if kind == "waterworks":
		settings["waterworks"] = mini(3, int(settings["waterworks"]) + 1)
		report(sim, "水利工程竣工", "本城水利达到%d级，农田增产、防洪能力提高。" % int(settings["waterworks"]), city_id)
	elif kind == "flood":
		var person = governor(sim, city_id)
		var granary_level = 0
		for lot in city["lots"]:
			if lot["type"] == "granary":
				granary_level += int(lot["level"])
		var protection = granary_level * 8 + int(settings["waterworks"]) * 15 + int(person.get("government", 0)) / 4
		protection += 25 if "irrigation" in sim.state["court"]["reforms"] else 0
		protection += 20 if person.get("specialty", "") == "善治水" else 0
		protection += 55 if project["choice"] == "reinforce" else 0
		var damage = maxi(0, 90 - protection)
		var population_loss = 0 if project["choice"] == "evacuate" else mini(maxi(0, int(city["population"]) - 100), damage * 2)
		city["population"] -= population_loss
		city["loyalty"] = maxi(0, int(city["loyalty"]) - damage / 12)
		if damage > 20:
			settings["disrupted_until"] = int(sim.state["day"]) + 5
		report(sim, "洪峰已过", "人口损失 %d，防洪能力 %d；%s。" % [population_loss, protection, "生产受损五日" if damage > 20 else "生产恢复正常"], city_id, "已完成", true)
	elif kind == "audit":
		var person = official(sim, int(project.get("official", -1)))
		if project["choice"] == "investigate" and not person.is_empty():
			var recovered = (100 - int(person["integrity"])) * 3
			sim.state["resources"]["gold"] += recovered
			person["integrity"] = mini(100, int(person["integrity"]) + 15)
			person["loyalty"] = maxi(0, int(person["loyalty"]) - 5)
			report(sim, "核查结案", "追缴 %d 金，涉事官员清廉提高 15、忠诚下降 5。" % recovered, city_id)
		else:
			settings["disrupted_until"] = int(sim.state["day"]) + 5
			report(sim, "账目案归档", "地方生产与税收受影响五日。", city_id)


static func nation_alive(sim, nation: String) -> bool:
	return nation in sim.state["trade"]["nations"] and sim.state["cities"].any(func(c): return c["owner"] == nation)


static func profile(sim, nation: String) -> Dictionary:
	var profiles: Dictionary = sim.state["court"]["profiles"]
	if not profiles.has(nation):
		var index = absi(nation.hash())
		profiles[nation] = {"personality": PERSONALITIES[index % PERSONALITIES.size()], "credit": 50 + index % 45, "risk": 25 + index % 60, "generation": 1}
	return profiles[nation]


static func treaty(sim, nation: String) -> Dictionary:
	return sim.state["court"]["treaties"].get(nation, {})


static func protected_nation(sim, nation: String) -> bool:
	var pact = treaty(sim, nation)
	var day = int(sim.state["day"])
	return int(pact.get("truce_until", 0)) > day or int(pact.get("defense_until", 0)) > day or bool(pact.get("vassal", false))


static func treaty_error(sim, nation: String, kind: String) -> String:
	if not nation_alive(sim, nation):
		return "该国已失去领地，无法缔约。"
	if sim.state["orders"].any(func(o): return o.get("status", "done") in ["marching", "battle"] and ((bool(o.get("ai_enemy", false)) and str(o.get("owner", "")) == nation) or (not bool(o.get("ai_enemy", false)) and sim.state["cities"][int(o["target"])]["owner"] == nation))):
		return "双方军队正在行军或交战，请先结束军事行动。"
	var pact = treaty(sim, nation)
	var day = int(sim.state["day"])
	var score = sim.diplomacy_score(nation) + maxi(0, int(sim.state["court"]["ruler"]["diplomacy"]) - 40) / 10
	var credit = int(profile(sim, nation)["credit"])
	match kind:
		"truce":
			if int(pact.get("truce_until", 0)) > day:
				return "停战协议仍在生效。"
			if score < 10:
				return "停战需要关系达到 10。"
		"defense":
			if int(pact.get("defense_until", 0)) > day:
				return "共同防御协议仍在生效。"
			if score < 40 + maxi(0, 70 - credit) / 2:
				return "共同防御需要有效关系 %d，低信用国家要求更高。" % (40 + maxi(0, 70 - credit) / 2)
		"vassal":
			if pact.get("vassal", false):
				return "该国已是附庸。"
			var own = sim.state["cities"].filter(func(c): return c["owner"] == "player").size()
			var other = sim.state["cities"].filter(func(c): return c["owner"] == nation).size()
			var own_power = 0.0
			var other_power = 0.0
			for city in sim.state["cities"]:
				if city["owner"] == "player":
					own_power += sim.power(city["units"])
				elif city["owner"] == nation:
					other_power += sim.power(city["units"])
			if score < 60 or own < other * 2 or own_power < other_power * 1.4:
				return "附庸需要关系 60、领地至少为对方两倍，驻军战力至少为对方 1.4 倍。"
		_:
			return "条约类型无效。"
	var cost = {"truce": 100, "defense": 180, "vassal": 300}[kind]
	if not sim.affordable({"gold": cost}):
		return "缔约金币不足，需要 %d 金。" % cost
	return ""


static func sign_treaty(sim, nation: String, kind: String) -> String:
	var error = treaty_error(sim, nation, kind)
	if not error.is_empty():
		return error
	sim.pay({"gold": {"truce": 100, "defense": 180, "vassal": 300}[kind]})
	if not sim.state["court"]["treaties"].has(nation):
		sim.state["court"]["treaties"][nation] = {}
	var pact: Dictionary = sim.state["court"]["treaties"][nation]
	if kind == "vassal":
		pact["vassal"] = true
	else:
		pact["truce_until" if kind == "truce" else "defense_until"] = int(sim.state["day"]) + (30 if kind == "truce" else 60)
	report(sim, "外交条约签订", "与%s签订%s。" % [sim.owner_name(nation), {"truce": "三十日停战协议", "defense": "六十日共同防御协议", "vassal": "附庸协议"}[kind]], -1, "已完成", true)
	return ""


static func advance_diplomacy(sim) -> void:
	var day = int(sim.state["day"])
	var court: Dictionary = sim.state["court"]
	court["last_tribute"] = 0
	for nation in sim.state["trade"]["nations"]:
		if not nation_alive(sim, nation):
			continue
		var nation_profile = profile(sim, nation)
		if day % 120 == 0:
			nation_profile["generation"] += 1
			nation_profile["personality"] = PERSONALITIES[(absi(nation.hash()) + int(nation_profile["generation"])) % PERSONALITIES.size()]
			report(sim, "外国君主更替", sim.owner_name(nation) + "新君即位，外交倾向变为" + nation_profile["personality"] + "。")
		if day % 14 == 0 and nation in sim.state["trade_routes"]:
			sim.state["diplomacy"][nation] = mini(100, sim.diplomacy_score(nation) + (2 if nation_profile["personality"] in ["重商务实", "重信友善"] else 1))
		var pact = treaty(sim, nation)
		for key in ["truce_until", "defense_until"]:
			if int(pact.get(key, 0)) > 0 and day >= int(pact[key]):
				pact[key] = 0
				report(sim, "条约到期", sim.owner_name(nation) + "的" + ("停战" if key == "truce_until" else "共同防御") + "协议已到期。")
		if pact.get("vassal", false):
			var count = sim.state["cities"].filter(func(c): return c["owner"] == nation).size()
			var treasury: Dictionary = sim.state["trade"]["nations"][nation]
			var tribute = mini(count * 5, int(treasury["gold"]))
			treasury["gold"] -= tribute
			sim.state["resources"]["gold"] += tribute
			court["last_tribute"] += tribute


static func aggression(sim, nation: String) -> float:
	var p = profile(sim, nation)
	var factor = {"审慎守成": 1.5, "重商务实": 1.35, "尚武扩张": 1.0, "重信友善": 1.6}[p["personality"]]
	var food = int(sim.state["trade"]["nations"].get(nation, {}).get("stock", {}).get("food", 100))
	return factor - (.15 if food < 40 else 0.0) - (float(p["risk"]) - 50.0) / 200.0


static func support_defense(sim, city_id: int, enemy: String) -> void:
	for nation in sim.state["court"]["treaties"]:
		var pact = treaty(sim, nation)
		if nation == enemy or not nation_alive(sim, nation) or int(pact.get("defense_until", 0)) <= int(sim.state["day"]):
			continue
		var treasury: Dictionary = sim.state["trade"]["nations"][nation]
		if int(treasury["gold"]) >= 80:
			treasury["gold"] -= 80
			sim.add_unit(sim.state["cities"][city_id]["units"], "militia", 1, 2)
			report(sim, "盟国履约援助", sim.owner_name(nation) + "提供两支民兵援助边境。", city_id)
			return


static func check_disloyalty(sim) -> void:
	for city_id in range(sim.state["cities"].size()):
		var person = governor(sim, city_id)
		if person.is_empty() or int(person["loyalty"]) >= 25:
			continue
		var city: Dictionary = sim.state["cities"][city_id]
		if int(city["loyalty"]) < 35:
			var former = str(sim.WORLD["regions"][city_id]["owner"])
			if former == "player":
				former = str(sim.WORLD["factions"][1]["id"])
			city["owner"] = former
			city["jobs"] = []
			unassign(sim, int(person["id"]))
			person["recruited"] = false
			report(sim, "太守叛离", person["name"] + "携低民心城池投向" + sim.owner_name(former) + "。", city_id, "已发生", true)
			sim.normalize_capitals(sim.state["cities"])
		else:
			unassign(sim, int(person["id"]))
			person["recruited"] = false
			report(sim, "官员离任", person["name"] + "因忠诚过低离开朝廷。", city_id, "已发生")


static func battle_result(sim, battle: Dictionary, enemy: String) -> void:
	var city_id = int(battle["target"])
	var won = bool(battle["won"])
	if (won and not bool(battle.get("ai_enemy", false))) or (not won and bool(battle.get("ai_enemy", false))):
		for job in sim.state["cities"][city_id]["jobs"]:
			close_report(sim, int(job.get("court_report", -1)), "因城池易主终止")
		config(sim, city_id)["governor"] = -1
		config(sim, city_id)["strategy"] = "manual"
	chronicle(sim, "%s%s。" % [sim.state["cities"][city_id]["name"], "战役获胜" if won else "战役失利"])
	var ruler: Dictionary = sim.state["court"]["ruler"]
	ruler["prestige"] = clampi(int(ruler["prestige"]) + (3 if won else -2), 0, 100)
	var order = sim.order_by_id(int(battle["order_id"]))
	var commander = official(sim, int(order.get("general", {}).get("official", -1)))
	if not commander.is_empty():
		commander["experience"] += 5
	if won and enemy != "player" and nation_alive(sim, enemy):
		sim.state["court"]["prisoners"].append({"id": int(battle["order_id"]), "nation": enemy, "name": sim.owner_name(enemy) + "军官"})
	if not sim.owned(city_id):
		config(sim, city_id)["governor"] = -1
		config(sim, city_id)["strategy"] = "manual"
