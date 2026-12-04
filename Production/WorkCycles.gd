class_name SectProduction
extends RefCounted

signal settled(worker: SectDisciple, changes: Dictionary, previous_cultivation: float)

var ledger: SectLedger
var settings: Dictionary

func _init(accounts: SectLedger, data: SectData) -> void:
	ledger = accounts
	settings = data.behavior

func recipe(building: SectBuilding, at_level := 0) -> Dictionary:
	var rank := building.level if at_level <= 0 else at_level
	var work := building.job()
	var changes := ledger.debit(work.get("consume", {}))
	var outputs: Dictionary = work.get("produce", {})
	for key in outputs:
		changes[key] = int(changes.get(key, 0)) + int(outputs[key]) + rank - 1
	return changes

func duration(building: SectBuilding, at_level := 0) -> float:
	return float(building.job()["seconds"]) / level_scale(building,at_level)

func level_scale(building: SectBuilding, at_level := 0) -> float:
	var rank := building.level if at_level <= 0 else at_level
	return 1.0 + (rank - 1) * float(settings["effect_level_scale"])

func can_start(building: SectBuilding) -> bool:
	return not building.job().is_empty() and ledger.problem(recipe(building)).is_empty()

func complete(building: SectBuilding, worker: SectDisciple, now: float) -> bool:
	if worker.span <= 0.0 or building.reservations.get(worker.id) != worker.goal or worker.state != worker.action \
			or worker.elapsed + 0.000001 < worker.span or worker.position.distance_to(Vector2(worker.goal)) > 0.00001:
		return false
	var work := building.job()
	var reason := "%s · %s" % [worker.name, work["name"]]
	var changes := recipe(building)
	if not ledger.transact(changes,reason,now):
		return false
	var previous_cultivation := float(worker.stats["cultivation"])
	worker.span = 0.0
	var effects: Dictionary = work.get("effects", {})
	for key in effects:
		var amount := float(effects[key]) * level_scale(building)
		if key == "cultivation":
			amount *= 1.0 + float(worker.stats["insight"]) * float(settings["effect_insight_scale"])
			worker.stats[key] += amount
		else:
			worker.stats[key] = minf(float(settings["max_need"]), float(worker.stats[key]) + amount)
	building.completed += 1
	worker.completions += 1
	settled.emit(worker,changes,previous_cultivation)
	return true
