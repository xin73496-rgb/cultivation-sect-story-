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
	if spec.get("unique", false) and count_kind(kind) > 0:
		return "宗门已有此建筑"
	var area := Rect2i(at, data.cell(spec["size"]))
	if not world.can_fit(area):
		return "地块越界、重叠或地形不可建造"
	if not spec["walkable"]:
		for person: SectDisciple in agents.values():
			var active_cell := person.tile + Vector2i((person.position - Vector2(person.tile)).sign())
			if area.has_point(person.tile) or area.has_point(active_cell):
				return "请等弟子离开施工位置"
	return ledger.problem(ledger.debit(spec["cost"]))

func build(kind: String, at: Vector2i, moment: float) -> SectBuilding:
	if not placement_problem(kind, at).is_empty():
		return null
	var spec: Dictionary = data.buildings[kind]
	if not ledger.transact(ledger.debit(spec["cost"]), "建造" + spec["name"], moment):
		return null
	var building := register(kind, at, 1, next_id)
	next_id += 1
	ledger.capacity = ledger.capacities(storage_levels())
	navigation.rebuild(buildings)
	return building

func upgrade_cost(building: SectBuilding) -> Dictionary:
	return ledger.debit(building.definition["upgrade"], building.level)

func upgrade_problem(building: SectBuilding) -> String:
	if building == null:
		return "建筑已不存在"
	if building.level >= int(building.definition["max_level"]):
		return "已达到当前最高阶"
	return ledger.problem(upgrade_cost(building))

func upgrade(building: SectBuilding, moment: float) -> bool:
	if not upgrade_problem(building).is_empty():
		return false
	if not ledger.transact(upgrade_cost(building), "升级" + building.definition["name"], moment):
		return false
	building.level += 1
	ledger.capacity = ledger.capacities(storage_levels())
	world.revision += 1
	return true

func demolition_problem(building: SectBuilding) -> String:
	if building == null:
		return "建筑已不存在"
	if count_kind(building.kind) <= int(building.definition.get("minimum_count", 0)):
		return "宗门必须保留这座设施"
	if building.definition.get("storage", false) \
			and not ledger.fits(ledger.capacities(storage_levels() - building.level)):
		return "仓库库存超过拆除后的容量"
	return ""

func demolish(building: SectBuilding, before_remove: Callable) -> bool:
	if not demolition_problem(building).is_empty():
		return false
	before_remove.call(building)
	world.mark(building.area, 0)
	buildings.erase(building.id)
	ledger.capacity = ledger.capacities(storage_levels())
	navigation.rebuild(buildings)
	return true

func snapshot() -> Dictionary:
	var items: Array = []
	for building: SectBuilding in buildings.values():
		items.append(building.snapshot())
	return {"items": items, "next_id": next_id}

func restore(record: Dictionary) -> bool:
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
		register(kind, at, level, id).completed = int(entry["completed"])
	for kind in data.buildings:
		if count_kind(kind) < int(data.buildings[kind].get("minimum_count", 0)):
			return false
	navigation.rebuild(buildings)
	return true
