extends SceneTree
## Drives the actual main scene with mouse and touch events.
## Optional graphical captures: -- --capture /absolute/writable/folder

var main
var ui: SectHud
var view: SectWorldView
var checks := 0
var errors: Array[String] = []
var capture_folder := ""
var path := "user://tests_ui_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("InterfaceSuite needs a display. Run without --headless, or use Xvfb.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var index := args.find("--capture")
	if index >= 0 and index + 1 < args.size():
		capture_folder = args[index+1]
	_run.call_deferred()

func _expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		errors.append(description)

func _frames(count := 3) -> void:
	for index in range(count):
		await process_frame

func _button(key: String) -> Control:
	return ui.find_child(key,true,false)

func _click_button(key: String) -> void:
	var control := _button(key)
	_expect(control != null and control.is_visible_in_tree(), "visible control " + key)
	if control != null:
		if ui.details.scroll.is_ancestor_of(control):
			ui.details.scroll.ensure_control_visible(control)
			await _frames()
		await _mouse_click(control.get_global_rect().get_center())

func _mouse_click(point: Vector2) -> void:
	var hover := InputEventMouseMotion.new()
	hover.position = point
	hover.global_position = point
	Input.parse_input_event(hover)
	await _frames(1)
	_mouse_button(point,true)
	await _frames(1)
	_mouse_button(point,false)
	await _frames()

func _mouse_button(point: Vector2, pressed: bool, index := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = index
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and index == MOUSE_BUTTON_LEFT else 0
	event.pressed = pressed
	Input.parse_input_event(event)

func _touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	Input.parse_input_event(event)
	await _frames()

func _touch_move(index: int, point: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = relative
	Input.parse_input_event(event)
	await _frames()

func _capture(name: String) -> void:
	if capture_folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var filename := capture_folder.path_join(name + ".png")
	_expect(image.save_png(filename) == OK,"capture "+name)

func _run() -> void:
	main = load("res://Core/Main.tscn").instantiate()
	main.save_store = SectSave.new(main.data,path)
	root.add_child(main)
	await _frames(6)
	ui = main.hud
	view = main.view
	_expect(ui != null and view != null and main.game != null,"native main scene entered")
	_expect(ui.date_label.text.contains("春季 01日"),"Chinese date rendered in opening interface")
	_expect(ui.detail_labels["spirit"].text == "500" and ui.detail_labels["people"].text == "5","initial HUD resources")
	await _click_button("Speed0")
	_expect(main.game.calendar.speed == 0,"pause button controls real simulation")
	await _capture("01-宗门总览")

	var tabs := ["disciples","cultivation","inventory","market","settings","sect"]
	for page in tabs:
		await _click_button("Tab_"+page)
		_expect(ui.details.page == page,"opening tab "+page)
	await _click_button("Tab_build")
	await _click_button("Build_herb_field")
	_expect(view.preview_kind == "herb_field" and ui.details.build_kind == "herb_field","build catalog drives preview")
	var blocked := view.to_canvas(Vector2(9,7))
	await _touch(0,blocked,true)
	await _touch(0,blocked,false)
	var place_button := _button("Place") as Button
	_expect(place_button != null and place_button.disabled and "重叠" in ui.details._placement_note(),
		"invalid occupied preview disables construction")
	var cell := Vector2i(12,7)
	var point := view.to_canvas(Vector2(cell))
	var before: int = main.game.ledger.stock["wood"]
	await _touch(0,point,true)
	await _touch(0,point,false)
	_expect(view.preview_locked and view.selected == cell,"touch tap locks converted tile")
	_expect("可建造" in ui.details._placement_note(),"legal placement state visible")
	await _capture("02-触屏建造预览")
	await _click_button("Place")
	var site: SectBuilding = main.game.construction.by_cell(cell)
	_expect(site != null and site.kind == "herb_field","live confirm places herb field")
	_expect(main.game.ledger.stock["wood"] == before-22,"interface reflects exact resource debit")
	_expect(ui.details.page == "building","built facility details open")

	var center := Vector2(415,454)
	var camera_start := view.offset
	await _touch(0,center,true)
	await _touch_move(0,center+Vector2(38,18),Vector2(38,18))
	await _touch(0,center+Vector2(38,18),false)
	_expect(view.offset.distance_to(camera_start) > 20.0,"single-finger drag pans the camera")
	var first := Vector2(392,447)
	var second := Vector2(475,447)
	var zoom_start := view.zoom
	await _touch(0,first,true)
	await _touch(1,second,true)
	await _touch_move(1,second+Vector2(48,0),Vector2(48,0))
	await _touch(1,second+Vector2(48,0),false)
	await _touch(0,first,false)
	_expect(view.zoom > zoom_start*1.3,"pinch zoom uses both fingers")
	_expect(view.chosen_building == site.id if site != null else false,"pinch release does not select a new cell")
	camera_start = view.offset
	_mouse_button(center,true)
	await _frames(1)
	var mouse := InputEventMouseMotion.new()
	mouse.position = center + Vector2(-25,15)
	mouse.global_position = mouse.position
	mouse.relative = Vector2(-25,15)
	mouse.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(mouse)
	await _frames(1)
	_mouse_button(mouse.position,false)
	await _frames()
	_expect(view.offset.distance_to(camera_start) > 16.0,"mouse drag pans map")
	zoom_start = view.zoom
	_mouse_button(center,true,MOUSE_BUTTON_WHEEL_UP)
	await _frames()
	_expect(view.zoom > zoom_start,"mouse wheel zooms map")
	await _click_button("Map_home")

	var market_button := _button("Tab_market")
	var market_point := market_button.get_global_rect().get_center()
	await _touch(0,market_point,true)
	await _touch(0,market_point,false)
	_expect(ui.details.page == "market", "a touch also activates the real menu button")
	var spirit: int = main.game.ledger.stock["spirit"]
	await _click_button("Deal_sell_herb")
	_expect(main.game.ledger.stock["spirit"] == spirit+20,"market button posts live sale")
	await _click_button("Tab_disciples")
	var list: Array[Node] = ui.details.body.find_children("*","Button",true,false)
	_expect(list.size() == 5,"five separately selectable disciples")
	if not list.is_empty():
		var first_detail := list[0] as Control
		await _mouse_click(first_detail.get_global_rect().get_center())
		_expect(ui.details.page == "person" and ui.details.object_id == 1,"disciple detail opens from list")
		var priority := _button("WorkPriority") as OptionButton
		_expect(priority != null and priority.item_count >= 4,"priority selector contains usable modes")
		if priority != null:
			priority.select(1)
			priority.item_selected.emit(1)
			_expect(main.game.agents[1].priority == "production","priority widget updates the real actor")
	await _click_button("Tab_settings")
	await _click_button("Save")
	await _click_button("SlotSave_manual_1")
	_expect(FileAccess.file_exists(main.save_store.primary),"manual save through normal interface")
	if site != null:
		main.game.demolish(site.id)
	await _click_button("Tab_settings")
	await _click_button("Continue")
	_expect(ui.confirmation.visible,"continue prompts for snapshot confirmation")
	if ui.confirmation.visible:
		ui.confirmation.get_ok_button().pressed.emit()
	await _frames()
	_expect(main.game.construction.by_cell(cell) != null,"continue restores full saved settlement")

	await _click_button("Tab_settings")
	await _click_button("NewGame")
	_expect(ui.confirmation.visible,"new-game action prompts confirmation")
	if ui.confirmation.visible:
		ui.confirmation.get_ok_button().pressed.emit()
	await _frames()
	_expect(main.game.construction.buildings.size() == 4 and main.game.ledger.stock["spirit"] == 500,
		"confirmed new game resets starting values")
	main.game.calendar.seconds = 119.99
	main.game.advance(.225)
	await _frames(6)
	var auto: Dictionary = main.save_store.load_slot(SectSave.AUTO)
	_expect(auto.has("game") and auto["game"].calendar.day_index() == 2,"autosave on configured day boundary")

	if DisplayServer.get_name() != "headless":
		for target in [Vector2i(1600,720),Vector2i(960,540)]:
			root.size = target
			await _frames(14)
			_expect(root.size == target,"actual window size reached for %s" % target)
			_expect(ui.map_area.size.x > 650.0 and ui.details.get_rect().end.x <= ui.size.x,
				"landscape scaling keeps map and sidebar reachable for %s" % target)
			_expect(ui.toolbar.get_rect().end.y <= ui.size.y,"toolbar within frame for %s" % target)
			print("LAYOUT  window=%s logical=%s map=%s" % [root.size,ui.size,ui.map_area.size])
	for message in errors:
		printerr(message)
	for filename in [main.save_store.primary, main.save_store.backup, main.save_store.temporary, main.save_store.backup_temporary,main.save_store.slot_path(SectSave.AUTO)]:
		if FileAccess.file_exists(filename):
			DirAccess.remove_absolute(filename)
	DirAccess.remove_absolute(path)
	main.sound.shutdown()
	await create_timer(0.10).timeout
	print("INTERFACE  %d assertions, %d failures, renderer=%s" % [checks,errors.size(),DisplayServer.get_name()])
	quit(0 if errors.is_empty() else 1)
