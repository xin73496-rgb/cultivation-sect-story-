class_name SectProduction
extends RefCounted

var ledger: SectLedger
var settings: Dictionary

func _init(accounts: SectLedger, data: SectData) -> void:
	ledger = accounts
	settings = data.behavior

func recipe(building: SectBuilding) -> Dictionary:
	var work := building.job()
	var changes := ledger.debit(work.get("consume", {}))
	var outputs: Dictionary = work.get("produce", {})
	for key in outputs:
		changes[key] = int(changes.get(key, 0)) + int(outputs[key]) + building.level - 1
	return changes

func duration(building: SectBuilding) -> float:
	return float(building.job()["seconds"]) / level_scale(building)

func level_scale(building: SectBuilding) -> float:
	return 1.0 + (building.level - 1) * float(settings["effect_level_scale"])

func can_start(building: SectBuilding) -> bool:
	return not building.job().is_empty() and ledger.problem(recipe(building)).is_empty()

func complete(building: SectBuilding, worker: SectDisciple, now: float) -> bool:
	if worker.span <= 0.0 or building.reservations.get(worker.id) != worker.goal or worker.state != worker.action \
			or worker.elapsed + 0.000001 < worker.span or worker.position.distance_to(Vector2(worker.goal)) > 0.00001:
		return false
	var work := building.job()
	var reason := "%s · %s" % [worker.name, work["name"]]
	if not ledger.transact(recipe(building), reason, now):
		return false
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
	return true
