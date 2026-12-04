extends SceneTree
## Real graphical captures. Run in a graphics window with -- --capture /path.

var main
var hud: SectHud
var view: SectWorldView
var folder := ""
var checked := 0
var errors: PackedStringArray = []

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("V013PortraitArt requires a graphics window")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var option := args.find("--capture")
	if option >= 0 and option+1 < args.size():
		folder = args[option+1]
	_run.call_deferred()

func _expect(ok: bool, message: String) -> void:
	checked += 1
	if not ok:
		errors.append(message)

func _frames(number := 4) -> void:
	for frame in range(number):
		await process_frame

func _control(label: String) -> Control:
	return hud.find_child(label,true,false) as Control

func _capture(name: String) -> void:
	if folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	var screen := root.get_texture().get_image()
	_expect(screen.save_png(folder.path_join(name+".png")) == OK,"capture " + name)

func _run() -> void:
	root.size = Vector2i(720,1280)
	Input.emulate_touch_from_mouse = true
	main = load("res://Core/Main.tscn").instantiate()
	main.rotation_preview = true
	main.save_store = SectSave.new(main.data,"user://v013-portrait-art-%d" % OS.get_process_id())
	root.add_child(main)
	main.game.calendar.change_speed(0)
	hud = main.hud
	view = main.view
	await _frames(8)
	_expect(hud.is_portrait and hud.map_area.size.y > 800,"compact portrait chrome retains map")
	await _capture("01-安卓比例竖屏宗门")
	await _layout()

	main._command("page","build")
	await _frames()
	(_control("Category_2") as Button).pressed.emit()
	await _frames()
	_expect(_control("Build_herb_field") != null and _control("Build_hall") == null,"production category filters real facilities")
	await _capture("02-图文建造分类")
	main._command("choose_build","herb_field")
	var at := Vector2i(12,7)
	view.focus(Vector2(at))
	await _frames()
	var before: Dictionary = main.game.ledger.stock.duplicate()
	main._map_tap(view.to_canvas(Vector2(at)))
	await _frames()
	_expect(view.preview_locked and main.game.ledger.stock == before,"placed ghost keeps inventory unchanged")
	_expect(view.preview_kind == "herb_field" and hud.map_area.size.y > hud.size.y*0.37,"placement leaves room to pan")
	await _capture("03-半透明建造预览")
	main._command("place",null)
	await _frames()
	var field: SectBuilding = main.game.construction.by_cell(at)
	_expect(field != null and main.game.ledger.stock["wood"] == before["wood"]-22,"true construction confirmation")
	_expect(_control("BuildingRankPreview") != null,"two rank thumbnails in details")
	hud.details.scroll.ensure_control_visible(_control("UpgradePreview"))
	await _frames()
	await _capture("04-升阶外观及数值对照")
	main._command("ask_upgrade",field.id)
	await _frames()
	_expect(hud.confirmation.visible and hud.confirmation.dialog_text.contains("容量 2 → 3"),"upgrade dialog uses live quote")
	_expect(field.level == 1 and hud.confirmation.theme == hud.theme,"game theme and deferred rank change")
	hud.confirmation.get_ok_button().pressed.emit()
	await _frames()
	_expect(field.level == 2 and not hud.confirmation.visible,"confirm actually upgrades")
	var field_item: Dictionary = {}
	for item in view.statics:
		if item.get("id",0) == field.id:
			field_item = item
	_expect(field_item.get("texture") == main.art.building("herb_field",2),"map switches to level two texture")

	main._command("person",1)
	await _frames()
	_expect(hud.details.page == "person" and _control("WorkPriority") != null,"disciple identity and priority")
	await _capture("05-弟子详情")
	main._command("focus_person",1)
	await create_timer(0.42).timeout
	var person: SectDisciple = main.game.agents[1]
	_expect(not hud.details.visible and view.to_canvas(person.position).distance_to(view.frame.get_center()) < 2.0,
		"smooth location closes the drawer and centers the disciple")
	main._command("page","cultivation")
	await _frames()
	await _capture("06-修为与下一境界")

	main._command("page","market")
	var qty := [1]
	main._command("market_quantity",["sell_herb",qty,1])
	(_control("LotsPlus_sell_herb") as Button).pressed.emit()
	await _frames()
	await _capture("07-批量交易报价")
	main._command("save",null)
	main._command("ask_save",SectSave.MANUAL[0])
	await _frames()
	await _capture("08-存档槽位")
	main._command("ask_save",SectSave.MANUAL[0])
	_expect(hud.confirmation.visible and hud.confirmation.dangerous,"overwrite uses danger style")
	hud.confirmation.cancel()
	main._command("ask_load",SectSave.MANUAL[0])
	_expect(hud.confirmation.visible and not hud.confirmation.dangerous,"read uses standard theme")
	hud.confirmation.cancel()
	main._command("ask_new",null)
	_expect(hud.confirmation.visible and hud.confirmation.dangerous,"new game uses danger style")
	hud.confirmation.cancel()
	main._open_building(field.id)
	main._command("ask_demolish",field.id)
	await _frames()
	_expect(hud.confirmation.visible and hud.confirmation.dialog_text.contains("基础材料 50%"),"demolish confirmation shares refund rules")
	_expect(not hud.accepts_map(view.frame.get_center()) and hud.confirmation.get_ok_button().size.y >= 108,
		"visible confirm blocks touches and has a large target")
	await _capture("09-统一主题拆除确认")
	main._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_expect(not hud.confirmation.visible and main.game.construction.by_cell(at) == field,"Android back cancels without dismantling")
	main._command("close_drawer",null)
	_expect(view.chosen_person == 0 and view.chosen_building == 0,"closed drawer clears stale selection")

	_check_audio()
	var game: SectSimulation = main.game
	var lamp := game.build("lantern",Vector2i(12,9))
	_expect(lamp != null,"scene includes real lamp")
	# Run the actual fixed-time simulation into evening, then pause for a stable capture.
	game.calendar.change_speed(1)
	game.advance(40.0)
	game.calendar.change_speed(0)
	_expect(SectAtmosphere.lighting(game.calendar).a >= 0.30,"night lighting at simulated evening")
	view.reset_camera()
	view.queue_redraw()
	await _frames()
	await _capture("10-夜间灯火")

	game.set_priority(1,"herb_field")
	game.calendar.change_speed(1)
	var farmer: SectDisciple = game.agents[1]
	for tick in range(280):
		game.advance(0.12)
		if farmer.target == field.id and SectDiscipleMotion.action_for(game,farmer) == "water":
			break
	game.calendar.change_speed(0)
	_expect(farmer.target == field.id and SectDiscipleMotion.action_for(game,farmer) == "water","real herb activity in work capture")
	view.focus(farmer.position)
	view.zoom_by(2.0,view.frame.get_center())
	await _frames()
	await _capture("11-田间浇灌动作")
	main.sound.shutdown()
	await create_timer(0.10).timeout
	for error in errors:
		printerr(error)
	print("V013 PORTRAIT ART  %d assertions, %d failures" % [checked,errors.size()])
	quit(0 if errors.is_empty() else 1)

func _layout() -> void:
	for resolution in [Vector2i(720,1280),Vector2i(393,852),Vector2i(360,800),Vector2i(320,711)]:
		root.size = resolution
		await _frames(5)
		hud.set_physical_safe_area(Rect2i(5,26,resolution.x-10,resolution.y-48))
		await _frames()
		var safe := hud._safe_rect()
		_expect(safe.encloses(hud.phone.top.get_rect()) and safe.encloses(hud.phone.toolbar.get_rect()),
			"safe edges "+str(resolution))
		var button := _control("PhoneTab_build")
		var ratio := float(resolution.x)/hud.size.x
		_expect(button.size.y*ratio >= 47.0 and button.size.x*ratio >= 47.0,
			"navigation target at actual viewport scale "+str(resolution))
	root.size = Vector2i(720,1280)
	hud.set_physical_safe_area(Rect2i())
	await _frames(6)
	_expect(SectPortraitChrome.count_label(123456) == "12.3万","large balances stay readable")

func _check_audio() -> void:
	main._command("page","settings")
	_expect(_control("Volume_music") != null and _control("Volume_sfx") != null and _control("Volume_ambience") != null,
		"three independent audio sliders")
	main._command("audio_option",["music",0.60])
	main._command("audio_option",["muted",true])
	_expect(main.game.options["music"] == 0.60 and main.sound.players["music"].stream_paused,"real mixer follows muted switch")
	main._command("audio_option",["muted",false])
	_expect(not main.sound.players["music"].stream_paused,"mixer resumes with saved music setting")
	main._command("effect_quality",0)
	_expect(main.game.options["effects"] == 0,"environment off")
	main._command("effect_quality",2)
	main._command("close_drawer",null)
