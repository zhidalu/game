extends RefCounted

const Court = preload("res://scripts/court_system.gd")


static func command(ui, action: String, data: Dictionary = {}) -> void:
	var error = Court.act(ui.sim, action, data)
	ui.message("命令已执行并保存。" if error.is_empty() else error)
	ui.refresh_sidebar()


static func selector(ui, parent: Node, items: Array, selected: Variant, callback: Callable) -> OptionButton:
	var control = OptionButton.new()
	control.custom_minimum_size.y = 42
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.fit_to_longest_item = false
	for item in items:
		control.add_item(str(item[1]))
		control.set_item_metadata(control.item_count - 1, item[0])
		if item[0] == selected:
			control.select(control.item_count - 1)
	parent.add_child(control)
	if callback.is_valid():
		control.item_selected.connect(func(index): callback.call(control.get_item_metadata(index)))
	return control


static func field(ui, parent: Node, title: String, value: int, maximum: int, step: int = 1) -> SpinBox:
	var line = ui.row(parent, 8)
	ui.label(line, title, 14)
	var control = SpinBox.new()
	control.min_value = 0
	control.max_value = maximum
	control.step = step
	control.value = value
	control.custom_minimum_size = Vector2(105, 40)
	control.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.add_child(control)
	return control


static func court(ui) -> void:
	selector(ui, ui.sidebar_header, [["officials", "人才与任免"], ["ruler", "君主与继承"], ["chronicle", "王朝编年史"]], ui.court_tab, func(value): ui.court_tab = value; ui.refresh_sidebar())
	match ui.court_tab:
		"officials": officials(ui)
		"ruler": ruler(ui)
		"chronicle":
			var items: Array = ui.sim.state["court"]["chronicle"]
			if items.is_empty():
				ui.note(ui.sidebar, "改革完成、战争和君主继位会记入王朝编年史。")
			for item in items.slice(0, 60):
				var body = ui.content_group(ui.sidebar, "第%d日 · 第%d代" % [int(item["day"]), int(item["generation"])])
				ui.note(body, item["text"])


static func officials(ui) -> void:
	var sim = ui.sim
	var options: Array = []
	for person in sim.state["court"]["officials"]:
		options.append([int(person["id"]), person["name"] + (" · " + Court.assignment(sim, int(person["id"])) if person["recruited"] else " · 在野")])
	selector(ui, ui.sidebar_header, options, ui.court_official, func(value): ui.court_official = int(value); ui.refresh_sidebar())
	var person = Court.official(sim, ui.court_official)
	if person.is_empty():
		return
	var body = ui.content_group(ui.sidebar, person["name"], "品阶 %d" % int(person["rank"]))
	ui.stat_line(body, "政务 / 农商", "%d / %d" % [int(person["government"]), int(person["economy"])])
	ui.stat_line(body, "统率 / 清廉", "%d / %d" % [int(person["command"]), int(person["integrity"])])
	ui.stat_line(body, "忠诚 / 履历", "%d / %d 日" % [int(person["loyalty"]), int(person["experience"])])
	ui.stat_line(body, "特长", person["specialty"])
	ui.note(body, "任职俸禄 %d 金 / 日；任职积累履历并晋升。忠诚低于25可能离任，且城池民心低于35时有叛离风险。" % (int(person["rank"]) * 3))
	if not person["recruited"]:
		ui.button(ui.sidebar_actions, "招贤 · 100 金", command.bind(ui, "hire", {"id": int(person["id"])}), true)
		return
	var positions: Array = []
	for key in Court.POSTS:
		positions.append([key, Court.POSTS[key]])
	for city_id in range(sim.state["cities"].size()):
		if sim.owned(city_id):
			positions.append([str(city_id), sim.state["cities"][city_id]["name"] + "太守"])
			positions.append(["general:" + str(city_id), sim.state["cities"][city_id]["name"] + "将领"])
	var appointment = ui.content_group(ui.sidebar, "任命预览")
	var target = selector(ui, appointment, positions, ui.court_post, Callable())
	var preview = ui.label(appointment, "", 13, Color("#b8cfae"), true)
	var update = func():
		var key = str(target.get_item_metadata(target.selected))
		ui.court_post = key
		if key in Court.POSTS:
			var attribute = "command" if key == "marshal" else "economy"
			var factor = 800.0 if key == "marshal" else 600.0
			preview.text = "预计%s提高 %.1f%%；更换任职会解除原职务。" % [{"finance": "税收效率", "agriculture": "农务支持", "marshal": "军队战力"}[key], float(person[attribute]) / factor * 100]
			if key == "agriculture":
				preview.text = "每级农田额外产粮 %d / 日；更换任职会解除原职务。" % (int(person["economy"]) / 20)
		elif key.begins_with("general:"):
			preview.text = "指挥该城军队，出征攻击额外提高 %.1f%%，战役结束增加履历5。" % (float(person["command"]) / 10.0)
		else:
			preview.text = "太守税收效率约 %+d%%，建设速度提高 %.1f%%；农商另增金币和粮食各 %d / 日。" % [int(person["government"]) / 5 - (100 - int(person["integrity"])) / 5, float(person["government"]) / 4.0 + (10 if person["specialty"] == "营造能手" else 0), int(person["economy"]) / 15]
	target.item_selected.connect(func(_index): update.call())
	update.call()
	ui.button(appointment, "确认任命", func():
		var key = str(target.get_item_metadata(target.selected))
		command(ui, "appoint", {"id": int(person["id"]), "post": key, "city": int(key.trim_prefix("general:")) if key.begins_with("general:") else (int(key) if key.is_valid_int() else -1), "general": key.begins_with("general:")})
	, true)
	ui.button(appointment, "解除当前职务", func():
		if Court.assignment(sim, int(person["id"])) == "行军将领":
			ui.message("该将领正在行军或交战，抵达友城后才能调任。")
			return
		Court.unassign(sim, int(person["id"]))
		Court.report(sim, "官员撤任", person["name"] + "转为候任。")
		sim.revision += 1
		sim.save()
		ui.refresh_sidebar()
	)
	var posts = ui.content_group(ui.sidebar, "中央任职")
	for key in Court.POSTS:
		ui.stat_line(posts, Court.POSTS[key], Court.post(sim, key).get("name", "空缺"))
	ui.stat_line(posts, "昨日实付俸禄", "%d 金" % int(sim.state["court"]["last_salary"]))


static func ruler(ui) -> void:
	var sim = ui.sim
	var court: Dictionary = sim.state["court"]
	var person: Dictionary = court["ruler"]
	var body = ui.content_group(ui.sidebar, person["name"], "第%d代 · %d岁" % [int(person["generation"]), Court.age(sim, person)])
	ui.stat_line(body, "政务 / 军事", "%d / %d" % [int(person["government"]), int(person["military"])])
	ui.stat_line(body, "外交 / 声望", "%d / %d" % [int(person["diplomacy"]), int(person["prestige"])])
	ui.stat_line(body, "合法性", "%d / 100" % int(person["legitimacy"]))
	ui.note(body, "每120游戏日增长一岁；70岁时由成年储君继位。政务提升治理收入，军事增强军力，外交有助缔约。")
	var activity = ui.content_group(ui.sidebar, "君主活动", "每七日一次 · 40金")
	for key in Court.DIRECTIONS:
		var action = ui.button(activity, Court.DIRECTIONS[key], command.bind(ui, "ruler", {"id": key}))
		action.disabled = int(sim.state["day"]) - int(person["last_action"]) < 7 or int(sim.state["resources"]["gold"]) < 40
	ui.note(activity, "研习与巡察提升政务，巡察另增各城民心2；接见提升外交并改善商约国关系；检阅提升军事。每次能力+3、声望+2。")
	for heir in court["heirs"]:
		var selected = int(court["successor"]) == int(heir["id"])
		var group = ui.content_group(ui.sidebar, heir["name"], ("储君 · " if selected else "") + "%d岁" % Court.age(sim, heir))
		ui.stat_line(group, "政务 / 军事 / 外交", "%d / %d / %d" % [int(heir["government"]), int(heir["military"]), int(heir["diplomacy"])])
		selector(ui, group, [["government", "政务教育"], ["military", "军事教育"], ["diplomacy", "外交教育"]], heir["education"], func(subject): command(ui, "educate", {"id": int(heir["id"]), "subject": subject}))
		if not selected:
			ui.button(group, "指定为储君", command.bind(ui, "successor", {"id": int(heir["id"])}))
	ui.note(ui.sidebar, "教育每七日提升对应能力1。继位承接国家，声望减半，合法性与储君能力决定交接时的民心和忠诚波动。")
	ui.button(ui.sidebar_actions, "安排禅位", ui.confirm_abdication)


static func reforms(ui) -> void:
	var current: Dictionary = ui.sim.state["court"]["reform"]
	var body = ui.content_group(ui.sidebar, "制度改革")
	if not current.is_empty():
		ui.note(body, "%s执行中，剩余 %d 日。" % [Court.REFORMS[current["id"]]["name"], maxi(0, int(current["finish"]) - int(ui.sim.state["day"]))])
	for id in Court.REFORMS:
		var reform: Dictionary = Court.REFORMS[id]
		var complete = id in ui.sim.state["court"]["reforms"]
		var group = ui.content_group(body, reform["name"], "已完成" if complete else "%d日" % int(reform["days"]))
		ui.note(group, reform["detail"])
		ui.resource_cost(group, reform)
		var action = ui.button(group, "已生效" if complete else "拨款推行", command.bind(ui, "reform", {"id": id}), not complete)
		action.disabled = complete or not current.is_empty() or not ui.sim.affordable(reform)


static func governance(ui) -> void:
	var sim = ui.sim
	if not sim.owned(ui.city_id):
		ui.note(ui.sidebar, "只能治理本国城池。")
		return
	var city_id = ui.city_id
	var settings = Court.config(sim, city_id)
	var governor = Court.governor(sim, city_id)
	var body = ui.content_group(ui.sidebar, "地方治理", governor.get("name", "太守空缺"))
	ui.note(body, "建设速度 ×%.2f，训练速度 ×%.2f。" % [Court.speed(sim, city_id), Court.speed(sim, city_id, true)])
	var options: Array = [[-1, "太守空缺"]]
	for person in sim.state["court"]["officials"]:
		if person["recruited"]:
			options.append([int(person["id"]), person["name"] + " · " + Court.assignment(sim, int(person["id"]))])
	var nominee = selector(ui, body, options, int(settings["governor"]), Callable())
	var appointment_preview = ui.label(body, "", 13, Color("#b8cfae"), true)
	var preview = func():
		var candidate = Court.official(sim, int(nominee.get_item_metadata(nominee.selected)))
		appointment_preview.text = "撤任后取消本城太守加成。" if candidate.is_empty() else "政务 %d · 农商 %d · 清廉 %d · 俸禄 %d 金/日。任命会解除其原职务。" % [int(candidate["government"]), int(candidate["economy"]), int(candidate["integrity"]), int(candidate["rank"]) * 3]
	nominee.item_selected.connect(func(_index): preview.call())
	preview.call()
	ui.button(body, "任命本城太守", func(): command(ui, "appoint", {"id": int(nominee.get_item_metadata(nominee.selected)), "city": city_id}))
	var delegation = ui.content_group(ui.sidebar, "委任与预算")
	var strategies: Array = []
	for key in Court.STRATEGIES:
		strategies.append([key, Court.STRATEGIES[key]])
	var strategy = selector(ui, delegation, strategies, settings["strategy"], Callable())
	var budget = field(ui, delegation, "每日金币预算", int(settings["daily_budget"]), 500, 10)
	var reserve = field(ui, delegation, "国库留粮下限", int(settings["reserve_food"]), 5000, 20)
	var tax = field(ui, delegation, "本城税率上限 %", int(settings["tax_limit"]), 30)
	var recruit = field(ui, delegation, "委任驻军上限", int(settings["recruit_limit"]), 50)
	ui.note(delegation, "太守每天最多安排一项建设或征兵，保留100金币应急款。支出仍消耗真实木材、铁矿和粮食。亲自治理时关闭自动安排。")
	ui.button(delegation, "保存治理方针", func(): command(ui, "delegate", {"city": city_id, "strategy": strategy.get_item_metadata(strategy.selected), "daily_budget": int(budget.value), "reserve_food": int(reserve.value), "tax_limit": int(tax.value), "recruit_limit": int(recruit.value)}), true)
	var execution = ui.content_group(ui.sidebar, "执行情况", "今日支出 %d 金" % int(settings["spent"]))
	ui.note(execution, settings["last"])
	for item in Court.plan(sim, city_id).slice(0, 4):
		ui.note(execution, "%s → %d级 · %s" % [sim.BUILDINGS[item["type"]]["name"], int(item["level"]), ui.cost_text(item["cost"])])
	var water = ui.content_group(ui.sidebar, "水利防灾", "%d / 3 级" % int(settings["waterworks"]))
	ui.note(water, "每级使本城每级农田每日额外产粮2，并降低洪灾损失。升级需120金、60木、10铁，工期四日。")
	var building = sim.state["court"]["projects"].any(func(p): return p["kind"] == "waterworks" and int(p["city"]) == city_id)
	var action = ui.button(water, "施工中" if building else "建设水利", command.bind(ui, "waterworks", {"city": city_id}))
	action.disabled = building or int(settings["waterworks"]) >= 3 or not sim.affordable({"gold": 120, "wood": 60, "iron": 10})


static func reports(ui) -> void:
	var sim = ui.sim
	ui.button(ui.sidebar_actions, "全部标为已读", command.bind(ui, "read"))
	var projects = ui.content_group(ui.sidebar, "执行中的政务")
	if sim.state["court"]["projects"].is_empty() and sim.state["court"]["reform"].is_empty():
		ui.note(projects, "暂无地方工程和待结算事件。")
	for project in sim.state["court"]["projects"]:
		var city_id = int(project["city"])
		ui.note(projects, "%s · %s · 剩余%d日" % [sim.state["cities"][city_id]["name"], {"waterworks": "水利施工", "flood": "应对洪峰", "audit": "地方核查"}.get(project["kind"], "政务"), maxi(0, int(project["finish"]) - int(sim.state["day"]))])
	var reform: Dictionary = sim.state["court"]["reform"]
	if not reform.is_empty():
		ui.note(projects, "%s · 剩余%d日" % [Court.REFORMS[reform["id"]]["name"], maxi(0, int(reform["finish"]) - int(sim.state["day"]))])
	var pending = ui.content_group(ui.sidebar, "待批奏报", "%d件" % sim.state["event_queue"].size())
	for event in sim.state["event_queue"]:
		ui.note(pending, event["title"])
	if not sim.state["event_queue"].is_empty():
		ui.button(pending, "处理待批事项", ui.show_next_event, true)
	var items: Array = sim.state["court"]["reports"]
	if items.is_empty():
		ui.note(ui.sidebar, "任免、建设委任、改革和事件结果会汇总至此。")
	for item in items.slice(0, 40):
		var body = ui.content_group(ui.sidebar, ("• " if not item["read"] else "") + item["title"], "第%d日 · %s" % [int(item["day"]), item["status"]])
		ui.note(body, item["detail"])
		var city_id = int(item["city"])
		if city_id >= 0 and city_id < sim.state["cities"].size():
			ui.button(body, "前往" + sim.state["cities"][city_id]["name"], ui.open_city.bind(city_id))


static func diplomacy(ui) -> void:
	var sim = ui.sim
	var nation = ui.diplomacy_nation
	var personality = Court.profile(sim, nation)
	var body = ui.content_group(ui.sidebar, "君主与条约")
	ui.stat_line(body, "统治倾向", personality["personality"])
	ui.stat_line(body, "信用 / 风险偏好", "%d / %d" % [int(personality["credit"]), int(personality["risk"])])
	var pact = Court.treaty(sim, nation)
	for item in [["truce", "停战协议", 100, "30日内互不进攻，需要关系10。"], ["defense", "共同防御", 180, "60日互不进攻，盟国可支援守军，需要关系40。"], ["vassal", "附庸协定", 300, "附庸每日每城贡金5，保留领土；需要关系60、两倍领地及1.4倍驻军战力。"]]:
		var kind = str(item[0])
		var group = ui.content_group(body, item[1], "%d金" % int(item[2]))
		ui.note(group, item[3])
		if kind == "vassal" and pact.get("vassal", false):
			ui.note(group, "附庸关系生效中。")
		elif kind != "vassal" and int(pact.get("truce_until" if kind == "truce" else "defense_until", 0)) > int(sim.state["day"]):
			ui.note(group, "剩余%d日。" % (int(pact["truce_until" if kind == "truce" else "defense_until"]) - int(sim.state["day"])))
		else:
			var error = Court.treaty_error(sim, nation, kind)
			var action = ui.button(group, "签订" + str(item[1]), command.bind(ui, "treaty", {"nation": nation, "kind": kind}), error.is_empty())
			action.disabled = not error.is_empty()
			if not error.is_empty():
				ui.note(group, error)
	ui.stat_line(body, "昨日附庸贡金", "%d 金" % int(sim.state["court"]["last_tribute"]))
	for prisoner in sim.state["court"]["prisoners"]:
		if prisoner["nation"] == nation:
			var group = ui.content_group(ui.sidebar, prisoner["name"])
			ui.button(group, "接受赎金 · 100金", command.bind(ui, "ransom", {"id": int(prisoner["id"])}))
