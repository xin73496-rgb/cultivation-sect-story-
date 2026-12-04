class_name SectDisciple
extends RefCounted

const STATES := ["IDLE", "MOVE", "WORK", "EAT", "REST", "CULTIVATE", "TRAIN"]
const LABELS := {"IDLE": "待命", "MOVE": "行进", "WORK": "工作",
	"EAT": "进食", "REST": "休息", "CULTIVATE": "修炼", "TRAIN": "训练"}

var id: int
var name: String
var age: int
var gender: String
var root: String
var role: String
var favor: String
var skin: String
var stats: Dictionary
var priority := "auto"
var tile: Vector2i
var position: Vector2
var previous_position: Vector2
var direction := 0
var phase := 0.0
var state := "IDLE"
var action := "IDLE"
var target := 0
var goal := Vector2i.ZERO
var path: Array[Vector2i] = []
var path_generation := 0
var elapsed := 0.0
var span := 0.0
var delay := 0.0
var completions := 0
var need_delay := 0.0
var traffic_wait := 0.0

func _init(uid: int, profile: Dictionary, initial: Dictionary, data: SectData) -> void:
	id = uid
	name = profile["name"]
	age = int(profile["age"])
	gender = profile["gender"]
	root = profile["root"]
	role = profile["role"]
	favor = profile["favor"]
	skin = profile["skin"]
	stats = initial.duplicate()
	stats["insight"] = float(profile["insight"])
	stats["physique"] = float(profile["physique"])
	tile = data.cell(profile["spawn"])
	position = Vector2(tile)
	previous_position = position

func progress() -> float:
	if state == action and span > 0.0:
		return clampf(elapsed / span, 0.0, 1.0)
	return 0.0

func snapshot() -> Dictionary:
	var points: Array = []
	for point in path:
		points.append([point.x, point.y])
	return {
		"id": id, "name": name, "age": age, "gender": gender, "root": root,
		"role": role, "favor": favor, "skin": skin, "stats": stats.duplicate(),
		"priority": priority, "tile": [tile.x, tile.y],
		"position": [position.x, position.y], "direction": direction, "phase": phase,
		"state": state, "action": action, "target": target, "goal": [goal.x, goal.y],
		"path": points, "elapsed": elapsed, "span": span, "delay": delay,
		"completions": completions, "need_delay": need_delay, "traffic_wait": traffic_wait
	}

static func numbers(value: Variant, length: int) -> bool:
	if not value is Array or value.size() != length:
		return false
	for number in value:
		if not (number is int or number is float) or not is_finite(float(number)):
			return false
	return true

static func from_record(record: Dictionary, data: SectData) -> SectDisciple:
	for key in ["name", "gender", "root", "role", "favor", "skin", "priority", "state", "action"]:
		if not record.get(key) is String or record[key].is_empty():
			return null
	for key in ["id", "age", "direction", "phase", "target", "elapsed", "span", "delay", "completions"]:
		if not numbers([record.get(key)], 1) or float(record[key]) < 0.0:
			return null
	if int(record["id"]) < 1 or int(record["direction"]) > 3 or not STATES.has(record["state"]) \
			or not STATES.has(record["action"]) or record["action"] == "MOVE":
		return null
	for key in ["tile", "position", "goal"]:
		if not numbers(record.get(key), 2):
			return null
	if not record.get("path") is Array or not record.get("stats") is Dictionary:
		return null
	var stats_data: Dictionary = record["stats"]
	for key in ["energy", "satiety", "mood", "loyalty", "cultivation", "physique", "insight"]:
		if not numbers([stats_data.get(key)], 1) or float(stats_data[key]) < 0.0:
			return null
		if key != "cultivation" and float(stats_data[key]) > data.behavior["max_need"]:
			return null
	var skin_exists := false
	for profile in data.game["initial"]["disciples"]:
		if profile["skin"] == record["skin"]:
			skin_exists = true
	if not skin_exists or not data.buildings.has(record["favor"]):
		return null
	var profile_data := record.duplicate()
	profile_data["insight"] = stats_data["insight"]
	profile_data["physique"] = stats_data["physique"]
	profile_data["spawn"] = record["tile"]
	var person := SectDisciple.new(int(record["id"]), profile_data, stats_data, data)
	person.priority = record["priority"]
	person.position = Vector2(record["position"][0], record["position"][1])
	person.previous_position = person.position
	person.direction = int(record["direction"])
	person.phase = float(record["phase"])
	person.state = record["state"]
	person.action = record["action"]
	person.target = int(record["target"])
	person.goal = data.cell(record["goal"])
	person.elapsed = float(record["elapsed"])
	person.span = float(record["span"])
	person.delay = float(record["delay"])
	person.completions = int(record["completions"])
	for key in ["need_delay","traffic_wait"]:
		if not numbers([record.get(key,0.0)],1) or float(record.get(key,0.0)) < 0.0:
			return null
	person.need_delay = float(record.get("need_delay",0.0))
	person.traffic_wait = float(record.get("traffic_wait",0.0))
	for point in record["path"]:
		if not numbers(point, 2):
			return null
		person.path.append(data.cell(point))
	return person
