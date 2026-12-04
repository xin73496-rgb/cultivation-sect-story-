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
var recovery_required := false
@onready var sound: SectAudio = $PresentationAudio

func _portrait_layout() -> bool:
	var pixels := get_window().size
	return OS.has_feature("android") or ((rotation_preview or OS.has_feature("web")) and pixels.y > pixels.x)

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
	input.long_pressed.connect(_map_long_press)
	input.pointed.connect(_pointer)
	add_child(input)
	hud.map_interrupted.connect(input.cancel_gesture)
	get_window().size_changed.connect(_update_display,CONNECT_DEFERRED)
	hud.details.save_store = save_store
	var saved := save_store.load_recent()
	if saved.has("game"):
		_bind_game(saved["game"])
		save_status = saved["message"]
		var warnings: PackedStringArray = saved["warnings"]
		if not warnings.is_empty():
			save_status += "。%s" % "；".join(warnings)
		hud.toast(save_status)
	else:
		recovery_required = saved.get("requires_choice",false)
		_start_new()
		if recovery_required:
			game.calendar.change_speed(0)
			save_status = saved["message"] + "，请选择恢复备份或确认新建"
			hud.open_page("saves")
			hud.toast(save_status)
	hud.details.save_status = save_status

func _bind_game(simulation: SectSimulation) -> void:
	game = simulation
	sound.bind_game(game)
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
	if game == null or recovery_required:
		return
	game.advance(delta)
	if save_pending:
		save_pending = false
		_save(SectSave.AUTO)
	if game.calendar.speed > 0:
		view.queue_redraw()

func _day_started(day: int) -> void:
	if day % int(data.calendar["autosave_days"]) == 0:
		save_pending = true

func _save(id: String) -> void:
	if recovery_required:
		return
	var problem := save_store.write(game,id)
	if problem.is_empty():
		save_status = "%s成功   %s %s" % [SectSave.NAMES[id],game.calendar.label(),game.calendar.hour_label()]
	else:
		save_status = problem
	hud.details.save_status = save_status
	if id != SectSave.AUTO:
		hud.open_page("saves")
	if id != SectSave.AUTO or not problem.is_empty():
		hud.toast(save_status)
	hud.refresh()

func _request_load(saved: Dictionary) -> void:
	if not saved.has("game"):
		save_status = saved["message"]
		hud.details.save_status = save_status
		hud.open_page("saves")
		hud.toast(save_status)
		return
	var id: String = saved["slot"]
	var candidate: SectSimulation = saved["game"]
	var title := "恢复备份" if id == SectSave.BACKUP else "读取存档"
	hud.ask(title,"%s · %s\n%s %s\n确认以这份进度继续游戏？" % [SectSave.NAMES[id],
		candidate.sect_name,candidate.calendar.label(),candidate.calendar.hour_label()],
		"load_slot",[id,saved["written"]])

func _load_slot(request: Array) -> void:
	var saved := save_store.load_slot(request[0])
	if not saved.has("game") or saved["written"] != request[1]:
		hud.toast("该槽位已变更或不可读取，请重新选择")
		hud.open_page("saves")
		return
	recovery_required = false
	_bind_game(saved["game"])
	save_status = saved["message"]
	hud.details.save_status = save_status
	hud.open_page("saves")
	hud.toast(save_status)


func _notification(what: int) -> void:
	if game == null or closing:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and hud.is_portrait:
		if hud.confirmation.visible:
			hud.confirmation.cancel()
			return
		if hud.details.visible:
			_command("close_drawer",null)
			return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		closing = true
		_save(SectSave.AUTO)
		sound.shutdown()
		await get_tree().process_frame
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		sound.set_suspended(true)
		input.reset_gesture()
		_save(SectSave.AUTO)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		sound.set_suspended(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if hud.confirmation.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			hud.confirmation.cancel()
		get_viewport().set_input_as_handled()
		return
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

func _map_long_press(point: Vector2) -> void:
	var cell := view.cell_at(point)
	if game.world.bounds().has_point(cell):
		var facility := game.construction.by_cell(cell)
		var land := {"grass":"草地","dirt":"泥地","road":"青石路","water":"水域","tree":"林地","rock":"岩石"}
		var name: String = facility.definition["name"] if facility != null else land[game.world.terrain(cell)]
		hud.toast("%02d，%02d · %s" % [cell.x+1,cell.y+1,name])

func _map_tap(point: Vector2) -> void:
	sound.allow_playback()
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
	sound.allow_playback()
	if action not in ["audio_option","effect_quality","market_quantity"]:
		sound.play_cue("click")
	if recovery_required and action not in ["page","continue","ask_load","load_slot","ask_new","new","close_drawer","toggle_activity","home","zoom_in","zoom_out"]:
		hud.toast("请先从存档管理恢复或确认新建")
		return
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
			view.chosen_person = 0
			view.chosen_building = 0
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
				view.chosen_building = 0
				view.chosen_person = person.id
				view.focus(person.position,true)
		"priority":
			if game.set_priority(value[0],value[1]):
				hud.toast("已更新弟子的工作优先级")
		"ask_upgrade":
			var site: SectBuilding = game.construction.buildings.get(value)
			var problem := game.construction.upgrade_problem(site)
			if problem.is_empty():
				hud.ask("升级" + site.definition["name"],hud.details.upgrade_quote(site),"upgrade",[site.id,site.level])
			else:
				hud.toast(problem)
		"upgrade":
			if game.upgrade(value[0],value[1]):
				_open_building(value[0])
			else:
				hud.toast(game.construction.upgrade_problem(game.construction.buildings.get(value[0]),value[1]))
		"ask_demolish":
			var site: SectBuilding = game.construction.buildings.get(value)
			if site != null:
				var workers := PackedStringArray()
				for id in site.reservations:
					var person: SectDisciple = game.agents[id]
					workers.append(person.name + " · " + game.task_label(person))
				var refund := game.describe_resources(game.construction.refund(site),true)
				var impact := game.construction.refund_rule(site) + "\n释放地块并重新分配任务"
				if site.definition.get("storage",false):
					impact += "，仓储容量下降"
				hud.ask("拆除" + site.definition["name"],"%d 阶 · 返还 %s\n%s\n%s" % [
					site.level,refund if not refund.is_empty() else "0",
					"当前无任务" if workers.is_empty() else "当前  " + "、".join(workers),impact],"demolish",value)
		"demolish":
			if game.demolish(int(value)):
				view.chosen_building = 0
				hud.open_page("sect")
			else:
				hud.toast(game.construction.demolition_problem(game.construction.buildings.get(value)))
		"market_quantity":
			var current: Array = value[1]
			var cap := game.market.max_lots(value[0])
			current[0] = maxi(1,cap) if value[2] == 0 else clampi(current[0]+value[2],1,maxi(1,cap))
		"trade":
			var lots: int = value[1][0]
			if not game.trade(value[0],lots):
				hud.toast(game.market.problem(value[0],lots))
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
			hud.open_page("saves")
		"ask_save":
			var id: String = value
			if save_store.load_slot(id)["message"] == SectSave.NO_SAVE:
				_save(id)
			else:
				hud.ask("覆盖存档","用当前进度覆盖%s？原有有效快照将进入备份槽。" % SectSave.NAMES[id],
					"save_slot",id)
		"save_slot":
			_save(value)
		"continue":
			_request_load(save_store.load_recent())
		"ask_load":
			_request_load(save_store.load_slot(value))
		"load_slot":
			_load_slot(value)
		"feedback":
			game.options["feedback"] = bool(value)
		"effect_quality":
			game.options["effects"] = clampi(int(value),0,2)
		"audio_option":
			var key: String = value[0]
			if key == "muted":
				game.options[key] = bool(value[1])
			elif key in ["music","sfx","ambience"]:
				game.options[key] = clampf(float(value[1]),0.0,1.0)
			sound.update_mix()
			return
		"ask_new":
			hud.ask("新建游戏","开辟新的宗门？后续自动存档会写入自动槽。","new")
		"new":
			recovery_required = false
			_start_new()
			save_status = "新宗门尚未存档"
			hud.details.save_status = save_status
			hud.toast("新宗门已建立")
	view.queue_redraw()
	hud.refresh()
