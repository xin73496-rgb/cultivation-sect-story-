class_name SectNavigation
extends RefCounted

const DIRECTIONS := [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]
const CACHE_LIMIT := 1024

var world: SectWorld
var iso: SectIso
var grid := AStarGrid2D.new()
var generation := 0
var paths: Dictionary = {}
var entrances: Dictionary = {}
var requests := 0
var searches := 0
var failed := 0

func _init(map: SectWorld, projection: SectIso) -> void:
	world = map
	iso = projection

func rebuild(buildings: Dictionary) -> void:
	grid.region = world.bounds()
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	var weights: Dictionary = world.data.world["walk_weight"]
	for y in range(world.size.y):
		for x in range(world.size.x):
			var cell := Vector2i(x,y)
			var kind := world.terrain(cell)
			var blocked := not weights.has(kind)
			var id := int(world.occupied.get(cell,0))
			if id > 0:
				var building: SectBuilding = buildings[id]
				blocked = not building.definition["walkable"]
				if not blocked:
					kind = building.kind
			var nav_cell := iso.to_nav(cell)
			grid.set_point_solid(nav_cell,blocked)
			if not blocked:
				grid.set_point_weight_scale(nav_cell,float(weights[kind]))
	paths.clear()
	entrances.clear()
	generation += 1

func is_open(cell: Vector2i) -> bool:
	var at := iso.to_nav(cell)
	return grid.region.has_point(at) and not grid.is_point_solid(at)

func route(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not is_open(from) or not is_open(to):
		return []
	requests += 1
	var key := Vector4i(from.x,from.y,to.x,to.y)
	if not paths.has(key):
		if paths.size() >= CACHE_LIMIT:
			paths.clear()
		paths[key] = _search(from,to)
	return paths[key].duplicate()

func route_around(from: Vector2i, to: Vector2i, obstruction: Vector2i) -> Array[Vector2i]:
	if obstruction == from or obstruction == to or not is_open(obstruction):
		return []
	if not is_open(from) or not is_open(to):
		return []
	requests += 1
	var point := iso.to_nav(obstruction)
	grid.set_point_solid(point,true)
	var detour := _search(from,to)
	grid.set_point_solid(point,false)
	return detour

func _search(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	searches += 1
	var cells: Array[Vector2i] = []
	for point in grid.get_id_path(iso.to_nav(from),iso.to_nav(to)):
		cells.append(iso.from_nav(point))
	if cells.is_empty():
		failed += 1
	return cells

func reachable_entry(area: Rect2i, from: Array[Vector2i]) -> bool:
	if entrances.has(area):
		return entrances[area]
	if entrances.size() >= CACHE_LIMIT:
		entrances.clear()
	var connected := _entry_search(area,from)
	entrances[area] = connected
	return connected

func _entry_search(area: Rect2i, seeds: Array[Vector2i]) -> bool:
	var exits: Dictionary = {}
	for cell in world.perimeter(area):
		if is_open(cell):
			exits[cell] = true
	if exits.is_empty():
		return false
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = []
	for seed in seeds:
		if is_open(seed) and not area.has_point(seed):
			seen[seed] = true
			queue.append(seed)
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		if exits.has(cell):
			return true
		for direction in DIRECTIONS:
			var next: Vector2i = cell + direction
			if not seen.has(next) and not area.has_point(next) and is_open(next):
				seen[next] = true
				queue.append(next)
	return false
