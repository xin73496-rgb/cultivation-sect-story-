extends SceneTree
## Run in a graphics window. Events use physical window coordinates just as on Android.

var main
var hud: SectHud
var view: SectWorldView
var capture_folder := ""
var checks := 0
var errors: Array[String] = []
var profile := "user://tests_v011_phone_%d" % OS.get_process_id()

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("PortraitSuite requires a graphical Godot run.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var option := args.find("--capture")
	if option >= 0 and option + 1 < args.size():
		capture_folder = args[option+1]
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)

func _frames(count := 3) -> void:
	for frame in range(count):
		await process_frame

func _find(key: String) -> Control:
	return hud.find_child(key,true,false) as Control

func _button_point(key: String) -> Vector2:
	var control := _find(key)
	_check(control != null and control.is_visible_in_tree(),"reachable control "+key)
	return control.get_global_rect().get_center() if control != null else Vector2.ZERO

func _physical(point: Vector2) -> Vector2:
	return point * Vector2(root.size) / hud.size

func _press(index: int, point: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _physical(point)
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	await _frames()

func _drag(index: int, before: Vector2, after: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _physical(after)
	event.relative = _physical(after-before)
	Input.parse_input_event(event)
	await _frames()

func _tap(point: Vector2) -> void:
	await _press(0,point,true)
	await _press(0,point,false)

func _tap_button(key: String) -> void:
	var control := _find(key)
	if control != null and hud.details.scroll.is_ancestor_of(control):
		hud.details.scroll.ensure_control_visible(control)
		await _frames()
	await _tap(_button_point(key))

func _capture(name: String) -> void:
	if capture_folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(capture_folder.path_join(name+".png")) == OK,"captured "+name)

func _run() -> void:
	root.size = Vector2i(720,1280)
	Input.emulate_touch_from_mouse = true
	main = load("res://Core/Main.tscn").instantiate()
	main.rotation_preview = true
	main.save_store = SectSave.new(main.data,profile)
	root.add_child(main)
	await _frames(9)
	hud = main.hud
	view = main.view
	await _tap_button("PhoneSpeed0")
	_check(main.game.calendar.speed == 0,"portrait clock speed responds to a finger")
	_check(hud.is_portrait and root.content_scale_size == Vector2i(720,1280),"portrait base uses 720×1280")
	_check(not hud.details.visible and hud.map_area.size.y > hud.size.y*0.60,"main map dominates the portrait screen")
	_check(hud.phone.resources["people"].text == "5" and hud.phone.level_label.text.contains("1"),
		"phone header includes people and sect level")
	await _capture("01-竖屏宗门")

	await _test_layout_ratios()
	await _test_construction()
	await _test_detail_pages()
	await _test_v012_controls()
	await _test_rotation()
	for message in errors:
		printerr(message)
	main.sound.shutdown()
	await create_timer(0.10).timeout
	print("PORTRAIT  %d checks, %d failures" % [checks,errors.size()])
	quit(0 if errors.is_empty() else 1)

func _test_layout_ratios() -> void:
	for resolution in [Vector2i(720,1280),Vector2i(720,1560),Vector2i(720,1600),Vector2i(360,800)]:
		root.size = resolution
		await _frames(12)
		var edge := 8 if resolution.x == 720 else 4
		var notch := 54 if resolution.x == 720 else 27
		var navigation := 44 if resolution.x == 720 else 22
		hud.set_physical_safe_area(Rect2i(edge,notch,resolution.x-edge*2,resolution.y-notch-navigation))
		await _frames(4)
		var inside := hud._safe_rect()
		_check(root.size == resolution and hud.is_portrait,"actual portrait window "+str(resolution))
		_check(inside.encloses(hud.phone.top.get_rect()),"header fits simulated cutout and status bar")
		_check(inside.encloses(hud.phone.toolbar.get_rect()),"navigation fits simulated system bar and cutout")
		_check(hud.map_area.size.y > hud.size.y*0.53,"touch map stays large between safe controls")
		_check(_find("PhoneTab_build").size.x >= 95.0 and _find("PhoneTab_build").size.y >= 90.0,
			"primary touch target stays roomy")
		print("PHONE  pixels=%s, logical=%s, safe=%s, map=%s" % [root.size,hud.size,inside,hud.map_area.size])
		if resolution == Vector2i(360,800):
			await _tap_button("PhoneTab_market")
			_check(hud.details.visible and hud.details.page == "market","scaled down phone can tap a navigation item")
			await _tap_button("CloseDrawer")
	root.size = Vector2i(720,1280)
	hud.set_physical_safe_area(Rect2i())
	await _frames(12)

func _test_construction() -> void:
	await _tap_button("PhoneTab_build")
	_check(hud.details.visible and hud.details.page == "build" and hud.phone.shade.visible,
		"construction catalog is a modal drawer")
	_check(hud.details.size.y < hud.size.y*0.65,"catalog does not occupy the whole screen")
	await _capture("02-建造底部抽屉")
	var before := view.offset
	var background := Vector2(335,300)
	await _press(0,background,true)
	await _drag(0,background,background+Vector2(55,32))
	await _press(0,background+Vector2(55,32),false)
	_check(view.offset.is_equal_approx(before) and view.chosen_building == 0,
		"touches on the modal shade cannot reach the map")

	var scroller := hud.details.scroll
	var scroll_rect := scroller.get_global_rect()
	var lower := Vector2(scroll_rect.get_center().x,scroll_rect.end.y-28.0)
	await _press(0,lower,true)
	await _drag(0,lower,lower-Vector2(0,70))
	await _drag(0,lower-Vector2(0,70),lower-Vector2(0,165))
	await _press(0,lower-Vector2(0,165),false)
	_check(scroller.scroll_vertical > 0,"a finger scrolls the catalog")
	_check(hud.details.build_kind.is_empty() and view.offset.is_equal_approx(before),
		"scrolling a drawer neither starts construction nor pans the map")
	scroller.scroll_vertical = 0
	await _frames(5)

	await _tap_button("Build_herb_field")
	_check(view.preview_kind == "herb_field" and hud.details.is_placement() and not hud.phone.shade.visible,
		"choosing a facility switches to a map placement tray")
	var place := _find("Place") as Button
	_check(place != null and place.disabled,"confirmation is disabled before a cell is selected")
	var at := Vector2i(12,7)
	var start := view.to_canvas(Vector2(at))
	var buildings: int = main.game.construction.buildings.size()
	var wood: int = main.game.ledger.stock["wood"]
	before = view.offset
	await _press(0,start,true)
	await _drag(0,start,start+Vector2(50,35))
	await _press(0,start+Vector2(50,35),false)
	_check(not view.offset.is_equal_approx(before) and not view.preview_locked,
		"dragging the map cannot lock a building location")
	_check(main.game.construction.buildings.size() == buildings,"dragging never spends on construction")

	var pinch_a := hud.map_area.get_center()-Vector2(32,85)
	var pinch_b := _button_point("Place")
	var zoom_before := view.zoom
	await _press(0,pinch_a,true)
	await _press(1,pinch_b,true)
	await _drag(0,pinch_a,pinch_a-Vector2(30,62))
	await _press(1,pinch_b,false)
	await _press(0,pinch_a-Vector2(30,62),false)
	_check(view.zoom > zoom_before and not view.preview_locked,
		"pinch across a tray button zooms and never locks a cell")
	_check(main.game.construction.buildings.size() == buildings,"pinching cannot place a building")

	view.focus(Vector2(9,7))
	await _frames(4)
	await _tap(view.to_canvas(Vector2(9,7)))
	_check(view.preview_locked and place.disabled,"an occupied cell stays illegal after zoom")
	view.focus(Vector2(at))
	await _frames(4)
	var target := view.to_canvas(Vector2(at))
	_check(view.cell_at(target) == at and hud.accepts_map(target),"zoomed isometric center resolves to the intended tile")
	await _tap(target)
	_check(view.selected == at and not place.disabled,"a single tap after a pinch selects the correct cell")
	await _capture("03-确认建造")

	before = view.offset
	await _press(0,target,true)
	await _drag(0,target,_button_point("Place"))
	await _press(0,_button_point("Place"),false)
	_check(main.game.construction.buildings.size() == buildings and not view.offset.is_equal_approx(before),
		"lifting a drag over confirmation cannot construct or spend")
	var final := view.frame.get_center()
	await _press(0,final,true)
	await _press(0,final,false,true)
	_check(view.selected == at and main.game.construction.buildings.size() == buildings,
		"a canceled touch cannot alter the selected position")
	var confirm_point := _button_point("Place")
	var map_point := view.frame.get_center()
	await _press(0,confirm_point,true)
	await _press(1,map_point,true)
	await _drag(1,map_point,map_point+Vector2(39,33))
	await _press(1,map_point+Vector2(39,33),false)
	await _press(0,confirm_point,false)
	_check(main.game.construction.buildings.size() == buildings,
		"a two-finger gesture that starts on confirmation cannot construct")
	await _tap_button("Place")
	var field: SectBuilding = main.game.construction.by_cell(at)
	_check(field != null and field.kind == "herb_field" and main.game.ledger.stock["wood"] == wood-22,
		"confirmation places the chosen field and debits production resources once")
	_check(hud.details.visible and hud.details.page == "building" and hud.phone.shade.visible,
		"building detail opens as a modal after confirmed construction")

	await _tap_button("CloseDrawer")
	await _tap_button("PhoneTab_build")
	await _tap_button("Build_herb_field")
	await _tap_button("CancelPlacement")
	_check(view.preview_kind.is_empty() and hud.details.page == "build" and hud.phone.shade.visible,
		"cancel returns to the catalog without placing")
	_check(main.game.construction.buildings.size() == buildings+1,"cancel leaves the settlement unchanged")
	await _tap_button("CloseDrawer")

	view.zoom_by(50.0,view.frame.get_center())
	var last: Vector2i = main.game.world.size-Vector2i.ONE
	for corner in [Vector2i.ZERO, Vector2i(last.x,0), Vector2i(0,last.y), last]:
		view.pan(view.frame.get_center()-view.to_canvas(Vector2(corner)))
		var projected := view.to_canvas(Vector2(corner))
		_check(hud.accepts_map(projected) and view.cell_at(projected) == corner,
			"map corner can be centered and selected at maximum zoom "+str(corner))
	view.reset_camera()
	if field != null:
		view.focus(Vector2(field.origin))
		await _frames(4)
		var building_point := _pick_point("building",field.id)
		_check(building_point != Vector2.ZERO,"field sprite has a visible touch target")
		await _tap(building_point)
		_check(hud.details.page == "building" and hud.details.object_id == field.id,
			"a direct tap on the map opens the building")
		await _tap_button("CloseDrawer")

	var person: SectDisciple = main.game.agents[1]
	view.focus(person.position)
	await _frames(4)
	var person_point := _pick_point("person",person.id)
	_check(person_point != Vector2.ZERO,"disciple sprite has a visible touch target")
	await _tap(person_point)
	_check(hud.details.page == "person" and hud.details.object_id == person.id,
		"a direct tap on the map opens the disciple")
	await _tap_button("CloseDrawer")
	view.reset_camera()

func _pick_point(type: String, id: int) -> Vector2:
	for item in view.ordered:
		if item.get("type") != type or item.get("id") != id:
			continue
		var bounds: Rect2 = item["box"]
		for y in range(0,int(bounds.size.y),3):
			for x in range(0,int(bounds.size.x),3):
				var point := view.offset+(bounds.position+Vector2(x,y))*view.zoom
				if not hud.accepts_map(point):
					continue
				var sprite := view.item_at(point)
				if sprite.get("type") == type and sprite.get("id") == id:
					return point
	return Vector2.ZERO

func _test_detail_pages() -> void:
	await _tap_button("PhoneTab_disciples")
	_check(hud.details.page == "disciples","disciple roster is available")
	var detail := hud.details.body.find_children("*","Button",true,false)[0] as Button
	await _tap(detail.get_global_rect().get_center())
	_check(hud.details.page == "person" and hud.details.object_id == 1,"finger opens an individual disciple")
	await _tap_button("CloseDrawer")
	await _tap_button("PhoneNews")
	_check(hud.details.page == "activity" and hud.details.visible,"sect activity unfolds in its own history drawer")
	var history := _find("ActivityHistory") as Label
	_check(history != null and history.text.contains("开宗物资") and history.text.contains("灵药田"),
		"history includes both opening and new activity")
	await _tap_button("CloseDrawer")
	_check(not hud.details.visible,"sect activity collapses to the activity strip")
	await _tap_button("PhoneTab_menu")
	await _tap_button("More_inventory")
	_check(hud.details.page == "inventory","warehouse is available through the secondary menu")
	await _tap_button("PhoneTab_menu")
	await _tap_button("More_sect")
	_check(hud.details.page == "sect","sect management is available through the secondary menu")
	await _tap_button("PhoneTab_menu")
	await _tap_button("More_settings")
	_check(hud.details.page == "settings","settings are available through the secondary menu")
	var camera := view.offset
	main._command("ask_new",null)
	await _frames(6)
	_check(hud.confirmation.visible and not hud.accepts_map(view.frame.get_center()),
		"a confirmation window blocks map interaction")
	hud.confirmation.hide()
	await _frames()
	_check(view.offset.is_equal_approx(camera),"confirmation did not move the map")
	await _tap_button("CloseDrawer")

func _test_rotation() -> void:
	var center := view.frame.get_center()
	var previous := view.selected
	await _press(0,center,true)
	root.size = Vector2i(1280,720)
	await _frames(14)
	_check(not hud.is_portrait and hud.details.visible and root.content_scale_size == Vector2i(1280,720),
		"orientation change reflows into the original landscape composition")
	await _press(0,view.frame.get_center(),false)
	_check(view.selected == previous,"releasing a touch across rotation does not select")
	root.size = Vector2i(720,1280)
	await _frames(14)
	_check(hud.is_portrait and root.content_scale_size == Vector2i(720,1280) \
		and hud.map_area.size.x >= 700.0,"rotation back restores portrait navigation and viewport")


func _test_v012_controls() -> void:
	var field: SectBuilding = main.game.construction.by_cell(Vector2i(12,7))
	_check(field != null,"field exists for upgrade preview")
	if field != null:
		view.focus(Vector2(field.origin))
		await _frames()
		await _tap(_pick_point("building",field.id))
		var quote := _find("UpgradePreview") as Label
		_check(quote != null and quote.text.contains("2 → 3") and quote.text.contains("灵药 +4 → 灵药 +5"),
			"upgrade preview shows before and after production and capacity")
		await _tap_button("Demolish")
		_check(hud.confirmation.visible and hud.confirmation.dialog_text.contains("木材 +11"),
			"demolition dialog lists actual return")
		if hud.confirmation.visible:
			hud.confirmation.get_cancel_button().pressed.emit()
		await _frames()
		_check(main.game.construction.buildings.has(field.id),"cancel demolition preserves facility")
		await _tap_button("CloseDrawer")

	var spot := view.frame.get_center()
	var selection := view.selected
	await _press(0,spot,true)
	await create_timer(0.62).timeout
	await _press(0,spot,false)
	_check(view.selected == selection and hud.notification.visible,"long press inspects terrain without selecting")

	await _tap_button("PhoneTab_menu")
	await _tap_button("More_settings")
	await _tap_button("Save")
	_check(hud.details.page == "saves", "settings opens the five-slot interface")
	await _tap_button("SlotSave_manual_1")
	var spirit: int = main.game.ledger.stock["spirit"]
	var herbs: int = main.game.ledger.stock["herb"]
	_check(FileAccess.file_exists(main.save_store.primary),"phone writes manual slot")
	await _capture("04-存档槽位")
	await _tap_button("PhoneTab_market")
	await _tap_button("LotsPlus_sell_herb")
	await _tap_button("Deal_sell_herb")
	_check(main.game.ledger.stock["spirit"] == spirit+40 and main.game.ledger.stock["herb"] == herbs-10,
		"phone batch quantity updates the actual stocks")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(FileAccess.file_exists(main.save_store.slot_path(SectSave.AUTO)),"lifecycle event creates automatic snapshot")
	await _tap_button("PhoneTab_menu")
	await _tap_button("More_settings")
	await _tap_button("Save")
	await _tap_button("SlotLoad_manual_1")
	_check(hud.confirmation.visible,"manual slot prompts before reading")
	if hud.confirmation.visible:
		hud.confirmation.get_ok_button().pressed.emit()
	await _frames(6)
	_check(main.game.ledger.stock["spirit"] == spirit and main.game.ledger.stock["herb"] == herbs 		and hud.phone.resources["spirit"].text == str(spirit),"manual restore refreshes actual resource bar after lifecycle autosave")
	await _tap_button("CloseDrawer")
	for id in main.save_store.slots():
		var path := main.save_store.slot_path(id) as String
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(main.save_store.directory)
