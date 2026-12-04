extends SceneTree

var checks := 0
var failures: Array[String] = []
var data := SectData.new()
var group := ""

func _initialize() -> void:
	_initial_and_coordinates()
	_construction_and_ledger()
	_movement_and_navigation()
	_work_and_needs()
	_time()
	_saves()
	_thirty_days()
	for message in failures:
		printerr(message)
	print("SIMULATION  %d assertions, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append("%s  %s" % [group,description])

func _new_game() -> SectSimulation:
	var game := SectSimulation.new(data)
	game.start_new()
	return game

func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not _same(a[key],b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for index in range(a.size()):
			if not _same(a[index],b[index]):
				return false
		return true
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a),float(b))
	return a == b

func _initial_and_coordinates() -> void:
	group = "initial / coordinates"
	var game := _new_game()
	_expect(game.world.size == Vector2i(24,24),"24×24 land grid")
	_expect(game.construction.buildings.size() == 4,"four starter buildings")
	_expect(game.sect_level == 1 and game.agents.size() == 5,"level and five disciples")
	_expect(game.calendar.day_index() == 0,"first day")
	_expect(_same(game.ledger.stock,data.game["initial"]["resources"]),"opening resources not debited")
	_expect(game.ledger.journal.size() == 1,"only opening transaction")
	var identity := {}
	for person: SectDisciple in game.agents.values():
		identity[person.id] = true
		_expect(game.navigation.is_open(person.tile),"spawn is walkable")
	_expect(identity.size() == 5,"unique IDs")
	var terrains := {}
	for y in range(game.world.size.y):
		for x in range(game.world.size.x):
			var cell := Vector2i(x,y)
			var pixel := game.projection.to_world(Vector2(cell))
			_expect(game.projection.to_cell(pixel) == cell, "cell center round trip %s" % cell)
			_expect(game.projection.from_nav(game.projection.to_nav(cell)) == cell,"navigation transform %s" % cell)
			var inner := pixel + Vector2(7,3)
			_expect(game.projection.to_cell(inner) == cell,"diamond interior %s" % cell)
			terrains[game.world.terrain(cell)] = true
	_expect(terrains.size() == 6,"six terrain types appear on map")
	var paved_before := game.world.terrain(Vector2i(10,11))
	_expect(game.expand_map(Vector2i(28,26)),"extension interface accepts supported dimensions")
	_expect(game.world.terrain(Vector2i(10,11)) == paved_before and game.navigation.is_open(Vector2i(27,25)),
		"extension preserves old positions and adds walkable tiles")
	_expect(not game.expand_map(Vector2i(23,26)) and not game.expand_map(Vector2i(65,26)),"reject shrinking and overflow")
	var items: Array[Dictionary] = [
		{"id":"flank","grid":Rect2(3.1,0.2,.1,.1),"box":Rect2(30,0,30,48)},
		{"id":"hall","grid":Rect2(0,0,3,3),"box":Rect2(0,0,90,65)}
	]
	_expect(SectDepthOrder.calculate(items)[1]["id"] == "flank","near building flank draws in front of its roof")
	items[0]["grid"] = Rect2(-0.3,1,.1,.1)
	_expect(SectDepthOrder.calculate(items)[0]["id"] == "flank","far building flank draws behind the building")
	for kind in data.buildings:
		_expect(ResourceLoader.exists("res://Assets/Buildings/"+kind+".png"),"sprite present for "+kind)
		_expect(ResourceLoader.exists("res://Assets/Icons/building_"+kind+".png"),"icon present for "+kind)

func _construction_and_ledger() -> void:
	group = "construction / ledger"
	var game := _new_game()
	var at := Vector2i(12,7)
	var before := game.ledger.stock.duplicate()
	var field := game.build("herb_field",at)
	_expect(field != null,"place valid field")
	if field == null:
		return
	var spec: Dictionary = data.buildings["herb_field"]
	for key in spec["cost"]:
		_expect(game.ledger.stock[key] == before[key]-int(spec["cost"][key]),"exact build cost "+key)
	_expect(game.world.occupied[at] == field.id and not game.navigation.is_open(at),"register and block footprint")
	var journal_before := game.ledger.serial
	_expect(game.build("dorm",at+Vector2i.ONE) == null,"overlap prevention")
	_expect(game.build("warehouse",Vector2i(23,23)) == null,"out of bounds prevention")
	_expect(game.build("lantern",Vector2i(10,11)) == null,"occupied foot and seed terrain protected")
	_expect(game.build("lantern",Vector2i(3,3)) == null,"water unsuitable")
	_expect(game.ledger.serial == journal_before,"rejections debit nothing")
	_expect(not game.ledger.transact({"food":-1000,"wood":15},"underflow",0),"atomic insufficient inventory")
	_expect(not game.ledger.transact({"wood":10000,"food":-1},"overflow",0),"atomic capacity")
	_expect(game.ledger.stock["food"] == before["food"],"none of invalid changes written")
	_expect(game.upgrade(field.id) and field.level == 2 and field.capacity() == 3,"functional upgrade and slots")
	_expect(not game.demolish(1) and not game.demolish(2) and not game.demolish(3),"key building protection")
	_expect(game.upgrade(1) and game.sect_level == 2,"hall upgrade synchronizes sect level")
	_expect(game.demolish(field.id) and game.navigation.is_open(at) and not game.world.occupied.has(at),
		"demolition reopens grid")
	var road := game.build("road",at)
	_expect(road != null and game.navigation.is_open(at),"paved road remains traversable")
	if road != null:
		_expect(game.upgrade(road.id) and game.demolish(road.id),"road supports upgrade and removal")
	var stone_cap: int = game.ledger.capacity["stone"]
	var stone_stock: int = game.ledger.stock["stone"]
	_expect(game.ledger.transact({"stone":stone_cap-stone_stock},"capacity fixture",0),"fill warehouse")
	_expect(not game.demolish(4),"warehouse cancellation prevents overflow")
	_expect(game.ledger.transact({"stone":-150},"capacity fixture",0) and game.demolish(4),
		"capacity drops once stock fits")
	_expect(game.ledger.capacity["stone"] == data.resources["stone"]["capacity"],"capacity returns to base")
	for key in ["wood","spirit"]:
		game.ledger.transact({key:-game.ledger.stock[key]},"insufficient fixture",0)
	_expect(game.build("herb_field",at) == null and not game.upgrade(1),"insufficient build and upgrade prevented")
	_expect(not game.trade("buy_food"),"insufficient trade prevented")
	_expect(game.trade("sell_herb") and game.trade("buy_food"),"sale funds food purchase")

func _movement_and_navigation() -> void:
	group = "movement / dynamic navigation"
	var game := _new_game()
	for id in [2,3,4,5]:
		game.agents.erase(id)
	var person: SectDisciple = game.agents[1]
	person.tile = Vector2i(6,7)
	person.position = Vector2(person.tile)
	var herb := game.build("herb_field",Vector2i(16,14))
	_expect(herb != null,"fixture field built")
	if herb == null:
		return
	game.set_priority(person.id,"herb_field")
	game.advance(1.0)
	_expect(person.target == herb.id and person.state == "MOVE","priority assigned to reachable facility")
	_expect(not person.position.is_equal_approx(Vector2(person.tile)),"visible fractional movement between tiles")
	var inserted := Vector2i(-1,-1)
	for index in range(2,person.path.size()-1):
		var point := person.path[index]
		if game.construction.placement_problem("lantern",point).is_empty():
			inserted = point
			break
	_expect(inserted.x >= 0,"found empty spot in planned route")
	if inserted.x >= 0:
		var barrier := game.build("lantern",inserted)
		_expect(barrier != null and not game.navigation.is_open(inserted),"new obstruction registered")
		game.advance(0.05)
		_expect(person.target == herb.id and not person.path.has(inserted),"A* detours around built obstacle")
		for index in range(50):
			game.advance(0.10)
			_expect(game.navigation.is_open(person.tile),"disciple never steps into blocked tile")
		if barrier != null:
			_expect(game.demolish(barrier.id) and game.navigation.is_open(inserted),"removed obstacle reopens graph")

	var second := _new_game()
	for id in [2,3,4,5]:
		second.agents.erase(id)
	var disciple: SectDisciple = second.agents[1]
	second.set_priority(disciple.id,"herb_field")
	var field := second.build("herb_field",Vector2i(16,15))
	second.advance(0.90)
	if field != null and disciple.target == field.id:
		var old_goal := disciple.goal
		var blocker := second.build("lantern",old_goal)
		_expect(blocker != null,"unreached reserved stand can be blocked")
		second.advance(.05)
		_expect(disciple.target == 0 and field.reservations.is_empty() and not second.behavior.claims.has(old_goal),
			"invalidated goal cancels and frees reservation")
	else:
		_expect(false,"disciple started second route")

func _work_and_needs() -> void:
	group = "production / needs"
	var unmanned := _new_game()
	unmanned.agents.clear()
	var field := unmanned.build("herb_field",Vector2i(12,7))
	unmanned.advance(90.0)
	_expect(field != null and field.completed == 0 and unmanned.ledger.stock["herb"] == 20,
		"unmanned facility produces nothing")

	var game := _new_game()
	var herb := game.build("herb_field",Vector2i(12,7))
	var alchemy := game.build("alchemy",Vector2i(13,15))
	var training := game.build("training",Vector2i(7,15))
	_expect(herb != null and alchemy != null and training != null,"work facilities constructed")
	if herb == null or alchemy == null or training == null:
		return
	game.set_priority(1,"herb_field")
	game.set_priority(3,"alchemy")
	game.set_priority(5,"training")
	var selected: SectDisciple = game.agents[1]
	var hungry: SectDisciple = game.agents[2]
	var tired: SectDisciple = game.agents[4]
	hungry.stats["satiety"] = 18.0
	tired.stats["energy"] = 12.0
	var needs_before := hungry.stats.duplicate()
	var saw_eat := false
	var saw_rest := false
	var stock_food: int = game.ledger.stock["food"]
	for i in range(84):
		game.advance(.25)
		saw_eat = saw_eat or hungry.state == "EAT"
		saw_rest = saw_rest or tired.state == "REST"
	_expect(saw_eat and hungry.stats["satiety"] > needs_before["satiety"] and game.ledger.stock["food"] < stock_food,
		"walk to cafeteria, consume meal and refill satiety")
	_expect(saw_rest and tired.stats["energy"] > 12.0,"walk to dorm and restore energy")
	_expect(selected.stats["satiety"] < data.game["initial"]["stats"]["satiety"],"satiety decays during work")
	_expect(herb.completed > 0 and alchemy.completed > 0 and game.ledger.stock["pill"] >= 2,
		"actual harvesting and alchemy completed")
	_expect(training.completed > 0 and game.agents[5].stats["physique"] > 16.0,"training changes attributes")
	var claims_before := game.behavior.claims.size()
	_expect(claims_before <= game.agents.size(),"finite unique reservations")
	for site: SectBuilding in game.construction.buildings.values():
		_expect(site.reservations.size() <= site.capacity(),"no overbooking")
		for id in site.reservations:
			_expect(game.behavior.claims.get(site.reservations[id]) == id,"global stand claim matches facility")

	var single := _new_game()
	for id in [2,3,4,5]:
		single.agents.erase(id)
	var farm := single.build("herb_field",Vector2i(12,7))
	var worker: SectDisciple = single.agents[1]
	single.advance(5.0)
	if farm != null and worker.target == farm.id and worker.state == "WORK":
		worker.elapsed = worker.span
		var before: int = single.ledger.stock["herb"]
		_expect(single.production.complete(farm,worker,single.calendar.seconds),"one cycle commits")
		_expect(not single.production.complete(farm,worker,single.calendar.seconds),"cycle cannot pay twice")
		_expect(single.ledger.stock["herb"] == before+4,"actual output matches configured quantity")
	else:
		_expect(false,"fixture worker arrived before manual settlement check")
	var priority_game := _new_game()
	for id in [2,3,4,5]:
		priority_game.agents.erase(id)
	priority_game.build("herb_field",Vector2i(8,12))
	priority_game.set_priority(1,"warehouse")
	priority_game.advance(.75)
	_expect(priority_game.agents[1].target == 4, "explicit priority beats a closer profession match")
	var poor := _new_game()
	poor.ledger.transact({"herb":-20},"recipe fixture",0)
	var empty_alchemy := poor.build("alchemy",Vector2i(13,15))
	for id in poor.agents:
		poor.set_priority(id,"alchemy")
	poor.advance(30)
	_expect(empty_alchemy != null and empty_alchemy.completed == 0 and poor.ledger.stock["pill"] == 0,
		"insufficient input blocks recipe")

func _time() -> void:
	group = "calendar / pause / speed"
	var original := _new_game()
	original.advance(4.55)
	_expect(original.calendar.change_speed(0),"pause speed accepted")
	var paused := original.snapshot()
	original.advance(200.0)
	_expect(_same(paused,original.snapshot()),"pause freezes time, paths, production, RNG and stats")
	_expect(original.trade("sell_herb"),"paused menu command still operates")
	var slow := _new_game()
	var fast := _new_game()
	var faster := _new_game()
	fast.calendar.change_speed(2)
	faster.calendar.change_speed(3)
	slow.advance(18)
	fast.advance(9)
	faster.advance(6)
	var sim_slow := slow.snapshot()
	var sim_fast := fast.snapshot()
	var sim_faster := faster.snapshot()
	sim_fast["calendar"]["speed"] = 1
	sim_faster["calendar"]["speed"] = 1
	_expect(_same(sim_slow,sim_fast) and _same(sim_slow,sim_faster),"equal simulation ticks at synchronized speed")
	_expect(not original.calendar.change_speed(6),"unsupported speed rejected")
	_expect(original.calendar.parts(30*60)["season"] == "夏" and original.calendar.parts(120*60)["year"] == 2,
		"season and year roll over")
	_expect(original.calendar.parts(30.0)["hour"] == 12,"24 in-game hours across one minute")

func _saves() -> void:
	group = "snapshot / safe save"
	var game := _new_game()
	var field := game.build("herb_field",Vector2i(12,7))
	game.advance(5.237)
	_expect(field != null and game.agents[1].target != 0,"in-progress job in snapshot")
	var path := "user://tests_simulation_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var store := SectSave.new(data,path)
	_expect(store.write(game).is_empty(),"initial temporary write and replacement")
	var restored := store.load_game()
	_expect(restored.has("game") and not restored.get("recovered",false),"primary validates")
	if restored.has("game"):
		var loaded: SectSimulation = restored["game"]
		_expect(_same(loaded.snapshot(),game.snapshot()),"all persisted fields round trip")
		_expect(_same(loaded.behavior.claims,game.behavior.claims),"work position reservations reconstructed")
		_expect(loaded.rng.randi() == game.rng.randi(),"RNG continuation exact")
		loaded.advance(26.578)
		game.advance(26.578)
		_expect(_same(loaded.snapshot(),game.snapshot()),"post-load simulation continues deterministically")
	var first := store._load_path(store.primary)
	_expect(store.write(game).is_empty() and FileAccess.file_exists(store.backup),"second write rotates validated backup")
	var corrupted := FileAccess.open(store.primary,FileAccess.WRITE)
	corrupted.store_string("{broken")
	corrupted.close()
	restored = store.load_game()
	_expect(restored.get("recovered",false),"corrupt primary triggers backup recovery")
	if restored.has("game") and first.has("game"):
		_expect(_same(restored["game"].snapshot(),first["game"].snapshot()),"recovered prior complete generation")
	_expect(store.write(game).is_empty(),"replacement after corruption preserves usable backup")
	_expect(store._load_path(store.backup).has("game"),"backup remains readable")
	var text: String = FileAccess.get_file_as_string(store.primary)
	var unknown = JSON.parse_string(text)
	unknown["version"] = 999
	corrupted = FileAccess.open(store.primary,FileAccess.WRITE)
	corrupted.store_string(JSON.stringify(unknown))
	corrupted.close()
	_expect(store._decode(store.primary).get("message") == "存档版本不受支持","unknown save version detected")
	_expect(not store.write(game).is_empty(),"older project cannot overwrite newer primary")
	for filename in [store.primary,store.backup,store.temporary,store.backup_temporary]:
		if FileAccess.file_exists(filename):
			DirAccess.remove_absolute(filename)
	DirAccess.remove_absolute(path)

func _thirty_days() -> void:
	group = "30 simulated days"
	var game := _new_game()
	var herb := game.build("herb_field",Vector2i(12,7))
	var lumber := game.build("lumberyard",Vector2i(6,8))
	var quarry := game.build("quarry",Vector2i(16,12))
	var alchemy := game.build("alchemy",Vector2i(13,15))
	_expect(herb != null and lumber != null and quarry != null and alchemy != null,"opening production chain is affordable")
	if herb == null or lumber == null or quarry == null or alchemy == null:
		return
	game.set_priority(1,"herb_field")
	game.set_priority(2,"lumberyard")
	game.set_priority(3,"alchemy")
	game.set_priority(4,"quarry")
	var formation: SectBuilding
	var training: SectBuilding
	var start := game.calendar.seconds
	var before_completions := 0
	var minimum_hunger := 100.0
	var minimum_energy := 100.0
	var trade_count := 0
	for day in range(30):
		game.advance(60.0)
		if day >= 1 and training == null:
			training = game.build("training",Vector2i(7,15))
		if day >= 2 and formation == null:
			formation = game.build("formation",Vector2i(15,15))
			if formation != null:
				game.set_priority(5,"cultivation")
		if game.ledger.stock["pill"] >= 4:
			trade_count += int(game.trade("sell_pill"))
		if game.ledger.stock["herb"] >= 30:
			trade_count += int(game.trade("sell_herb"))
		while game.ledger.stock["food"] < 70:
			if not game.trade("buy_food"):
				break
			trade_count += 1
		var completed := 0
		for key in game.ledger.stock:
			_expect(game.ledger.stock[key] >= 0 and game.ledger.stock[key] <= game.ledger.capacity[key],
				"day %d inventory limits %s" % [day+1,key])
		for person: SectDisciple in game.agents.values():
			_expect(game.navigation.is_open(person.tile),"day %d person remains on navigable land" % (day+1))
			_expect(person.target == 0 or game.behavior.claims.get(person.goal) == person.id,
				"day %d active task has valid exclusive reservation" % (day+1))
			completed += person.completions
			minimum_hunger = minf(minimum_hunger,person.stats["satiety"])
			minimum_energy = minf(minimum_energy,person.stats["energy"])
		_expect(completed > before_completions,"day %d workers keep finishing tasks" % (day+1))
		before_completions = completed
	_expect(is_equal_approx(game.calendar.seconds-start,1800.0),"30 full day lengths passed")
	_expect(game.calendar.parts()["season"] == "夏" and game.calendar.parts()["day"] == 1,"summer starts after day 30")
	_expect(formation != null and training != null,"income and resources fund second-stage facilities")
	_expect(herb.completed > 0 and lumber.completed > 0 and quarry.completed > 0 and alchemy.completed > 0,
		"all four production buildings made real resources")
	_expect(minimum_hunger > 0.0 and minimum_energy > 0.0 and trade_count > 0,"continuous needs and economy sustain the settlement")
	print("SOAK  days=30, cycles=%d, trades=%d, herb=%d, lumber=%d, stone=%d, pills=%d, minimum day-end satiety=%.2f, energy=%.2f" % [
		before_completions,trade_count,herb.completed,lumber.completed,quarry.completed,alchemy.completed,minimum_hunger,minimum_energy])
