extends Node

var data := SectData.new()
var art := SectArt.new()
var save_store := SectSave.new(data)
var game: SectSimulation
var view: SectWorldView
var input: SectMapInput
var hud: SectHud
var save_pending := false
var save_status := "尚未手动存档"
var previous_speed := 1
var closing := false
var rotation_preview := false

func _portrait_layout() -> bool:
	var pixels := get_window().size
	return OS.has_feature("android") or (rotation_preview and pixels.y > pixels.x)

func _update_display() -> void:
	var portrait := _portrait_layout()
	var target := SectDisplayLayout.PORTRAIT if portrait else SectDisplayLayout.LANDSCAPE
	if get_window().content_scale_size != target:
		get_window().content_scale_size = target
	if hud != null:
		if hud.is_portrait != portrait:
			hud.set_portrait(portrait)
		if OS.has_feature("android"):
			hud.set_physical_safe_area(DisplayServer.get_display_safe_area())

func _ready() -> void:
	get_tree().auto_accept_quit = false
	_update_display()
	view = SectWorldView.new()
	add_child(view)
	hud = SectHud.new()
	add_child(hud)
	hud.setup(art,view,data,_portrait_layout())
	_update_display()
	hud.command.connect(_command)
	hud.map_resized.connect(view.resize_frame)
	input = SectMapInput.new()
	input.view = view
	input.accepts = hud.accepts_map
	input.tapped.connect(_map_tap)
	input.pointed.connect(_pointer)
	add_child(input)
	hud.map_interrupted.connect(input.cancel_gesture)
	get_window().size_changed.connect(_update_display,CONNECT_DEFERRED)
	var saved := save_store.load_game()
	if saved.has("game"):
		_bind_game(saved["game"])
		save_status = saved["message"]
		hud.toast(save_status)
	else:
		_start_new()
		if saved["message"] != "暂无存档":
			save_status = saved["message"]
			hud.toast(save_status)
	hud.details.save_status = save_status

func _bind_game(simulation: SectSimulation) -> void:
	game = simulation
	previous_speed = maxi(1,game.calendar.speed)
	save_pending = false
	view.preview_kind = ""
	view.preview_locked = false
	view.hover = Vector2i(-1,-1)
	view.selected = Vector2i(-1,-1)
	view.chosen_building = 0
	view.chosen_person = 0
	view.configure(game,art)
	hud.bind_game(game)
	view.reset_camera()
	game.activity.connect(hud.record_activity)
	game.day_started.connect(_day_started)

func _start_new() -> void:
	var simulation := SectSimulation.new(data)
	simulation.start_new()
	_bind_game(simulation)

func _process(delta: float) -> void:
	if game == null:
		return
	game.advance(delta)
	if save_pending:
		save_pending = false
		_save(true)
	if game.calendar.speed > 0:
		view.queue_redraw()

func _day_started(day: int) -> void:
	if day % int(data.calendar["autosave_days"]) == 0:
		save_pending = true

func _save(automatic: bool) -> void:
	var problem := save_store.write(game)
	if problem.is_empty():
		save_status = "%s成功   %s %s" % ["自动存档" if automatic else "手动存档",
			game.calendar.label(),game.calendar.hour_label()]
	else:
		save_status = problem
	hud.details.save_status = save_status
	if not automatic or not problem.is_empty():
		hud.toast(save_status)
	hud.refresh()

func _notification(what: int) -> void:
	if game == null or closing:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and hud.is_portrait:
		if hud.confirmation.visible:
			hud.pending_confirmation.clear()
			hud.confirmation.hide()
			return
		if hud.details.visible:
			_command("close_drawer",null)
			return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		closing = true
		_save(true)
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		input.reset_gesture()
		_save(true)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_SPACE:
		_command("speed",previous_speed if game.calendar.speed == 0 else 0)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		if view.preview_kind.is_empty():
			_command("page","settings")
		else:
			_command("cancel_build",null)
		get_viewport().set_input_as_handled()

func _leave_preview() -> void:
	view.preview_kind = ""
	view.preview_locked = false
	view.selected = Vector2i(-1,-1)

func _pointer(cell: Vector2i) -> void:
	view.hover = cell
	view.queue_redraw()
	if not view.preview_kind.is_empty():
		hud.details.refresh()

func _map_tap(point: Vector2) -> void:
	var cell := view.cell_at(point)
	if not view.preview_kind.is_empty():
		if game.world.bounds().has_point(cell):
			view.selected = cell
			view.preview_locked = true
			hud.details.refresh()
			view.queue_redraw()
		return
	var item := view.item_at(point)
	if item.get("type") == "person":
		_open_person(item["id"])
	elif item.get("type") == "building":
		_open_building(item["id"])
	else:
		var building := game.construction.by_cell(cell)
		if building != null:
			_open_building(building.id)
		else:
			view.chosen_person = 0
			view.chosen_building = 0
			view.selected = cell
			view.queue_redraw()
			if hud.details.page in ["building","person"]:
				hud.open_page("sect")

func _open_building(id: int) -> void:
	if not game.construction.buildings.has(id):
		return
	_leave_preview()
	view.chosen_person = 0
	view.chosen_building = id
	hud.open_page("building",id)
	view.queue_redraw()

func _open_person(id: int) -> void:
	if not game.agents.has(id):
		return
	_leave_preview()
	view.chosen_building = 0
	view.chosen_person = id
	hud.open_page("person",id)
	view.queue_redraw()

func _command(action: String, value: Variant) -> void:
	match action:
		"page":
			_leave_preview()
			view.chosen_person = 0
			view.chosen_building = 0
			hud.open_page(value)
		"toggle_activity":
			if hud.details.visible and hud.details.page == "activity":
				hud.close_drawer()
			else:
				_leave_preview()
				hud.open_page("activity")
		"close_drawer":
			_leave_preview()
			hud.close_drawer()
		"choose_build":
			view.preview_kind = value
			view.preview_locked = false
			view.chosen_person = 0
			view.chosen_building = 0
			hud.open_page("build",0,value)
		"cancel_build":
			_leave_preview()
			hud.open_page("build")
		"place":
			if not view.preview_locked or input.block_confirmation:
				return
			var site := game.build(view.preview_kind,view.selected)
			if site != null:
				_open_building(site.id)
			else:
				hud.toast(game.construction.placement_problem(view.preview_kind,view.selected))
		"hall":
			for site: SectBuilding in game.construction.buildings.values():
				if site.kind == "hall":
					_open_building(site.id)
					view.focus(Vector2(site.origin) + Vector2.ONE)
					break
		"person":
			_open_person(int(value))
		"focus_person":
			var person: SectDisciple = game.agents.get(value)
			if person != null:
				hud.close_drawer()
				view.focus(person.position)
		"priority":
			if game.set_priority(value[0],value[1]):
				hud.toast("已更新弟子的工作优先级")
		"upgrade":
			if game.upgrade(int(value)):
				_open_building(int(value))
		"ask_demolish":
			var site: SectBuilding = game.construction.buildings.get(value)
			if site != null:
				hud.ask("拆除"+site.definition["name"],"确认拆除这座设施？正在进行的工作将取消。","demolish",value)
		"demolish":
			if game.demolish(int(value)):
				view.chosen_building = 0
				hud.open_page("sect")
			else:
				hud.toast(game.construction.demolition_problem(game.construction.buildings.get(value)))
		"trade":
			if not game.trade(value):
				hud.toast(game.ledger.problem(data.game["market"][value]["delta"]))
		"speed":
			var speed := int(value)
			if game.calendar.change_speed(speed) and speed > 0:
				previous_speed = speed
		"zoom_in", "zoom_out":
			var factor := float(data.game["camera"]["zoom_step"])
			view.zoom_by(factor if action == "zoom_in" else 1.0/factor,hud.map_area.get_center())
		"home":
			view.reset_camera()
		"save":
			_save(false)
		"continue":
			var saved := save_store.load_game()
			if saved.has("game"):
				_bind_game(saved["game"])
				hud.open_page("settings")
			save_status = saved["message"]
			hud.details.save_status = save_status
			hud.toast(save_status)
		"ask_new":
			hud.ask("新建游戏","开辟新的宗门？新进度将在下次存档时写入主档。","new")
		"new":
			_start_new()
			save_status = "新宗门尚未存档"
			hud.details.save_status = save_status
			hud.toast("新宗门已建立")
	view.queue_redraw()
	hud.refresh()
