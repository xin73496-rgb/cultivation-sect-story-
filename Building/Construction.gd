class_name SectConstruction
extends RefCounted

var data: SectData
var world: SectWorld
var navigation: SectNavigation
var ledger: SectLedger
var agents: Dictionary
var buildings: Dictionary = {}
var next_id := 1

func _init(definitions: SectData, map: SectWorld, nav: SectNavigation, accounts: SectLedger,
		people: Dictionary) -> void:
	data = definitions
	world = map
	navigation = nav
	ledger = accounts
	agents = people

func register(kind: String, at: Vector2i, level: int, id: int) -> SectBuilding:
	var building := SectBuilding.new(id, kind, at, level, data)
	buildings[id] = building
	world.mark(building.area, id)
	return building

func by_cell(cell: Vector2i) -> SectBuilding:
	return buildings.get(world.occupied.get(cell, 0))

func count_kind(kind: String) -> int:
	var count := 0
	for building: SectBuilding in buildings.values():
		if building.kind == kind:
			count += 1
	return count

func storage_levels() -> int:
	var sum := 0
	for building: SectBuilding in buildings.values():
		if building.definition.get("storage", false):
			sum += building.level
	return sum

func placement_problem(kind: String, at: Vector2i) -> String:
	if not data.buildings.has(kind):
		return "未知建筑"
	var spec: Dictionary = data.buildings[kind]
	var availability := build_problem(kind)
	if not availability.is_empty():
		return availability
	var area := Rect2i(at, data.cell(spec["size"]))
	var land := world.fit_problem(area)
	if not land.is_empty():
		return land
	if not spec["walkable"]:
		for person: SectDisciple in agents.values():
			var active_cell := person.tile + Vector2i((person.position - Vector2(person.tile)).sign())
			if area.has_point(person.tile) or area.has_point(active_cell):
				return "请等弟子离开施工位置"
	if spec.has("work") and not navigation.reachable_entry(area,_settlement_entries()):
		return "入口不可达，请预留与宗门相通的道路"
	return ""

func _settlement_entries() -> Array[Vector2i]:
	for building: SectBuilding in buildings.values():
		if building.kind == "hall":
			return world.perimeter(building.area)
	return []

func build_problem(kind: String) -> String:
	if not data.buildings.has(kind):
		return "未知建筑"
	var spec: Dictionary = data.buildings[kind]
	if spec.get("unique",false) and count_kind(kind) > 0:
		return "宗门已有此建筑"
	var unlock := int(spec.get("unlock_level",1))
	if unlock > _hall_level():
		return "需要宗门 %d 级" % unlock
	return ledger.problem(ledger.debit(spec["cost"]))

func _hall_level() -> int:
	for building: SectBuilding in buildings.values():
		if building.kind == "hall":
			return building.level
	return 1

func build(kind: String, at: Vector2i, moment: float) -> SectBuilding:
	if not placement_problem(kind, at).is_empty():
		return null
	var spec: Dictionary = data.buildings[kind]
	if not ledger.transact(ledger.debit(spec["cost"]), "建造" + spec["name"], moment):
		return null
	var building := register(kind, at, 1, next_id)
	building.base_paid = spec["cost"].duplicate()
	next_id += 1
	ledger.capacity = ledger.capacities(storage_levels())
	navigation.rebuild(buildings)
	return building

func upgrade_cost(building: SectBuilding) -> Dictionary:
	return ledger.debit(building.definition["upgrade"], building.level)

func upgrade_problem(building: SectBuilding, expected_level := -1) -> String:
	if building == null or buildings.get(building.id) != building:
		return "建筑已不存在"
	if expected_level >= 0 and building.level != expected_level:
		return "建筑阶数已变更，请重新查看"
	if building.level >= int(building.definition["max_level"]):
		return "已达到当前最高阶"
	return ledger.problem(upgrade_cost(building))

func upgrade(building: SectBuilding, moment: float, expected_level := -1) -> bool:
	if not upgrade_problem(building,expected_level).is_empty():
		return false
	var cost := upgrade_cost(building)
	if not ledger.transact(cost,"升级" + building.definition["name"],moment):
		return false
	for key in cost:
		building.upgrades_paid[key] = int(building.upgrades_paid.get(key,0))-int(cost[key])
	building.level += 1
	ledger.capacity = ledger.capacities(storage_levels())
	world.revision += 1
	return true

func refund(building: SectBuilding) -> Dictionary:
	if building == null:
		return {}
	var rules: Dictionary = data.game["economy"]["demolition"]
	var base_rate := _base_refund_rate(building)
	var amounts: Dictionary = {}
	for key in data.resources:
		var initial := int(building.base_paid.get(key,0))
		var upgrades := int(building.upgrades_paid.get(key,0))
		var amount := floori((initial+upgrades)*float(rules["spirit"])) if key == "spirit" \
			else floori(initial*base_rate+upgrades*float(rules["upgrades"]))
		if amount > 0:
			amounts[key] = amount
	return amounts

func _base_refund_rate(building: SectBuilding) -> float:
	var rules: Dictionary = data.game["economy"]["demolition"]
	return float(rules["road_and_decoration"] if building.kind in ["road","lantern","planter"] else rules["base"])

func refund_rule(building: SectBuilding) -> String:
	var rules: Dictionary = data.game["economy"]["demolition"]
	return "基础材料 %d%% · 升级材料 %d%% · 累计灵石 %d%%，按资源向下取整" % [
		roundi(_base_refund_rate(building)*100.0),roundi(float(rules["upgrades"])*100.0),
		roundi(float(rules["spirit"])*100.0)]

func _after_demolition(building: SectBuilding) -> Dictionary:
	var lost := building.level if building.definition.get("storage",false) else 0
	return ledger.capacities(storage_levels()-lost)

func demolition_problem(building: SectBuilding) -> String:
	if building == null or buildings.get(building.id) != building:
		return "建筑已不存在"
	if count_kind(building.kind) <= int(building.definition.get("minimum_count",0)):
		return "宗门必须保留这座设施"
	var caps := _after_demolition(building)
	if not ledger.fits(caps):
		return "仓库库存超过拆除后的容量"
	return ledger.problem(refund(building),caps)

func demolish(building: SectBuilding, before_remove: Callable, moment: float) -> bool:
	if not demolition_problem(building).is_empty():
		return false
	if not ledger.transact(refund(building),"拆除返还 · " + building.definition["name"],
			moment,_after_demolition(building)):
		return false
	before_remove.call(building)
	world.mark(building.area,0)
	buildings.erase(building.id)
	navigation.rebuild(buildings)
	return true

func snapshot() -> Dictionary:
	var items: Array = []
	for building: SectBuilding in buildings.values():
		items.append(building.snapshot())
	return {"items": items, "next_id": next_id}

func restore(record: Dictionary, legacy := false) -> bool:
	if not record.get("items") is Array or not SectDisciple.numbers([record.get("next_id")], 1):
		return false
	next_id = int(record["next_id"])
	for entry in record["items"]:
		if not entry is Dictionary or not entry.get("kind") is String \
				or not data.buildings.has(entry["kind"]) or not SectDisciple.numbers(entry.get("origin"), 2):
			return false
		if not SectDisciple.numbers([entry.get("id"), entry.get("level"), entry.get("completed")], 3):
			return false
		var kind: String = entry["kind"]
		var def: Dictionary = data.buildings[kind]
		var id := int(entry["id"])
		var level := int(entry["level"])
		var at := data.cell(entry["origin"])
		if id <= 0 or id >= next_id or buildings.has(id) or level < 1 or level > int(def["max_level"]) \
				or int(entry["completed"]) < 0 or not world.can_fit(Rect2i(at, data.cell(def["size"]))) \
				or (def.get("unique", false) and count_kind(kind) > 0):
			return false
		var building := register(kind,at,level,id)
		building.completed = int(entry["completed"])
		if legacy:
			_restore_historical_investment(building)
		else:
			if not _valid_investment(entry.get("base_paid")) or not _valid_investment(entry.get("upgrades_paid")):
				return false
			building.base_paid = entry["base_paid"].duplicate()
			building.upgrades_paid = entry["upgrades_paid"].duplicate()
	for kind in data.buildings:
		if count_kind(kind) < int(data.buildings[kind].get("minimum_count", 0)):
			return false
	navigation.rebuild(buildings)
	return true


func _valid_investment(record: Variant) -> bool:
	if not record is Dictionary:
		return false
	for key in record:
		if not data.resources.has(key) or not SectDisciple.numbers([record[key]],1) \
				or int(record[key]) < 0 or int(record[key]) != record[key] or int(record[key]) > 1000000:
			return false
	return true

func _restore_historical_investment(building: SectBuilding) -> void:
	var opening: Array = data.game["initial"]["buildings"]
	var starter := false
	if building.id <= opening.size():
		var original: Dictionary = opening[building.id-1]
		starter = original["kind"] == building.kind and data.cell(original["origin"]) == building.origin
	var cost: Dictionary = data.legacy_costs[building.kind]
	if not starter:
		building.base_paid = cost["cost"].duplicate()
	for level in range(1,building.level):
		for key in cost["upgrade"]:
			building.upgrades_paid[key] = int(building.upgrades_paid.get(key,0))+int(cost["upgrade"][key])*level
