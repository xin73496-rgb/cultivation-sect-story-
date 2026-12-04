class_name SectSimulation
extends RefCounted
## Owns the fixed time step. UI commands and future event systems call this boundary.

signal settlement_changed
signal day_started(day: int)
signal activity(message: String)
signal map_feedback(location: Vector2, text: String, kind: String)
signal work_completed(id: int, site: int)
signal sound_cue(key: String)

var data: SectData
var world: SectWorld
var projection: SectIso
var navigation: SectNavigation
var calendar: SectCalendar
var ledger: SectLedger
var market: SectMarket
var construction: SectConstruction
var production: SectProduction
var behavior: SectBehavior
var agents: Dictionary = {}
var rng := RandomNumberGenerator.new()
var next_disciple_id := 1
var sect_name: String
var sect_level: int
var options: Dictionary
var event_state: Dictionary = {}

func _init(definitions: SectData) -> void:
	data = definitions
	options = data.game["presentation"].duplicate(true)
	world = SectWorld.new(data)
	projection = SectIso.new(data.cell(data.world["tile"]))
	navigation = SectNavigation.new(world, projection)
	calendar = SectCalendar.new(data)
	ledger = SectLedger.new(data)
	market = SectMarket.new(data,ledger)
	construction = SectConstruction.new(data, world, navigation, ledger, agents)
	production = SectProduction.new(ledger, data)
	behavior = SectBehavior.new(data,construction,production,rng)
	production.settled.connect(_work_feedback)
	behavior.task_failed.connect(_task_feedback)

func start_new() -> void:
	var start: Dictionary = data.game["initial"]
	sect_name = start["sect_name"]
	sect_level = int(start["sect_level"])
	rng.seed = int(data.world["seed"])
	world.generate(rng)
	for item in start["buildings"]:
		var level := sect_level if item["kind"] == "hall" else 1
		var at := data.cell(item["origin"])
		assert(world.can_fit(Rect2i(at, data.cell(data.buildings[item["kind"]]["size"]))))
		construction.register(item["kind"], at, level, construction.next_id)
		construction.next_id += 1
	navigation.rebuild(construction.buildings)
	for profile in start["disciples"]:
		var person := SectDisciple.new(next_disciple_id, profile, start["stats"], data)
		assert(navigation.is_open(person.tile))
		agents[person.id] = person
		next_disciple_id += 1
	ledger.capacity = ledger.capacities(construction.storage_levels())
	var funded := ledger.transact(start["resources"], "开宗物资", calendar.seconds)
	assert(funded)

func advance(real_delta: float) -> void:
	if calendar.speed == 0 or real_delta <= 0.0:
		return
	var step := float(data.calendar["fixed_step"])
	calendar.accumulator += real_delta * calendar.speed
	while calendar.accumulator + 0.000000001 >= step:
		calendar.accumulator = maxf(0.0, calendar.accumulator - step)
		var day_before := calendar.day_index()
		calendar.seconds += step
		for person: SectDisciple in agents.values():
			behavior.tick(person, step, calendar.seconds)
		if calendar.day_index() != day_before:
			day_started.emit(calendar.day_index())

func render_position(person: SectDisciple) -> Vector2:
	return person.previous_position.lerp(person.position, clampf(calendar.accumulator /
		float(data.calendar["fixed_step"]), 0.0, 1.0))

func build(kind: String, at: Vector2i) -> SectBuilding:
	var placed := construction.build(kind, at, calendar.seconds)
	if placed != null:
		settlement_changed.emit()
		activity.emit("%s已建成" % placed.definition["name"])
		map_feedback.emit(Vector2(placed.area.get_center()),"建成","building")
		map_feedback.emit(Vector2(placed.area.get_center()),describe_resources(ledger.debit(placed.base_paid),true),"cost")
		sound_cue.emit("built")
	return placed

func upgrade(id: int, expected_level := -1) -> bool:
	var site: SectBuilding = construction.buildings.get(id)
	var cost := construction.upgrade_cost(site) if site != null else {}
	if not construction.upgrade(site,calendar.seconds,expected_level):
		return false
	if site.kind == "hall":
		sect_level = site.level
	settlement_changed.emit()
	activity.emit("%s升至 %d 阶" % [site.definition["name"],site.level])
	map_feedback.emit(Vector2(site.area.get_center()),"升至 %d 阶" % site.level,"upgrade")
	map_feedback.emit(Vector2(site.area.get_center()),describe_resources(cost,true),"cost")
	sound_cue.emit("upgrade")
	return true

func demolish(id: int) -> bool:
	var site: SectBuilding = construction.buildings.get(id)
	var returned := construction.refund(site)
	if not construction.demolish(site,behavior.release_facility,calendar.seconds):
		return false
	settlement_changed.emit()
	var details := " · " + describe_resources(returned,true) if not returned.is_empty() else ""
	activity.emit("已拆除" + site.definition["name"] + details)
	return true

func expand_map(size: Vector2i) -> bool:
	if not world.expand(size):
		return false
	navigation.rebuild(construction.buildings)
	settlement_changed.emit()
	return true

func trade(action: String, lots := 1) -> bool:
	if not market.settle(action,lots,calendar.seconds):
		return false
	activity.emit("%s × %d · %s" % [market.deals[action]["label"],lots,
		describe_resources(market.quote(action,lots),true)])
	sound_cue.emit("trade")
	return true

func describe_resources(change: Dictionary, signed_values := false) -> String:
	var labels := PackedStringArray()
	for key in data.resources:
		if change.has(key):
			var count := int(change[key])
			labels.append("%s %s" % [data.resources[key]["label"],("%+d" % count) if signed_values else str(absi(count))])
	return " · ".join(labels)

func _task_feedback(worker: SectDisciple, message: String) -> void:
	map_feedback.emit(worker.position,message,"failure")

func _work_feedback(worker: SectDisciple, changes: Dictionary, previous_cultivation: float) -> void:
	work_completed.emit(worker.id,worker.target)
	var offset := Vector2.ZERO
	for key in changes:
		var gain := int(changes[key])
		if gain > 0:
			map_feedback.emit(worker.position+offset,"+%d %s" % [gain,data.resources[key]["label"]],"production")
			sound_cue.emit("gain")
		elif gain < 0:
			map_feedback.emit(worker.position+offset,"%d %s" % [gain,data.resources[key]["label"]],"cost")
		offset += Vector2(-0.40,-0.40)
	var before := rank_index(previous_cultivation)
	var after := rank_index(float(worker.stats["cultivation"]))
	if after != before:
		var title: String = data.behavior["ranks"][after]["label"]
		activity.emit("%s晋升%s" % [worker.name,title])
		map_feedback.emit(worker.position,title,"rank")
		sound_cue.emit("rank")

func task_label(person: SectDisciple) -> String:
	var site: SectBuilding = construction.buildings.get(person.target)
	if site == null:
		return SectDisciple.LABELS[person.state]
	if person.state == "MOVE":
		return "返回居所" if person.action == "REST" else "前往" + site.definition["name"]
	if site.kind == "herb_field":
		return "收获" if person.progress() > 0.82 else "种植"
	return site.job()["name"]

func valid_priority(priority: String) -> bool:
	if data.behavior["priority_labels"].has(priority):
		return true
	if not data.buildings.has(priority):
		return false
	var job: Dictionary = data.buildings[priority].get("work", {})
	return job.get("state", "") in ["WORK", "TRAIN", "CULTIVATE"]

func set_priority(id: int, priority: String) -> bool:
	var person: SectDisciple = agents.get(id)
	if person == null or not valid_priority(priority):
		return false
	if person.priority != priority:
		person.priority = priority
		if person.action not in ["EAT", "REST"]:
			behavior.cancel(person)
	return true

func rank_index(cultivation: float) -> int:
	var ranks: Array = data.behavior["ranks"]
	for index in range(ranks.size()-1,-1,-1):
		if cultivation >= ranks[index]["min"]:
			return index
	return 0

func rank_label(person: SectDisciple) -> String:
	return data.behavior["ranks"][rank_index(float(person.stats["cultivation"]))]["label"]

func cultivation_progress(person: SectDisciple) -> Dictionary:
	var value := float(person.stats["cultivation"])
	var ranks: Array = data.behavior["ranks"]
	var index := rank_index(value)
	var result := {"rank": ranks[index]["label"], "value": value, "next": "", "goal": value, "ratio": 1.0}
	if index+1 < ranks.size():
		var next: Dictionary = ranks[index+1]
		var floor_value := float(ranks[index]["min"])
		result["next"] = next["label"]
		result["goal"] = float(next["min"])
		result["ratio"] = clampf((value-floor_value)/(float(next["min"])-floor_value),0.0,1.0)
	return result

func snapshot() -> Dictionary:
	var people: Array = []
	for person: SectDisciple in agents.values():
		people.append(person.snapshot())
	return {
		"world": world.snapshot(), "construction": construction.snapshot(),
		"agents": people, "ledger": ledger.snapshot(), "calendar": calendar.snapshot(),
		"next_disciple_id": next_disciple_id, "sect_name": sect_name, "sect_level": sect_level,
		"rng_seed": str(rng.seed), "rng_state": str(rng.state),
		"options": options.duplicate(true), "event_state": event_state.duplicate(true)
	}

func restore(record: Dictionary, legacy := false) -> bool:
	if not legacy:
		if not record.get("options") is Dictionary or not record["options"].get("feedback") is bool \
				or not record.get("event_state") is Dictionary:
			return false
		var saved: Dictionary = record["options"]
		options["feedback"] = saved["feedback"]
		if saved.get("muted") is bool:
			options["muted"] = saved["muted"]
		if SectDisciple.numbers([saved.get("effects")],1):
			options["effects"] = clampi(int(saved["effects"]),0,2)
		for channel in ["music","sfx","ambience"]:
			if SectDisciple.numbers([saved.get(channel)],1):
				options[channel] = clampf(float(saved[channel]),0.0,1.0)
		event_state = record["event_state"].duplicate(true)
	for key in ["world", "construction", "ledger", "calendar"]:
		if not record.get(key) is Dictionary:
			return false
	for key in ["rng_state", "rng_seed", "sect_name"]:
		if not record.get(key) is String:
			return false
	if not record["rng_state"].is_valid_int() or not record["rng_seed"].is_valid_int() \
			or not SectDisciple.numbers([record.get("next_disciple_id"), record.get("sect_level")], 2) \
			or not record.get("agents") is Array:
		return false
	if not world.restore(record["world"]) or not construction.restore(record["construction"],legacy) \
			or not ledger.restore(record["ledger"], ledger.capacities(construction.storage_levels())) \
			or not calendar.restore(record["calendar"]):
		return false
	sect_name = record["sect_name"]
	sect_level = int(record["sect_level"])
	for building: SectBuilding in construction.buildings.values():
		if building.kind == "hall" and building.level != sect_level:
			return false
	next_disciple_id = int(record["next_disciple_id"])
	if next_disciple_id < 1:
		return false
	for entry in record["agents"]:
		if not entry is Dictionary:
			return false
		var person := SectDisciple.from_record(entry, data)
		if person == null or person.id >= next_disciple_id or agents.has(person.id) \
				or not valid_priority(person.priority) or not behavior.restore_claim(person):
			return false
		agents[person.id] = person
	rng.seed = record["rng_seed"].to_int()
	rng.state = record["rng_state"].to_int()
	return true
