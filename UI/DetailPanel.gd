class_name SectDetails
extends PanelContainer

signal command(name: String, value: Variant)

var style: SectStyle
var art: SectArt
var game: SectSimulation
var map: SectWorldView
var page := "sect"
var object_id := 0
var build_kind := ""
var body: VBoxContainer
var scroll: ScrollContainer
var show_name: Label
var show_icon: TextureRect
var close_button: Button
var actions_area: MarginContainer
var mobile := false
var activity_notices: Array[Dictionary] = []
var activity_revision := 0
var history_stamp := Vector2i(-1,-1)
var history_text := ""
var bindings: Array[Array] = []
var save_status := "手动存档可写入当前进度"

func setup(ui: SectStyle, assets: SectArt, view: SectWorldView) -> void:
	style = ui
	art = assets
	map = view
	add_theme_stylebox_override("panel",style.box(SectStyle.PANEL,Color("#65816b"),9))
	var whole := style.column(0)
	add_child(whole)
	var bar_content := style.row(10)
	show_icon = style.picture(art.icon("sect"),Vector2(28,28))
	bar_content.add_child(show_icon)
	show_name = style.label("宗门",21,SectStyle.GOLD,true)
	show_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_content.add_child(show_name)
	close_button = style.button("收起",null,76)
	close_button.name = "CloseDrawer"
	close_button.custom_minimum_size.x = 108
	close_button.add_theme_font_size_override("font_size",24)
	close_button.pressed.connect(func(): command.emit("close_drawer",null))
	close_button.hide()
	bar_content.add_child(close_button)
	whole.add_child(style.card(bar_content,Color("#30493e"),Color("#607766"),12,7))
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	whole.add_child(scroll)
	actions_area = style.pad(16,8)
	actions_area.hide()
	whole.add_child(actions_area)

func set_mobile(enabled: bool) -> void:
	mobile = enabled
	close_button.visible = enabled
	show_name.add_theme_font_size_override("font_size",28 if enabled else 21)
	scroll.scroll_deadzone = 16 if enabled else 0

func is_placement() -> bool:
	return page == "build" and not build_kind.is_empty()

func reset_activity() -> void:
	activity_notices.clear()
	activity_revision += 1

func remember_activity(message: String) -> void:
	activity_notices.push_front({"reason": message, "moment": game.calendar.seconds, "delta": {}})
	if activity_notices.size() > game.ledger.journal_limit:
		activity_notices.pop_back()
	activity_revision += 1

func latest_activity() -> String:
	if game.ledger.journal.is_empty():
		return "暂无动态"
	var entry: Dictionary = game.ledger.journal.back()
	if not activity_notices.is_empty() and activity_notices[0]["moment"] >= entry["moment"]:
		return activity_notices[0]["reason"]
	return entry["reason"]

func populate(key: String, id := 0, kind := "") -> void:
	page = key
	object_id = id
	build_kind = kind
	bindings.clear()
	actions_area.hide()
	for child in actions_area.get_children():
		actions_area.remove_child(child)
		child.queue_free()
	for child in scroll.get_children():
		scroll.remove_child(child)
		child.queue_free()
	var inner := style.pad(16,14) if mobile else style.pad(12,11)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	body = style.column(13 if mobile else 9)
	inner.add_child(body)
	scroll.set_deferred("scroll_vertical",0)
	match page:
		"build": _build()
		"disciples": _disciples()
		"person": _person()
		"cultivation": _cultivation()
		"inventory": _inventory()
		"market": _market()
		"building": _building()
		"settings": _settings()
		"activity": _activity()
		"menu": _menu()
		_: _sect()
	refresh()

func refresh() -> void:
	for binding in bindings:
		var target: Object = binding[0]
		var getter: Callable = binding[2]
		if is_instance_valid(target):
			target.set(binding[1],getter.call())

func _bind(target: Object, property: StringName, getter: Callable) -> void:
	bindings.append([target,property,getter])

func _heading(icon: String, title: String) -> void:
	show_name.text = title
	show_icon.texture = art.icon(icon)

func _label(text: String, size: int, tint := SectStyle.LIGHT, display := false) -> Label:
	return style.label(text,size+7 if mobile else size,tint,display)

func _wrapped(text: String, tint := SectStyle.MUTED, size := 15) -> Label:
	return style.wrapped(text,tint,size+7 if mobile else size)

func _section(text: String) -> void:
	body.add_child(_label(text,15,SectStyle.GOLD))

func _text(text: String, color := SectStyle.MUTED) -> void:
	body.add_child(_wrapped(text,color))

func _button(container: Container, text: String, action: String, payload: Variant = null, primary := false) -> Button:
	var button := style.button(text,null,88 if mobile else 40)
	if mobile:
		button.add_theme_font_size_override("font_size",24)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func(): command.emit(action,payload))
	if primary:
		style.accent(button)
	container.add_child(button)
	return button

func _meter(parent: Container, getter: Callable) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.min_value = 0.0
	meter.max_value = 1.0
	meter.step = 0.0
	meter.show_percentage = false
	meter.custom_minimum_size.y = 8
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(meter)
	_bind(meter,"value",getter)
	return meter

func _resources(delta: Dictionary, signed_values := false) -> String:
	var texts := PackedStringArray()
	for key in delta:
		var amount := int(delta[key])
		var number := ("%+d" % amount) if signed_values else str(absi(amount))
		texts.append("%s %s" % [game.data.resources[key]["label"],number])
	return "  ·  ".join(texts)

func _sect() -> void:
	_heading("sect","宗门总览")
	var identity := style.row(9)
	var seal := style.picture(art.icon("building_hall"),Vector2(62,60))
	identity.add_child(seal)
	var title := style.column(2)
	identity.add_child(title)
	title.add_child(_label(game.sect_name,26,SectStyle.LIGHT,true))
	title.add_child(_label("宗门 %d 级   ·   %s" % [game.sect_level,game.data.game["initial"]["valley_name"]],14,SectStyle.JADE))
	body.add_child(style.card(identity,Color("#314d42"),Color("#647a62"),8,7))
	_section("山门经营")
	var people := _label("",15)
	var facilities := _label("",15)
	var status := style.column(5)
	status.add_child(people)
	status.add_child(facilities)
	body.add_child(style.card(status))
	_bind(people,"text",func():
		var busy := 0
		for person: SectDisciple in game.agents.values():
			if person.state != "IDLE":
				busy += 1
		return "在岗弟子      %d / %d" % [busy,game.agents.size()])
	_bind(facilities,"text",func():
		var count := 0
		for site: SectBuilding in game.construction.buildings.values():
			if not site.job().is_empty():
				count += 1
		return "已建设施      %d 座" % count)
	var actions := style.row()
	_button(actions,"打开建造","page","build",true).name = "OpenConstruction"
	_button(actions,"查看大殿","hall")
	body.add_child(actions)
	_section("近期账目")
	var daily := _wrapped("",SectStyle.MUTED,14)
	body.add_child(style.card(daily,Color("#213b33"),Color("#496455"),10,8))
	_bind(daily,"text",func(): return _journal(3))
	_text("建造灵药田后，弟子会自行采药。可将灵药卖作灵石，再从交易中购买粮食。",SectStyle.MUTED)

func _build() -> void:
	_heading("build","建造")
	if build_kind.is_empty():
		_text("选择设施，再到地图上确认位置。")
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation",7)
		grid.add_theme_constant_override("v_separation",7)
		body.add_child(grid)
		for kind in game.data.buildings:
			var spec: Dictionary = game.data.buildings[kind]
			var button := style.button(spec["name"],art.icon("building_"+kind),86 if mobile else 48)
			button.name = "Build_" + kind
			button.add_theme_font_size_override("font_size",23 if mobile else 13)
			button.add_theme_constant_override("icon_max_width",40 if mobile else 25)
			button.add_theme_constant_override("h_separation",3)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.tooltip_text = _resources(spec["cost"])
			button.pressed.connect(func(): command.emit("choose_build",kind))
			grid.add_child(button)
		return
	var spec: Dictionary = game.data.buildings[build_kind]
	if mobile:
		_build_placement(spec)
		return
	var choice := style.row()
	choice.add_child(style.picture(art.icon("building_"+build_kind),Vector2(58,52)))
	var title := style.column(2)
	choice.add_child(title)
	title.add_child(_label(spec["name"],22,SectStyle.LIGHT,true))
	title.add_child(_label("%d × %d 格   ·   %s" % [spec["size"][0],spec["size"][1],spec["category"]],14,SectStyle.JADE))
	body.add_child(style.card(choice))
	_text(spec["description"])
	_section("建造耗费")
	body.add_child(style.card(_wrapped(_resources(spec["cost"]),SectStyle.GOLD,15)))
	var hint := _wrapped("",SectStyle.JADE,15)
	body.add_child(hint)
	_bind(hint,"text",_placement_note)
	_bind(hint,"modulate",func(): return Color.WHITE if _placement_error().is_empty() else Color("#ffc5aa"))
	var place := _button(body,"确认建造","place",null,true)
	place.name = "Place"
	_bind(place,"disabled",func(): return not map.preview_locked or not _placement_error().is_empty())
	_button(body,"返回建筑列表","cancel_build")

func _build_placement(spec: Dictionary) -> void:
	_heading("build",spec["name"])
	_text(_resources(spec["cost"]),SectStyle.GOLD)
	var hint := _wrapped("",SectStyle.JADE,16)
	body.add_child(hint)
	_bind(hint,"text",_placement_note)
	_bind(hint,"modulate",func(): return Color.WHITE if _placement_error().is_empty() else Color("#ffc5aa"))
	var row := style.row(10)
	var confirm := _button(row,"确认建造","place",null,true)
	confirm.name = "Place"
	_bind(confirm,"disabled",func(): return not map.preview_locked or not _placement_error().is_empty())
	_button(row,"取消","cancel_build").name = "CancelPlacement"
	actions_area.add_child(row)
	actions_area.show()

func _placement_error() -> String:
	var at := map.build_cell()
	if not game.world.bounds().has_point(at):
		return "点击地图选定施工地块"
	return game.construction.placement_problem(build_kind,at)

func _placement_note() -> String:
	var problem := _placement_error()
	if not problem.is_empty():
		return problem
	var at := map.build_cell()
	return "地块 %02d，%02d   ·   %s" % [at.x+1,at.y+1,
		"可建造" if map.preview_locked else "点击锁定位置"]

func _disciple_line(person: SectDisciple, show_rank := false) -> void:
	var line := style.row(7)
	line.add_child(style.picture(art.icon("portrait_"+person.skin),Vector2(33,36)))
	var facts := style.column(1)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(facts)
	facts.add_child(_label(person.name,17))
	var subtext := _label("",13,SectStyle.MUTED)
	facts.add_child(subtext)
	if show_rank:
		_bind(subtext,"text",func(): return "%s  ·  %.1f" % [game.rank_label(person),person.stats["cultivation"]])
	else:
		_bind(subtext,"text",func(): return "%s  ·  %s" % [person.role,SectDisciple.LABELS[person.state]])
	var open := _button(line,"详情","person",person.id)
	open.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	open.add_theme_font_size_override("font_size",22 if mobile else 13)
	body.add_child(style.card(line,SectStyle.CARD,SectStyle.EDGE,7,5))

func _disciples() -> void:
	_heading("people","弟子名册")
	_text("共 %d 名弟子。可在详情中安排工作优先级。" % game.agents.size())
	for person: SectDisciple in game.agents.values():
		_disciple_line(person)

func _person() -> void:
	var person: SectDisciple = game.agents.get(object_id)
	if person == null:
		_disciples()
		return
	_heading("people","弟子详情")
	var line := style.row(10)
	line.add_child(style.picture(art.icon("portrait_"+person.skin),Vector2(50,62)))
	var identity := style.column(4)
	line.add_child(identity)
	identity.add_child(_label(person.name,23,SectStyle.LIGHT,true))
	identity.add_child(_label("%d 岁  ·  %s  ·  %s" % [person.age,person.gender,person.role],14,SectStyle.MUTED))
	identity.add_child(_label(person.root,14,SectStyle.JADE))
	body.add_child(style.card(line))
	var task := _wrapped("")
	body.add_child(task)
	_bind(task,"text",func():
		var site: SectBuilding = game.construction.buildings.get(person.target)
		var target: String = site.definition["name"] if site != null else "待分配"
		return "%s  ·  %s  ｜  %02d，%02d" % [SectDisciple.LABELS[person.state],target,person.tile.x+1,person.tile.y+1])
	var traits := _label("",15)
	body.add_child(traits)
	_bind(traits,"text",func(): return "悟性 %.1f    根骨 %.1f    修为 %.1f" % [
		person.stats["insight"],person.stats["physique"],person.stats["cultivation"]])
	var names := {"energy":"体力","satiety":"饱食","mood":"心情","loyalty":"忠诚"}
	for key in names:
		var row := style.row(7)
		var label := _label(names[key],13,SectStyle.MUTED)
		label.custom_minimum_size.x = 34
		row.add_child(label)
		var bar := _meter(row,func(): return person.stats[key] / game.data.behavior["max_need"])
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var value := _label("",13)
		value.custom_minimum_size.x = 28
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		_bind(value,"text",func(): return "%d" % roundi(person.stats[key]))
		body.add_child(row)
	_section("工作优先级")
	var select := OptionButton.new()
	select.name = "WorkPriority"
	select.custom_minimum_size.y = 80 if mobile else 43
	if mobile:
		select.add_theme_font_size_override("font_size",24)
		select.get_popup().add_theme_font_size_override("font_size",23)
	var keys: Array[String] = []
	for key in game.data.behavior["priority_labels"]:
		select.add_item(game.data.behavior["priority_labels"][key])
		keys.append(key)
	for kind in game.data.buildings:
		if game.valid_priority(kind) and not keys.has(kind):
			select.add_item(game.data.buildings[kind]["name"]+"优先")
			keys.append(kind)
	select.selected = keys.find(person.priority)
	select.item_selected.connect(func(index): command.emit("priority",[person.id,keys[index]]))
	body.add_child(select)
	_button(body,"定位弟子","focus_person",person.id)

func _cultivation() -> void:
	_heading("cultivate","弟子修炼")
	_text("弟子可在大殿参悟，聚灵阵能更快积累修为。演武场可磨炼根骨与悟性。")
	for person: SectDisciple in game.agents.values():
		_disciple_line(person,true)

func _inventory() -> void:
	_heading("storage","仓库")
	for key in game.data.resources:
		var row := style.row(8)
		row.add_child(style.picture(art.icon(key),Vector2(24,24)))
		var label := _label(game.data.resources[key]["label"],15)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var value := _label("",15,SectStyle.JADE)
		row.add_child(value)
		_bind(value,"text",func(): return "%d / %d" % [game.ledger.stock[key],game.ledger.capacity[key]])
		body.add_child(row)
	_section("资源变化")
	var history := _wrapped("",SectStyle.MUTED,14)
	body.add_child(style.card(history))
	_bind(history,"text",func(): return _journal(7))

func _journal(limit: int) -> String:
	var entries := PackedStringArray()
	var journal := game.ledger.journal
	for index in range(journal.size()-1,maxi(-1,journal.size()-limit-1),-1):
		var entry: Dictionary = journal[index]
		var formatted := _resources(entry["delta"],true)
		if entry["reason"] == "开宗物资":
			formatted = "初始物资已入库"
		entries.append("%s\n%s" % [entry["reason"],formatted])
	if entries.is_empty():
		return "暂无资源变动"
	return "\n\n".join(entries)

func _market() -> void:
	_heading("trade","山下集市")
	_text("以灵药、丹药换取灵石。粮食可随时购入，直至仓位达到上限。")
	for key in game.data.game["market"]:
		var deal: Dictionary = game.data.game["market"][key]
		var group := style.column(6)
		var row := style.row(5)
		row.add_child(style.picture(art.icon(deal["icon"]),Vector2(23,23)))
		row.add_child(_label(deal["label"],17,SectStyle.GOLD))
		group.add_child(row)
		group.add_child(_wrapped(_resources(deal["delta"],true),SectStyle.LIGHT,14))
		var button := _button(group,"成交","trade",key,true)
		button.name = "Deal_" + key
		_bind(button,"disabled",func(): return not game.ledger.problem(deal["delta"]).is_empty())
		_bind(button,"tooltip_text",func(): return game.ledger.problem(deal["delta"]))
		body.add_child(style.card(group,SectStyle.CARD,SectStyle.EDGE,9,7))

func _building() -> void:
	var site: SectBuilding = game.construction.buildings.get(object_id)
	if site == null:
		_sect()
		return
	_heading("build","建筑详情")
	var card := style.row(10)
	card.add_child(style.picture(art.icon("building_"+site.kind),Vector2(56,54)))
	var text := style.column(2)
	card.add_child(text)
	text.add_child(_label(site.definition["name"],21,SectStyle.LIGHT,true))
	text.add_child(_label("%d 阶   ·   %d × %d 格" % [site.level,site.area.size.x,site.area.size.y],14,SectStyle.JADE))
	body.add_child(style.card(card))
	_text(site.definition["description"])
	if not site.job().is_empty():
		_section("运行进度")
		var summary := _wrapped("",SectStyle.MUTED,14)
		body.add_child(summary)
		_bind(summary,"text",func(): return "%s  ·  预约 %d / %d  ·  完成 %d 次" % [
			site.job()["name"],site.reservations.size(),site.capacity(),site.completed])
		var bar := style.column(3)
		var worker := _wrapped("",SectStyle.LIGHT,13)
		bar.add_child(worker)
		_meter(bar,func():
			var highest := 0.0
			for id in site.reservations:
				var person: SectDisciple = game.agents[id]
				highest = maxf(highest,person.progress())
			return highest)
		_bind(worker,"text",func():
			var lines := PackedStringArray()
			for id in site.reservations:
				var person: SectDisciple = game.agents[id]
				lines.append("%s %s" % [person.name,
					"行进中" if person.state == "MOVE" else ("%d%%" % int(person.progress()*100.0))])
			return "暂无预约" if lines.is_empty() else "  ·  ".join(lines))
		body.add_child(style.card(bar,SectStyle.CARD,SectStyle.EDGE,8,6))
		var recipe := game.production.recipe(site)
		if not recipe.is_empty():
			_text("每轮  " + _resources(recipe,true))
	var upgrade_problem := _wrapped("",SectStyle.MUTED,14)
	body.add_child(upgrade_problem)
	_bind(upgrade_problem,"text",func():
		var reason := game.construction.upgrade_problem(site)
		var cost := _resources(game.construction.upgrade_cost(site))
		if site.level >= site.definition["max_level"]:
			return reason
		return "%s%s" % [cost, "" if reason.is_empty() else "\n"+reason])
	var actions := style.row(6)
	var upgrade := _button(actions,"升级","upgrade",site.id,true)
	upgrade.name = "Upgrade"
	_bind(upgrade,"disabled",func(): return not game.construction.upgrade_problem(site).is_empty())
	var remove := _button(actions,"拆除","ask_demolish",site.id)
	remove.name = "Demolish"
	_bind(remove,"disabled",func(): return not game.construction.demolition_problem(site).is_empty())
	body.add_child(actions)
	var protection := _wrapped("",SectStyle.MUTED,13)
	body.add_child(protection)
	_bind(protection,"text",func(): return game.construction.demolition_problem(site))

func _settings() -> void:
	_heading("settings","设置与存档")
	_section("游戏存档")
	var status := _wrapped("",SectStyle.JADE,14)
	body.add_child(style.card(status))
	_bind(status,"text",func(): return save_status)
	_button(body,"手动存档","save",null,true).name = "Save"
	_button(body,"继续游戏 · 读档","continue").name = "Continue"
	_button(body,"新建游戏","ask_new").name = "NewGame"
	var interval := int(game.data.calendar["autosave_days"])
	_text("每 %d 日自动存档。读取时会校验主档，必要时自动恢复上一份备份。" % interval)
	_section("操作")
	_text("鼠标拖动地图，滚轮缩放。触屏单指拖动、双指缩放。点选设施和弟子查看详情。")
	_text("空格暂停或恢复，Esc 取消建造。",SectStyle.MUTED)

func _menu() -> void:
	_heading("sect","宗门事务")
	for entry in [["inventory","仓库"],["sect","宗门"],["settings","设置"],["activity","宗门动态"]]:
		var button := _button(body,entry[1],"page",entry[0])
		button.name = "More_" + entry[0]

func _activity() -> void:
	_heading("sect","宗门动态")
	var history := _wrapped("",SectStyle.LIGHT,15)
	history.name = "ActivityHistory"
	body.add_child(history)
	_bind(history,"text",_all_activity)

func _all_activity() -> String:
	var stamp := Vector2i(game.ledger.serial,activity_revision)
	if stamp == history_stamp:
		return history_text
	history_stamp = stamp
	var messages: Array = game.ledger.journal.duplicate()
	messages.append_array(activity_notices)
	messages.sort_custom(func(a,b): return float(a["moment"]) > float(b["moment"]))
	var items := PackedStringArray()
	for entry in messages:
		var line := "%s  ·  %s" % [game.calendar.label(entry["moment"]),entry["reason"]]
		if not entry["delta"].is_empty():
			line += "\n" + _resources(entry["delta"],true)
		items.append(line)
	history_text = "\n\n".join(items) if not items.is_empty() else "暂无动态"
	return history_text
