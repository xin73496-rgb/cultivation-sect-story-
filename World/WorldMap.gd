class_name SectWorld
extends RefCounted

const TERRAIN := ["grass", "dirt", "road", "water", "rock", "tree"]

var data: SectData
var size: Vector2i
var tiles: Array[String] = []
var occupied: Dictionary = {}
var revision := 0

func _init(definitions: SectData) -> void:
	data = definitions
	size = data.cell(data.world["size"])

func bounds() -> Rect2i:
	return Rect2i(Vector2i.ZERO, size)

func terrain(at: Vector2i) -> String:
	if not bounds().has_point(at):
		return ""
	return tiles[at.y * size.x + at.x]

func _rect(array: Array) -> Rect2i:
	return Rect2i(int(array[0]), int(array[1]), int(array[2]), int(array[3]))

func generate(rng: RandomNumberGenerator) -> void:
	var layout: Dictionary = data.world["layout"]
	var creek_data: Dictionary = layout["creek"]
	var pond_data: Dictionary = layout["pond"]
	var pond_center := Vector2(pond_data["center"][0], pond_data["center"][1])
	var clearing := _rect(layout["clearing"])
	var ridge := _rect(layout["rock_ridge"])
	var paths: Array[Rect2i] = []
	for area in layout["paths"]:
		paths.append(_rect(area))
	tiles.clear()
	for y in range(size.y):
		var creek := (float(creek_data["origin"]) + float(creek_data["wave"])
			* sin(y * float(creek_data["frequency"])) + y * float(creek_data["drift"]))
		for x in range(size.x):
			var cell := Vector2i(x, y)
			var pond := Vector2(cell).distance_squared_to(pond_center)
			var clear := clearing.has_point(cell)
			var chance := rng.randf()
			var kind := "grass"
			if absf(x - creek) < creek_data["half_width"] or pond < pond_data["radius_squared"]:
				kind = "water"
			elif not clear and chance < layout["tree_chance"]:
				kind = "tree"
			elif not clear and (chance < layout["rock_chance"] or ridge.has_point(cell)):
				kind = "rock"
			elif chance > layout["dirt_threshold"] or (clear and absf(x - creek) < creek_data["bank_width"]):
				kind = "dirt"
			for path in paths:
				if path.has_point(cell):
					kind = "road"
					break
			tiles.append(kind)
	occupied.clear()
	revision += 1

func can_fit(area: Rect2i) -> bool:
	return fit_problem(area).is_empty()

func fit_problem(area: Rect2i) -> String:
	if not bounds().encloses(area):
		return "占地越过地图边界"
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var cell := Vector2i(x,y)
			if occupied.has(cell):
				return "占地与已有建筑或道路重叠"
			var kind := terrain(cell)
			if not data.world["buildable"].has(kind):
				return "%s不可施工" % {"water":"水域","rock":"岩石","tree":"树木","road":"青石路"}.get(kind,"此地形")
	return ""

func mark(area: Rect2i, building_id: int) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var at := Vector2i(x, y)
			if building_id > 0:
				occupied[at] = building_id
			else:
				occupied.erase(at)
	revision += 1

func perimeter(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		cells.append(Vector2i(x, area.end.y))
		cells.append(Vector2i(x, area.position.y - 1))
	for y in range(area.position.y, area.end.y):
		cells.append(Vector2i(area.end.x, y))
		cells.append(Vector2i(area.position.x - 1, y))
	return cells

func expand(new_size: Vector2i) -> bool:
	var maximum := data.cell(data.world["max_size"])
	if new_size == size or new_size.x < size.x or new_size.y < size.y \
			or new_size.x > maximum.x or new_size.y > maximum.y:
		return false
	var grown: Array[String] = []
	for y in range(new_size.y):
		for x in range(new_size.x):
			var at := Vector2i(x, y)
			grown.append(terrain(at) if bounds().has_point(at) else data.world["expansion_terrain"])
	size = new_size
	tiles = grown
	revision += 1
	return true

func snapshot() -> Dictionary:
	return {"size": data.pair(size), "tiles": tiles.duplicate()}

func restore(record: Dictionary) -> bool:
	if not record.get("size") is Array or record["size"].size() != 2 \
			or not record.get("tiles") is Array:
		return false
	var target := data.cell(record["size"])
	var maximum := data.cell(data.world["max_size"])
	var minimum := data.cell(data.world["size"])
	if target.x < minimum.x or target.y < minimum.y or target.x > maximum.x \
			or target.y > maximum.y or record["tiles"].size() != target.x * target.y:
		return false
	tiles.clear()
	for kind in record["tiles"]:
		if not TERRAIN.has(kind):
			return false
		tiles.append(kind)
	size = target
	occupied.clear()
	revision += 1
	return true
