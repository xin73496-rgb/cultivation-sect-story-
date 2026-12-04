class_name SectBuilding
extends RefCounted

var id: int
var kind: String
var origin: Vector2i
var level: int
var definition: Dictionary
var area: Rect2i
var reservations: Dictionary = {}
var completed := 0

func _init(uid: int, key: String, at: Vector2i, rank: int, data: SectData) -> void:
	id = uid
	kind = key
	origin = at
	level = rank
	definition = data.buildings[kind]
	area = Rect2i(at, data.cell(definition["size"]))

func job() -> Dictionary:
	return definition.get("work", {})

func capacity() -> int:
	var work := job()
	if work.is_empty():
		return 0
	return int(work["slots"]) + int(work["extra_slots"]) * (level - 1)

func snapshot() -> Dictionary:
	return {"id": id, "kind": kind, "origin": [origin.x, origin.y],
		"level": level, "completed": completed}
