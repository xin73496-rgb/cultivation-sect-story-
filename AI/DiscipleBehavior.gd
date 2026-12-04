class_name SectBehavior
extends RefCounted

var settings: Dictionary
var construction: SectConstruction
var navigation: SectNavigation
var production: SectProduction
var rng: RandomNumberGenerator
var claims: Dictionary = {}
var attempts := 0
var assigned := 0
var task_failures := 0
var completed := 0
var detours := 0
signal task_failed(person: SectDisciple, message: String)

func _init(data: SectData, structures: SectConstruction, cycles: SectProduction,
		random: RandomNumberGenerator) -> void:
	settings = data.behavior
	construction = structures
	navigation = construction.navigation
	production = cycles
	rng = random

func tick(person: SectDisciple, dt: float, now: float) -> void:
	person.previous_position = person.position
	_update_needs(person, dt)
	person.phase += dt
	if person.target == 0:
		person.delay = maxf(0.0, person.delay - dt)
		if person.delay == 0.0:
			_decide(person)
		return

	var site: SectBuilding = construction.buildings.get(person.target)
	if site == null:
		cancel(person)
		return
	if person.path_generation != navigation.generation:
		if not navigation.is_open(person.goal) or (person.state == "MOVE" and not _reroute(person)):
			_fail(person,"工作地点已不可达")
			return
		person.path_generation = navigation.generation

	var hunger: float = person.stats["satiety"]
	var energy: float = person.stats["energy"]
	person.need_delay = maxf(0.0,person.need_delay-dt)
	if person.need_delay == 0.0 and (hunger < settings["eat_below"] or energy < settings["rest_below"]):
		person.need_delay = float(settings["need_retry_seconds"])
		if person.action != "EAT" and hunger < settings["eat_below"] and _try_job(person,"EAT"):
			return
		if person.action not in ["REST","EAT"] and energy < settings["rest_below"] and _try_job(person,"REST"):
			return
	if person.action not in ["REST", "EAT"] \
			and (hunger < settings["critical_satiety"] or energy < settings["critical_energy"]):
		cancel(person)
		return

	if person.state == "MOVE":
		_move(person,dt)
		if person.target != 0 and person.path.is_empty():
			person.state = person.action
			person.phase = 0.0
		return

	person.elapsed = minf(person.span, person.elapsed + dt)
	if person.elapsed >= person.span - 0.000001:
		if production.complete(site,person,now):
			completed += 1
			cancel(person)
		else:
			var problem := production.ledger.problem(production.recipe(site))
			_fail(person,problem if not problem.is_empty() else "任务未能完成")

func _update_needs(person: SectDisciple, dt: float) -> void:
	var needs := person.stats
	needs["satiety"] = maxf(0.0, needs["satiety"] - float(settings["satiety_decay"]) * dt)
	var drain := float(settings["energy_decay"])
	if person.state in ["WORK", "TRAIN", "CULTIVATE"]:
		drain += float(settings["extra_work_decay"])
	if person.state != "REST":
		needs["energy"] = maxf(0.0, needs["energy"] - drain * dt)
	if needs["satiety"] < settings["critical_satiety"] or needs["energy"] < settings["critical_energy"]:
		needs["mood"] = maxf(0.0, needs["mood"] - float(settings["low_need_mood_decay"]) * dt)
	if needs["mood"] < settings["low_mood"]:
		needs["loyalty"] = maxf(0.0, needs["loyalty"] - float(settings["low_mood_loyalty_decay"]) * dt)

func _decide(person: SectDisciple) -> void:
	if person.stats["satiety"] < settings["eat_below"] and _try_job(person, "EAT"):
		return
	if person.stats["energy"] < settings["rest_below"] and _try_job(person, "REST"):
		return
	if person.stats["satiety"] >= settings["critical_satiety"] and person.stats["energy"] >= settings["critical_energy"]:
		if _try_job(person, ""):
			return
	person.delay = rng.randf_range(settings["backoff_min"], settings["backoff_max"])

func _try_job(person: SectDisciple, need: String) -> bool:
	attempts += 1
	var best: SectBuilding
	var best_score := -INF
	var best_priority := false
	var best_path: Array[Vector2i] = []
	var best_slot := Vector2i.ZERO
	for site: SectBuilding in construction.buildings.values():
		var work := site.job()
		if work.is_empty() or site.reservations.size() >= site.capacity() or not production.can_start(site):
			continue
		var activity: String = work["state"]
		if not need.is_empty() and activity != need:
			continue
		if need.is_empty() and activity not in ["WORK", "CULTIVATE", "TRAIN"]:
			continue
		if work.get("assigned_only", false) and person.priority != site.kind:
			continue
		var preferred := need.is_empty() and _matches_priority(person, site, activity)
		if best_priority and not preferred:
			continue
		var bias := _preference(person, site, activity) if need.is_empty() else 0.0
		for cell in construction.world.perimeter(site.area):
			if int(claims.get(cell, person.id)) != person.id:
				continue
			var path := navigation.route(person.tile, cell)
			if path.is_empty():
				continue
			var score := bias - path.size() * float(settings["distance_penalty"])
			for neighbor in SectNavigation.DIRECTIONS:
				if claims.has(cell+neighbor) and claims[cell+neighbor] != person.id:
					score -= float(settings["crowd_weight"])
			if (preferred and not best_priority) or score > best_score:
				best = site
				best_priority = preferred
				best_score = score
				best_path = path
				best_slot = cell

	if best == null:
		return false
	cancel(person)
	assigned += 1
	claims[best_slot] = person.id
	best.reservations[person.id] = best_slot
	person.target = best.id
	person.goal = best_slot
	person.action = best.job()["state"]
	person.span = production.duration(best)
	_set_path(person, best_path)
	person.state = person.action if person.path.is_empty() else "MOVE"
	return true

func _preference(person: SectDisciple, site: SectBuilding, activity: String) -> float:
	var score := float(site.job()["weight"]) + float(settings["challenge_bonus"][activity])
	if site.kind == person.favor:
		score += float(settings["preferred_bonus"])
	var affinity := float(settings["affinity_weight"])
	for record in [[settings["root_affinity"],person.root],[settings["role_affinity"],person.role]]:
		if record[0].get(record[1],[]).has(site.kind):
			score += affinity
	var quality: String = "insight" if activity == "CULTIVATE" or site.kind in ["alchemy","herb_field"] else "physique"
	score += float(person.stats[quality])*affinity/float(settings["max_need"])
	for key in site.job().get("produce",{}):
		var fill := float(production.ledger.stock[key])/maxf(1.0,production.ledger.capacity[key])
		score += (1.0-fill)*float(settings["demand_weight"])
	return score

func _matches_priority(person: SectDisciple, site: SectBuilding, activity: String) -> bool:
	return person.priority == site.kind or (person.priority == "production" and activity == "WORK") \
		or (person.priority == "cultivation" and activity == "CULTIVATE") \
		or (person.priority == "training" and activity == "TRAIN")

func _set_path(person: SectDisciple, route: Array[Vector2i]) -> void:
	person.path = route
	if person.position.is_equal_approx(Vector2(person.tile)):
		person.path.pop_front()
	person.path_generation = navigation.generation

func _reroute(person: SectDisciple) -> bool:
	var route := navigation.route(person.tile, person.goal)
	if route.is_empty():
		return false
	_set_path(person, route)
	return true

func _move(person: SectDisciple, dt: float) -> void:
	var budget := dt * float(settings["walk_tiles_per_second"])
	var tried_detour := false
	while budget > 0.000001 and not person.path.is_empty():
		var next := person.path[0]
		var other: SectDisciple = construction.agents.get(claims.get(next,0))
		if other != null and other != person and other.state != "MOVE" and other.tile == next:
			if person.traffic_wait == 0.0 and not tried_detour:
				tried_detour = true
				var bypass := navigation.route_around(person.tile,person.goal,next)
				if not bypass.is_empty():
					_set_path(person,bypass)
					detours += 1
					continue
			person.traffic_wait += dt
			if person.traffic_wait >= settings["traffic_timeout"]:
				_fail(person,"通道拥挤，重新安排任务")
			return
		person.traffic_wait = 0.0
		var displacement := Vector2(next) - person.position
		var distance := displacement.length()
		if distance > 0.000001:
			if absf(displacement.x) > absf(displacement.y):
				person.direction = 0 if displacement.x > 0.0 else 2
			else:
				person.direction = 1 if displacement.y > 0.0 else 3
		if distance > budget:
			person.position += displacement / distance * budget
			return
		person.position = Vector2(next)
		person.tile = next
		person.path.pop_front()
		budget -= distance

func _fail(person: SectDisciple, message: String) -> void:
	task_failures += 1
	task_failed.emit(person,message)
	cancel(person)

func cancel(person: SectDisciple) -> void:
	if person.target != 0:
		var site: SectBuilding = construction.buildings.get(person.target)
		if site != null:
			site.reservations.erase(person.id)
		if claims.get(person.goal) == person.id:
			claims.erase(person.goal)
	person.state = "IDLE"
	person.action = "IDLE"
	person.target = 0
	person.path.clear()
	person.elapsed = 0.0
	person.span = 0.0
	person.phase = 0.0
	person.traffic_wait = 0.0
	person.delay = float(settings["decision_delay"])

func release_facility(site: SectBuilding) -> void:
	for id in site.reservations.keys():
		cancel(construction.agents[id])

func restore_claim(person: SectDisciple) -> bool:
	if not navigation.is_open(person.tile):
		return false
	var offset := (person.position - Vector2(person.tile)).abs()
	if offset.x > 1.0 or offset.y > 1.0 or (offset.x > 0.00001 and offset.y > 0.00001):
		return false
	if offset.length_squared() > 0.00000001 \
			and not navigation.is_open(person.tile + Vector2i((person.position - Vector2(person.tile)).sign())):
		return false
	if person.target == 0:
		return person.state == "IDLE" and person.action == "IDLE" and person.path.is_empty()
	var site: SectBuilding = construction.buildings.get(person.target)
	if site == null or person.action != site.job().get("state") or person.span <= 0.0 \
			or person.elapsed > person.span or not construction.world.perimeter(site.area).has(person.goal) \
			or site.capacity() <= site.reservations.size() or claims.has(person.goal):
		return false
	if person.state == "MOVE":
		if person.path.is_empty() or person.path.back() != person.goal:
			return false
		var previous := person.tile
		for point in person.path:
			var difference := (point - previous).abs()
			if difference.x + difference.y > 1:
				return false
			previous = point
	elif person.state != person.action or not person.path.is_empty() or person.tile != person.goal \
			or not person.position.is_equal_approx(Vector2(person.goal)):
		return false
	claims[person.goal] = person.id
	site.reservations[person.id] = person.goal
	# An edited map can invalidate a route immediately before a save. Recheck it on the next tick.
	person.path_generation = 0 if person.path.any(func(cell): return not navigation.is_open(cell)) \
		else navigation.generation
	return true
