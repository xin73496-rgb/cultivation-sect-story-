extends SceneTree
## Decisions, trading and reload dates are fixed. Work time is sampled once per simulated second.

var data := SectData.new()
var failures: Array[String] = []
var checks := 0
var report: Dictionary = {}

func _initialize() -> void:
	_run_case("开宗与缺粮恢复",30,0)
	_run_case("三级灵药田经营",90,1)
	_run_case("混合经营与12名弟子",365,2)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--report":
		var file := FileAccess.open(args[1],FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report,"  ",true,true))
			file.close()
		else:
			failures.append("cannot write soak report")
	for error in failures:
		printerr(error)
	print("V012 SOAK  %d assertions, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _run_case(title: String, days: int, variant: int) -> void:
	var game := SectSimulation.new(data)
	game.start_new()
	if not _configure(game,variant):
		failures.append(title+" fixture setup failed")
		return
	var start := Time.get_ticks_usec()
	var opening := game.ledger.stock.duplicate()
	var memory_start := OS.get_static_memory_usage()
	var day_start := game.calendar.seconds
	var daily: Array = []
	var sample: Dictionary = {}
	var same_time: Dictionary = {}
	var actions: Dictionary = {}
	var reserved_seconds: Dictionary = {}
	var active_seconds: Dictionary = {}
	var full_stock_days := _empty_quantities()
	var produced := _empty_quantities()
	var consumed := _empty_quantities()
	var search_count := 0
	var route_failed := 0
	var request_count := 0
	var attempted := 0
	var assigned := 0
	var task_failed := 0
	var completed := 0
	var trades := 0
	var reloads := 0
	var max_busy := 0
	var overflow := 0
	var longest_wait := 0
	var file_bytes := 0
	var ledger_cursor := game.ledger.serial
	var store := SectSave.new(data,"user://v012-soak-%d-%d" % [OS.get_process_id(),days])
	for day in range(days):
		var output := _empty_quantities()
		var inputs := _empty_quantities()
		var before := _counters(game)
		for second in range(int(data.calendar["day_seconds"])):
			game.advance(1.0)
			for index in range(game.ledger.journal.size()-1,-1,-1):
				var entry: Dictionary = game.ledger.journal[index]
				if int(entry["serial"]) <= ledger_cursor:
					break
				for key in entry["delta"]:
					var change := int(entry["delta"][key])
					if change > 0:
						output[key] += change
						produced[key] += change
					else:
						inputs[key] -= change
						consumed[key] -= change
			ledger_cursor = game.ledger.serial
			var busy := 0
			for person: SectDisciple in game.agents.values():
				actions[person.state] = int(actions.get(person.state,0))+1
				if person.target != 0:
					busy += 1
					reserved_seconds[person.target] = int(reserved_seconds.get(person.target,0))+1
					if person.state == person.action:
						active_seconds[person.target] = int(active_seconds.get(person.target,0))+1
				var state := [person.target,person.state,person.tile,person.position,person.elapsed]
				var stationary: bool = person.target != 0 and sample.get(person.id) == state
				same_time[person.id] = int(same_time.get(person.id,0))+1 if stationary else 0
				longest_wait = maxi(longest_wait,same_time[person.id])
				sample[person.id] = state
			max_busy = maxi(max_busy,busy)
		var after := _counters(game)
		search_count += after[0]-before[0]
		route_failed += after[1]-before[1]
		request_count += after[2]-before[2]
		attempted += after[3]-before[3]
		assigned += after[4]-before[4]
		task_failed += after[5]-before[5]
		completed += after[6]-before[6]
		var count := _trade(game,variant,day)
		trades += count
		ledger_cursor = game.ledger.serial
		for key in game.ledger.stock:
			var valid: bool = game.ledger.stock[key] >= 0 and game.ledger.stock[key] <= game.ledger.capacity[key]
			overflow += 0 if valid else 1
			if game.ledger.stock[key] == game.ledger.capacity[key]:
				full_stock_days[key] += 1
			_check(valid,"%s day %d bounds %s" % [title,day+1,key])
		for person: SectDisciple in game.agents.values():
			_check(game.navigation.is_open(person.tile),"walkable disciple location")
			_check(person.target == 0 or game.behavior.claims.get(person.goal) == person.id,"exclusive reserved task position")
		daily.append({"day": day+1, "stock": game.ledger.stock.duplicate(),"produced": output,
			"consumed": inputs,"trades": count,"tasks_completed": after[6]-before[6]})
		if day % 23 == 10:
			var written := store.write(game,SectSave.AUTO).is_empty()
			_check(written,"soak snapshot written")
			if written:
				var loaded := store.load_slot(SectSave.AUTO)
				_check(loaded.has("game"),"soak snapshot restored")
				if loaded.has("game"):
					file_bytes = maxi(file_bytes,FileAccess.get_file_as_bytes(store.slot_path(SectSave.AUTO)).size())
					game = loaded["game"]
					reloads += 1
	_check(is_equal_approx(game.calendar.seconds-day_start,days*float(data.calendar["day_seconds"])),"matching simulated day count")
	_check(longest_wait < 12,"no active task stalled for twelve simulated seconds")
	_check(completed > 0 and trades > 0,"ongoing work and transactions")
	_check(max_busy >= mini(5,game.agents.size()) or variant == 0,"all initial disciples work concurrently")
	if variant == 0:
		_check(daily[0]["stock"]["food"] == 0 and daily[5]["tasks_completed"] > 0,"empty pantry outage recovers")
	if variant > 0:
		_check(produced["herb"] > 0,"herbs produced in the field")
	if variant == 2:
		_check(game.agents.size() == 12 and produced["wood"] > 0 and produced["stone"] > 0 and produced["pill"] > 0,
			"larger settlement produces all four goods")
	var utilization := {}
	for building: SectBuilding in game.construction.buildings.values():
		var available := building.capacity()*days*int(data.calendar["day_seconds"])
		if available == 0:
			continue
		var reserved := int(reserved_seconds.get(building.id,0))
		var active := int(active_seconds.get(building.id,0))
		utilization[building.id] = {"kind":building.kind,"level":building.level,
			"available_slot_seconds":available,"reserved_slot_seconds":reserved,"active_slot_seconds":active,
			"reserved_ratio":float(reserved)/available,"active_ratio":float(active)/available}
	var summary := {"title":title,"days":days,"people":game.agents.size(),"start":opening,"final":game.ledger.stock,
		"produced":produced,"consumed":consumed,"state_seconds_sampled":actions,"market_transactions":trades,
		"facility_utilization":utilization,"full_stock_days":full_stock_days,
		"task_attempts":attempted,"task_assignments":assigned,"task_failures":task_failed,"cycles_completed":completed,
		"route_requests":request_count,"astar_searches":search_count,"astar_failures":route_failed,
		"maximum_busy":max_busy,"longest_active_stall_seconds":longest_wait,"overflow_samples":overflow,
		"reloads":reloads,"maximum_save_bytes":file_bytes,
		"wall_seconds":float(Time.get_ticks_usec()-start)/1000000.0,
		"godot_static_memory_delta":OS.get_static_memory_usage()-memory_start}
	report[str(days)] = {"summary":summary,"daily":daily}
	print("SOAK ",JSON.stringify(summary))
	for id in store.slots():
		if FileAccess.file_exists(store.slot_path(id)):
			DirAccess.remove_absolute(store.slot_path(id))
	DirAccess.remove_absolute(store.directory)

func _configure(game: SectSimulation, variant: int) -> bool:
	if variant == 0:
		for person: SectDisciple in game.agents.values():
			person.stats["satiety"] = 10.0
		return game.ledger.transact({"food":-80},"测试缺粮",game.calendar.seconds)
	var field := game.build("herb_field",Vector2i(12,7))
	if field == null:
		return false
	if not game.upgrade(field.id) or not game.upgrade(field.id):
		return false
	if variant == 1:
		for id in range(1,5):
			game.set_priority(id,"herb_field")
		return true

	if not game.ledger.transact({"wood":165,"stone":170,"spirit":300},"混合经营测试储备",game.calendar.seconds):
		return false
	for plan in [["lumberyard",Vector2i(6,8)],["quarry",Vector2i(16,12)],["alchemy",Vector2i(13,15)],
			["training",Vector2i(7,15)],["formation",Vector2i(15,15)],["dorm",Vector2i(12,17)],
			["canteen",Vector2i(7,6)]]:
		if game.build(plan[0],plan[1]) == null:
			return false
	var rows: Array = data.game["initial"]["disciples"]
	var occupied: Dictionary = {}
	for person: SectDisciple in game.agents.values():
		occupied[person.tile] = true
	for y in range(9,15):
		for x in range(8,16):
			if game.agents.size() == 12:
				return true
			var cell := Vector2i(x,y)
			if occupied.has(cell) or not game.navigation.is_open(cell):
				continue
			var profile: Dictionary = rows[game.agents.size()%rows.size()].duplicate()
			profile["name"] = "测试弟子%d" % game.next_disciple_id
			profile["spawn"] = [x,y]
			var extra := SectDisciple.new(game.next_disciple_id,profile,data.game["initial"]["stats"],data)
			game.agents[extra.id] = extra
			game.next_disciple_id += 1
			occupied[cell] = true
	return false

func _trade(game: SectSimulation, variant: int, day: int) -> int:
	if variant == 0 and day < 2:
		return 0
	var trades := 0
	if game.ledger.stock["food"] < 72:
		var needed := ceili((90.0-float(game.ledger.stock["food"]))/12.0)
		trades += int(game.trade("buy_food",mini(needed,game.market.max_lots("buy_food"))))
	if variant > 0:
		for entry in [["sell_herb","herb",20,5],["sell_pill","pill",4,2]]:
			@warning_ignore("integer_division")
			var excess := (int(game.ledger.stock[entry[1]])-int(entry[2]))/int(entry[3])
			var count := mini(excess,game.market.max_lots(entry[0]))
			if count > 0:
				trades += int(game.trade(entry[0],count))
	return trades

func _empty_quantities() -> Dictionary:
	var result: Dictionary = {}
	for key in data.resources:
		result[key] = 0
	return result

func _counters(game: SectSimulation) -> Array[int]:
	return [game.navigation.searches,game.navigation.failed,game.navigation.requests,game.behavior.attempts,
		game.behavior.assigned,game.behavior.task_failures,game.behavior.completed]
