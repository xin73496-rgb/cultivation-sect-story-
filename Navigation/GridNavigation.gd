class_name SectNavigation
extends RefCounted

var world: SectWorld
var iso: SectIso
var grid := AStarGrid2D.new()
var generation := 0

func _init(map: SectWorld, projection: SectIso) -> void:
	world = map
	iso = projection

func rebuild(buildings: Dictionary) -> void:
	grid.region = world.bounds()
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for y in range(world.size.y):
		for x in range(world.size.x):
			var cell := Vector2i(x, y)
			var kind := world.terrain(cell)
			var weights: Dictionary = world.data.world["walk_weight"]
			var blocked := not weights.has(kind)
			var id := int(world.occupied.get(cell, 0))
			if id > 0:
				var building: SectBuilding = buildings[id]
				blocked = not building.definition["walkable"]
				if not blocked:
					kind = building.kind
			var nav_cell := iso.to_nav(cell)
			grid.set_point_solid(nav_cell, blocked)
			if not blocked:
				grid.set_point_weight_scale(nav_cell, float(weights[kind]))
	generation += 1

func is_open(cell: Vector2i) -> bool:
	var at := iso.to_nav(cell)
	return grid.region.has_point(at) and not grid.is_point_solid(at)

func route(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var route_cells: Array[Vector2i] = []
	if not is_open(from) or not is_open(to):
		return route_cells
	for point in grid.get_id_path(iso.to_nav(from), iso.to_nav(to)):
		route_cells.append(iso.from_nav(point))
	return route_cells
