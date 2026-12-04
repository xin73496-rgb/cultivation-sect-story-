class_name SectSimulation
extends RefCounted
## Owns the fixed time step. UI commands and future event systems call this boundary.

signal settlement_changed
signal day_started(day: int)
signal activity(message: String)

var data: SectData
var world: SectWorld
var projection: SectIso
var navigation: SectNavigation
var calendar: SectCalendar
var ledger: SectLedger
var construction: SectConstruction
var production: SectProduction
var behavior: SectBehavior
var agents: Dictionary = {}
var rng := RandomNumberGenerator.new()
var next_disciple_id := 1
var sect_name: String
var sect_level: int

func _init(definitions: SectData) -> void:
	data = definitions
	world = SectWorld.new(data)
	projection = SectIso.new(data.cell(data.world["tile"]))
	navigation = SectNavigation.new(world, projection)
	calendar = SectCalendar.new(data)
	ledger = SectLedger.new(data)
	construction = SectConstruction.new(data, world, navigation, ledger, agents)
	production = SectProduction.new(ledger, data)
	behavior = SectBehavior.new(data, construction, production, rng)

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
	if calendar.speed == 0:
		return person.position
	return person.previous_position.lerp(person.position, clampf(calendar.accumulator /
		float(data.calendar["fixed_step"]), 0.0, 1.0))

func build(kind: String, at: Vector2i) -> SectBuilding:
	var placed := construction.build(kind, at, calendar.seconds)
	if placed != null:
		settlement_changed.emit()
		activity.emit("%s已建成" % placed.definition["name"])
	return placed

func upgrade(id: int) -> bool:
	var site: SectBuilding = construction.buildings.get(id)
	if not construction.upgrade(site, calendar.seconds):
		return false
	if site.kind == "hall":
		sect_level = site.level
	settlement_changed.emit()
	activity.emit("%s升至 %d 阶" % [site.definition["name"], site.level])
	return true

func demolish(id: int) -> bool:
	var site: SectBuilding = construction.buildings.get(id)
	if not construction.demolish(site, behavior.release_facility):
		return false
	settlement_changed.emit()
	activity.emit("已拆除" + site.definition["name"])
	return true

func expand_map(size: Vector2i) -> bool:
	if not world.expand(size):
		return false
	navigation.rebuild(construction.buildings)
	settlement_changed.emit()
	return true

func trade(action: String) -> bool:
	if not data.game["market"].has(action):
		return false
	var deal: Dictionary = data.game["market"][action]
	if not ledger.transact(deal["delta"], deal["label"], calendar.seconds):
		return false
	activity.emit("%s成功" % deal["label"])
	return true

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

func rank_label(person: SectDisciple) -> String:
	var result := ""
	for rank in data.behavior["ranks"]:
		if person.stats["cultivation"] >= rank["min"]:
			result = rank["label"]
	return result

func snapshot() -> Dictionary:
	var people: Array = []
	for person: SectDisciple in agents.values():
		people.append(person.snapshot())
	return {
		"world": world.snapshot(), "construction": construction.snapshot(),
		"agents": people, "ledger": ledger.snapshot(), "calendar": calendar.snapshot(),
		"next_disciple_id": next_disciple_id, "sect_name": sect_name, "sect_level": sect_level,
		"rng_seed": str(rng.seed), "rng_state": str(rng.state)
	}

func restore(record: Dictionary) -> bool:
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
	if not world.restore(record["world"]) or not construction.restore(record["construction"]) \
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
