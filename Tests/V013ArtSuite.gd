extends SceneTree
## Resource integrity, real settlement fixtures and dormant rendering under pause.

var data := SectData.new()
var art := SectArt.new()
var checked := 0
var errors: PackedStringArray = []

func _initialize() -> void:
	_assets()
	_motion()
	_feedback()
	_boundaries()
	_previous_release()
	for error in errors:
		printerr(error)
	print("V013 ART AND REGRESSION  %d assertions, %d failures" % [checked,errors.size()])
	quit(0 if errors.is_empty() else 1)

func _expect(ok: bool, message: String) -> void:
	checked += 1
	if not ok:
		errors.append(message)

func _fresh() -> SectSimulation:
	var game := SectSimulation.new(data)
	game.start_new()
	return game

func _assets() -> void:
	for kind in data.buildings:
		var previous := PackedByteArray()
		for level in range(1,int(data.buildings[kind]["max_level"])+1):
			var key := art.building_key(kind,level)
			var source := art.building(kind,level)
			var glyph := art.building_icon(kind,level)
			_expect(source != null and glyph != null,"building and icon for "+key)
			if source == null or glyph == null:
				continue
			var pixels := art.bitmap(source)
			_expect(pixels.get_pixel(0,0).a == 0.0 and pixels.get_used_rect().size.x > 18,"recognizable sprite "+key)
			var file := pixels.get_data()
			_expect(file != previous,"distinct level artwork "+key)
			previous = file
	for kind in SectWorld.TERRAIN + ["boulder","canopy"]:
		for variation in range(3):
			var texture := art.texture("Terrain/%s_%d" % [kind,variation])
			_expect(texture != null and texture.get_width() > 24,"terrain asset "+kind)
	_expect(art.texture("Terrain/shore_atlas").get_size() == Vector2(256,32),"four river banks")
	_expect(art.texture("Effects/water_atlas").get_size() == Vector2(256,32),"four water phases")
	for level in range(1,6):
		for stage in [0,1,3]:
			var image := art.texture("Effects/herb_%d_%d" % [level,stage])
			_expect(image != null and image.get_size() == art.building("herb_field",level).get_size(),
				"phase and ground contact agree")
	for profile in data.game["initial"]["disciples"]:
		var sprite := art.texture("Characters/" + String(profile["skin"]))
		var used := Rect2(Vector2.ZERO,sprite.get_size())
		_expect(art.icon("portrait_" + String(profile["skin"])) != null,"disciple portrait")
		for action in art.actor["actions"]:
			for facing in range(4):
				var region := art.actor_region(action,facing,5)
				_expect(used.encloses(region),"sprite atlas covers %s/%s/%d" % [profile["skin"],action,facing])
				var actual := art.bitmap(sprite).get_region(Rect2i(region))
				_expect(actual.get_used_rect().size.y >= 24,"visible sprite frame")
	for key in SectAudio.CUES + SectAudio.TRACKS.values():
		var clip: AudioStreamWAV = load("res://Assets/Audio/%s.wav" % key)
		_expect(clip != null and clip.get_length() > 0.10,"nonempty original audio "+key)

func _motion() -> void:
	var game := _fresh()
	var field := game.build("herb_field",Vector2i(12,7))
	_expect(field != null and game.set_priority(1,"herb_field"),"field reserved fixture")
	var seen := {}
	var look := SectDiscipleMotion.new()
	var calendar := game.calendar
	game.work_completed.connect(func(id,_site): look.complete(id,calendar.seconds))
	var person: SectDisciple = game.agents[1]
	for tick in range(300):
		game.advance(0.10)
		var mode := SectDiscipleMotion.action_for(game,person)
		seen[mode] = true
	for phase in ["walk","prepare","plant","water","harvest"]:
		_expect(seen.has(phase),"real field cycle produces "+phase)
	_expect(field.completed > 0,"animation test also settles real crop output")
	var clock := game.calendar.seconds
	var position := game.render_position(person)
	game.calendar.change_speed(0)
	var pose := look.pose(game,person,position,clock+game.calendar.accumulator)
	var stock := game.ledger.stock.duplicate()
	game.advance(19.0)
	_expect(game.calendar.seconds == clock and game.render_position(person) == position,"paused pose stays anchored")
	_expect(look.pose(game,person,position,clock+game.calendar.accumulator) == pose,"paused animation frame is stable")
	_expect(game.ledger.stock == stock,"paused art has no economic effect")
	game.calendar.change_speed(3)
	game.advance(2.0)
	_expect(is_equal_approx(game.calendar.seconds-clock,6.0),"three speed moves six simulated seconds")

func _feedback() -> void:
	var labels := SectMapFeedback.new()
	labels.add(Vector2(11,10),"+5 灵药","production",10.0)
	labels.add(Vector2(11.2,10),"+5 灵药","production",10.1)
	_expect(labels.notes.size() == 1,"nearby identical resource labels coalesce")
	for index in range(12):
		labels.add(Vector2(index,10),"+1 木材","production",10.2)
	_expect(labels.notes.size() == SectMapFeedback.LIMIT,"busy map holds a bounded feedback budget")
	labels.update_to(10.2)
	_expect(labels.notes.size() > 0 and labels.notes.back()["age"] == 0.0,"fixed clock freezes labels")
	labels.update_to(12.1)
	_expect(labels.notes.is_empty(),"advancing the clock expires old work labels")

func _boundaries() -> void:
	var game := _fresh()
	var ledger := game.ledger
	var occupied := Vector2i(9,7)
	var baseline := ledger.serial
	for kind in ["water","tree","rock","road"]:
		var index := game.world.tiles.find(kind)
		@warning_ignore("integer_division")
		var point := Vector2i(index%game.world.size.x,index/game.world.size.x)
		_expect(index >= 0 and game.build("lantern",point) == null,"illegal construction "+kind)
	for at in [occupied,Vector2i(-1,4),game.world.size-Vector2i.ONE]:
		_expect(game.build("herb_field",at) == null,"occupied or outside extent "+str(at))
	_expect(ledger.serial == baseline,"no invalid build debits")
	var at := Vector2i(12,7)
	var lamp := game.build("lantern",at)
	_expect(lamp != null and game.construction.refund(lamp) == {"wood":1,"stone":3},"level one stone lamp")
	if lamp == null:
		return
	_expect(game.upgrade(lamp.id,1) and lamp.level == 2,"stone lamp upgrade")
	var serial := ledger.serial
	_expect(not game.upgrade(lamp.id,2) and ledger.serial == serial,"max level does not debit")
	var refund := game.construction.refund(lamp)
	_expect(refund == {"wood":1,"stone":4,"spirit":1},"level two historical stone lamp return")
	var rule := game.construction.refund_rule(lamp)
	_expect(rule.contains("80%") and rule.contains("50%") and rule.contains("30%"),"explanation uses configured rules")
	_expect(game.demolish(lamp.id) and game.navigation.is_open(at),"demolition releases navigation")
	var latest: Dictionary = ledger.journal.back()
	_expect(latest["delta"] == refund,"actual demolition and journal use the quote")
	_expect(not game.demolish(lamp.id) and game.build("lantern",at) != null,"duplicate removal and rebuild")
	_expect(game.trade("sell_herb"),"single market lot")
	_expect(game.trade("sell_herb",2),"multiple lots")
	_expect(game.trade("sell_herb",game.market.max_lots("sell_herb")),"maximum market lot")
	var stock := ledger.stock.duplicate()
	for repeat in range(5):
		_expect(not game.trade("sell_herb") and ledger.stock == stock,"repeated tap cannot oversell")
	_expect(ledger.transact({"food":ledger.capacity["food"]-ledger.stock["food"]},"满仓测试",0.0),"full pantry fixture")
	_expect(not game.trade("buy_food") and ledger.stock["food"] == ledger.capacity["food"],"full warehouse refuses goods")

func _previous_release() -> void:
	var store := SectSave.new(data,"user://v013-slot-suite-%d" % OS.get_process_id())
	_expect(DirAccess.make_dir_recursive_absolute(store.directory) == OK,"create test save directory")
	_expect(DirAccess.copy_absolute("res://Tests/Fixtures/v0_1_2_save.json",store.primary) == OK,"copy actual V0.1.2 save")
	var loaded := store.load_slot(SectSave.MANUAL[0])
	_expect(loaded.has("game") and loaded["game_version"] == "0.1.2","read original version and checksum")
	if not loaded.has("game"):
		return
	var game: SectSimulation = loaded["game"]
	_expect(game.ledger.stock == {"spirit":414,"wood":82,"stone":71,"food":80,"herb":30,"pill":0},"old saved stock")
	_expect(game.construction.by_cell(Vector2i(12,7)).level == 2,"old building geometry and rank")
	_expect(game.calendar.hour_label() == "09:48" and game.calendar.speed == 0,"old saved calendar")
	_expect(game.options["effects"] == 2 and not game.options["muted"],"new visual defaults in old save")
	var state: Dictionary = game.agents[1].snapshot()
	game.options["effects"] = 1
	game.options["music"] = 0.20
	game.options["muted"] = true
	_expect(store.write(game,SectSave.MANUAL[1]).is_empty() and store.write(game,SectSave.AUTO).is_empty(),"new options save")
	var automatic := store.load_slot(SectSave.AUTO)
	_expect(automatic["game"].options == game.options,"new preferences round trip")
	_expect(automatic["game"].agents[1].snapshot() == state,"disciple preserved through render upgrade")
	_expect(store.write(game,SectSave.MANUAL[1]).is_empty(),"backup previous complete save")
	var file := FileAccess.open(store.slot_path(SectSave.MANUAL[1]),FileAccess.WRITE)
	file.store_string("坏档")
	file.close()
	_expect(not store.load_slot(SectSave.MANUAL[1]).has("game"),"corrupt slot reported")
	_expect(game.agents[1].snapshot() == state and store.load_slot(SectSave.BACKUP).has("game"),"bad load leaves live state and backup")
	for id in store.slots():
		if FileAccess.file_exists(store.slot_path(id)):
			DirAccess.remove_absolute(store.slot_path(id))
	DirAccess.remove_absolute(store.directory)
