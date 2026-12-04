extends SceneTree

var data := SectData.new()
var failures: Array[String] = []
var checks := 0
var limits := {"wood":98,"stone":88,"spirit":455}
var events: Array[String] = []

func _initialize() -> void:
	_saves()
	_construction()
	_paths()
	_market_and_rank()
	for error in failures:
		printerr(error)
	print("V012 CORE  %d assertions, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)

func _new() -> SectSimulation:
	var game := SectSimulation.new(data)
	game.start_new()
	return game

func _set_stock(game: SectSimulation, target: Dictionary) -> bool:
	var delta: Dictionary = {}
	for key in target:
		delta[key] = target[key]-game.ledger.stock[key]
	return game.ledger.transact(delta,"测试库存",game.calendar.seconds)

func _remove_slots(store: SectSave) -> void:
	for id in store.slots():
		for file in [store.slot_path(id),store.slot_path(id)+".tmp"]:
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)
	for file in [store.legacy_primary,store.legacy_backup]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(store.directory)

func _saves() -> void:
	var store := SectSave.new(data,"user://v012-save-suite-%d" % OS.get_process_id())
	var game := _new()
	var field := game.build("herb_field",Vector2i(12,7))
	_check(field != null and game.upgrade(field.id) and game.upgrade(field.id),"BUG-001 setup level three field")
	game.calendar.seconds = 120.0+416.0/24.0
	game.calendar.change_speed(0)
	_check(game.calendar.hour_label() == "06:56" and game.calendar.day_index() == 2,"BUG-001 exact date and time")
	_check(_set_stock(game,{"spirit":352,"wood":56,"stone":58,"food":82,"herb":217,"pill":0}),"BUG-001 exact inventory")
	_check(store.write(game).is_empty(),"write manual 1")
	var original := FileAccess.get_sha256(store.primary)
	_check(game.trade("sell_herb"),"BUG-001 sell after manual save")
	_check(game.ledger.stock["spirit"] == 372 and game.ledger.stock["herb"] == 212,"BUG-001 exact trade result")
	_check(store.write(game,SectSave.AUTO).is_empty(),"write lifecycle autosave to independent slot")
	_check(FileAccess.get_sha256(store.primary) == original,"autosave keeps exact manual bytes")
	_check(store.load_recent().get("slot") == SectSave.AUTO,"default continue picks latest valid slot")
	for attempt in range(3):
		var opened: Dictionary = store.load_slot(SectSave.MANUAL[0])
		_check(opened.has("game") and opened["game"].ledger.stock["spirit"] == 352 \
			and opened["game"].ledger.stock["herb"] == 217,"explicit manual restore "+str(attempt+1))
		_check(opened["game"].calendar.speed == 0 and opened["game"].construction.by_cell(Vector2i(12,7)).level == 3,
			"paused date and level are kept")
	_check(store.write(game,SectSave.MANUAL[1]).is_empty(),"write manual 2")
	_check(game.trade("sell_herb") and store.write(game,SectSave.MANUAL[2]).is_empty(),"write manual 3 at another inventory")
	_check(store.load_slot(SectSave.MANUAL[1])["game"].ledger.stock["spirit"] == 372 \
		and store.load_slot(SectSave.MANUAL[2])["game"].ledger.stock["spirit"] == 392,"independent manual states")
	_check(store.previews().size() == 5 and store.previews()[0]["date"].ends_with("06:56"),"slot metadata and preview")
	_check(store.write(game).is_empty(),"overwrite explicitly creates prior generation backup")
	var file := FileAccess.open(store.primary,FileAccess.WRITE)
	file.store_string("damaged")
	file.close()
	_check(not store.load_slot(SectSave.MANUAL[0]).has("game"),"corrupt explicit slot is reported")
	_check(not store.load_recent()["warnings"].is_empty(),"valid continue exposes other corrupt slot")
	_check(store.load_slot(SectSave.BACKUP)["game"].ledger.stock["spirit"] == 352,"explicit backup is original snapshot")
	var envelope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.backup))
	var payload: Dictionary = JSON.parse_string(envelope["payload"])
	payload.erase("options")
	envelope["payload"] = JSON.stringify(payload)
	envelope["sha256"] = envelope["payload"].sha256_text()
	file = FileAccess.open(store.slot_path(SectSave.AUTO),FileAccess.WRITE)
	file.store_string(JSON.stringify(envelope))
	file.close()
	_check(not store.load_slot(SectSave.AUTO).has("game"),"valid checksum with missing required field is rejected")
	_remove_slots(store)
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(store.directory)) == OK,"legacy fixture directory")
	_check(DirAccess.copy_absolute("res://Tests/Fixtures/v0_1_legacy_save.json",store.legacy_primary) == OK,"copy original-format fixture")
	var migrated := store.load_slot(SectSave.MANUAL[0])
	_check(migrated.has("game") and migrated["version"] == 1,"legacy path reads as manual 1")
	if migrated.has("game"):
		var legacy_game: SectSimulation = migrated["game"]
		_check(legacy_game.construction.refund(legacy_game.construction.buildings[1]).is_empty(),
			"legacy free starter investment is zero")
		_check(legacy_game.construction.refund(legacy_game.construction.buildings[5])["wood"] == 11,
			"legacy paid field uses historical base cost")
		var before: int = legacy_game.ledger.stock["herb"]
		legacy_game.advance(2.0)
		_check(legacy_game.ledger.stock["herb"] == before+8,"legacy in-progress jobs settle exactly twice")
		_check(store.write(legacy_game).is_empty() and store.load_slot(SectSave.MANUAL[0])["version"] == 2,
			"next manual write migrates the file")
		_check(FileAccess.file_exists(store.legacy_primary),"original legacy file preserved")
	_remove_slots(store)

func _construction() -> void:
	var game := _new()
	var at := Vector2i(12,7)
	var field := game.build("herb_field",at)
	_check(field != null and field.capacity() == 2 and game.production.recipe(field)["herb"] == 4,"initial farm stats")
	for key in limits:
		_check(game.ledger.stock[key] == limits[key],"farm build cost "+key)
	var duplicate := game.ledger.serial
	_check(game.build("herb_field",at) == null and game.ledger.serial == duplicate,"duplicate placement cannot debit")
	_check(game.upgrade(field.id,1) and not game.upgrade(field.id,1) and game.upgrade(field.id,2),"stale confirmation and two upgrades")
	_check(field.level == 3 and field.capacity() == 4 and game.production.recipe(field)["herb"] == 6,"level three production")
	_check(game.ledger.stock["spirit"] == 350 and game.ledger.stock["wood"] == 56 \
		and game.ledger.stock["stone"] == 58,"level 1 to 3 spends 105/42/30")
	var refund := game.construction.refund(field)
	_check(refund["wood"] == 32 and refund["stone"] == 21 and refund["spirit"] == 45,"refund based on real investments")
	game.advance(6.0)
	var workers := field.reservations.keys()
	_check(not workers.is_empty(),"facility has active reservations before removal")
	_check(game.demolish(field.id) and game.navigation.is_open(at),"demolition releases land and navigation")
	for id in workers:
		_check(game.agents[id].target == 0 and id not in game.behavior.claims.values(),"worker reservation cleared")
	_check(game.ledger.stock["wood"] == 88 and game.ledger.stock["spirit"] == 395,"refund posted once")
	duplicate = game.ledger.serial
	_check(not game.demolish(field.id) and game.ledger.serial == duplicate,"repeat demolition does not credit")
	_check(not game.demolish(1),"central hall protected")
	var lamp := game.build("lantern",at)
	_check(lamp != null and game.construction.refund(lamp) == {"wood":1,"stone":3},"80 percent floor on decor")
	_check(game.demolish(lamp.id),"decoration demolished")
	_check(_set_stock(game,{"wood":0}) and game.construction.build_problem("herb_field").contains("木材不足 22"),
		"precise material shortage")

func _paths() -> void:
	var game := _new()
	var types: Dictionary = {}
	for y in range(game.world.size.y):
		for x in range(game.world.size.x):
			var at := Vector2i(x,y)
			var kind := game.world.terrain(at)
			if kind in ["water","tree","rock"] and not types.has(kind):
				types[kind] = at
	for kind in ["water","tree","rock"]:
		_check(not game.navigation.is_open(types[kind]) \
			and game.navigation.route(Vector2i(10,11),types[kind]).is_empty(),"blocked terrain "+kind)
	var via := game.navigation.route(Vector2i(10,11),Vector2i(12,7))
	_check(not via.is_empty(),"river and obstacle map finds a reachable path")
	for step in via:
		_check(game.navigation.is_open(step),"A* step respects obstacle layer")
	var site := Rect2i(16,14,2,2)
	for block in game.world.perimeter(site):
		game.world.tiles[block.y*game.world.size.x+block.x] = "rock"
	game.navigation.rebuild(game.construction.buildings)
	_check(game.construction.placement_problem("herb_field",site.position).contains("入口不可达"),
		"sealed building gate is rejected")
	_check(game.build("herb_field",site.position) == null,"sealed gate cannot debit")

func _market_and_rank() -> void:
	var game := _new()
	_check(game.market.max_lots("sell_herb") == 4,"batch maximum stock")
	var snapshot := game.ledger.stock.duplicate()
	_check(not game.trade("sell_herb",5) and game.ledger.stock == snapshot,"over-quantity trade atomic")
	_check(game.trade("sell_herb",3) and game.ledger.stock["herb"] == 5 and game.ledger.stock["spirit"] == 560,"batch 3 exact economics")
	_check(game.trade("buy_food",2) and game.ledger.stock["spirit"] == 524 and game.ledger.stock["food"] == 104,"batch food costs and output")
	_check(_set_stock(game,{"food":195}) and game.market.max_lots("buy_food") == 0 \
		and not game.trade("buy_food"),"warehouse bounds prevent lot from fitting")
	game.map_feedback.connect(_read_feedback)
	var person: SectDisciple = game.agents[1]
	person.stats["cultivation"] = 44.0
	game.advance(16.0)
	_check(game.rank_label(person) == "凝气初阶","configuration-derived promotion")
	_check(events.has("rank"),"promotion feedback tied to completed cultivation")
	var stats := game.cultivation_progress(person)
	_check(stats["next"] == "凝气中阶" and stats["goal"] == 145.0 and stats["ratio"] < 1.0,"actual next threshold")
	game.calendar.change_speed(0)
	var old := JSON.stringify(game.snapshot())
	game.advance(20.0)
	_check(old == JSON.stringify(game.snapshot()),"paused tasks and inventory are bit-for-bit unchanged")

func _read_feedback(_at: Vector2, _message: String, kind: String) -> void:
	events.append(kind)
