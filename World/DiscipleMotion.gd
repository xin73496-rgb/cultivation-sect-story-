class_name SectDiscipleMotion
extends RefCounted
## Presentation derived from real movement, assignments and completed work.

var last_turn: Dictionary = {}
var last_work: Dictionary = {}

func clear() -> void:
	last_turn.clear()
	last_work.clear()

func complete(id: int, moment: float) -> void:
	last_work[id] = moment

func pose(game: SectSimulation, person: SectDisciple, position: Vector2, moment: float) -> Dictionary:
	var action := action_for(game,person)
	var frame := floori((person.phase+game.calendar.accumulator)*8.0)
	if person.state == "MOVE":
		var turn: Array = last_turn.get(person.id,[person.direction,-1.0])
		if turn[0] != person.direction:
			turn = [person.direction,moment]
		last_turn[person.id] = turn
		if moment-turn[1] < 0.19 and turn[1] >= 0.0:
			action = "turn"
			frame = floori((moment-turn[1])*30.0)
		elif action in ["walk","dash"]:
			var axis := position.x if person.direction in [0,2] else position.y
			if person.direction in [2,3]:
				axis = -axis
			frame = floori(fposmod(axis,1.0)*6.0)
	elif person.state == "IDLE":
		var ended := moment-float(last_work.get(person.id,-10.0))
		if ended >= 0.0 and ended < 0.48:
			action = "finish"
			frame = floori(ended*12.0)
		else:
			frame = floori((person.phase+game.calendar.accumulator)*3.0+person.id)
	return {"action":action,"frame":frame,"direction":person.direction}

static func action_for(game: SectSimulation, person: SectDisciple) -> String:
	match person.state:
		"MOVE":
			if person.traffic_wait > 0.0:
				return "idle"
			if person.action in ["EAT","REST"] and person.path.size() >= 3:
				return "dash"
			return "walk"
		"WORK":
			var site: SectBuilding = game.construction.buildings.get(person.target)
			if site == null:
				return "idle"
			var progress := person.progress()
			if progress < 0.10:
				return "prepare"
			match site.kind:
				"herb_field":
					if progress >= 0.81:
						return "harvest"
					return "water" if progress >= 0.39 else "plant"
				"lumberyard": return "carry" if progress >= 0.73 else "chop"
				"quarry": return "mine"
				"alchemy": return "brew"
			return "work"
		"EAT": return "eat"
		"TRAIN": return "train"
		"CULTIVATE": return "meditate"
		"REST": return "rest"
	return "idle"
