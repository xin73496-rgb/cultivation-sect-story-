class_name SectIso
extends RefCounted

var half_tile: Vector2

func _init(tile_size: Vector2i) -> void:
	half_tile = Vector2(tile_size) * 0.5

func to_world(grid: Vector2) -> Vector2:
	return Vector2((grid.x - grid.y) * half_tile.x, (grid.x + grid.y) * half_tile.y)

func to_grid(world: Vector2) -> Vector2:
	return Vector2(world.x / half_tile.x + world.y / half_tile.y,
		world.y / half_tile.y - world.x / half_tile.x) * 0.5

func to_cell(world: Vector2) -> Vector2i:
	return Vector2i((to_grid(world) + Vector2(0.5, 0.5)).floor())

func to_nav(cell: Vector2i) -> Vector2i:
	return cell

func from_nav(point: Vector2i) -> Vector2i:
	return point

func diamond(world_center: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		world_center + Vector2(0, -half_tile.y), world_center + Vector2(half_tile.x, 0),
		world_center + Vector2(0, half_tile.y), world_center + Vector2(-half_tile.x, 0)
	])
