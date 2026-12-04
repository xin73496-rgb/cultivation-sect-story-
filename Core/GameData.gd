class_name SectData
extends RefCounted
## Read-only definition registry. Runtime state belongs to the simulation.

var game: Dictionary
var buildings: Dictionary
var legacy_costs: Dictionary
var world: Dictionary
var calendar: Dictionary
var behavior: Dictionary
var resources: Dictionary

func _init() -> void:
	game = _load("res://Data/game.json")
	buildings = _load("res://Data/buildings.json")
	legacy_costs = _load("res://Data/v011_costs.json")
	world = game["world"]
	calendar = game["calendar"]
	behavior = game["behavior"]
	resources = game["resources"]

func _load(path: String) -> Dictionary:
	var parser := JSON.new()
	var status := parser.parse(FileAccess.get_file_as_string(path))
	assert(status == OK and parser.data is Dictionary, "配置解析失败 " + path)
	return parser.data

func cell(value: Array) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))

func pair(value: Vector2i) -> Array:
	return [value.x, value.y]
