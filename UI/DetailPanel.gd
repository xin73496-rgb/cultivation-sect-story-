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
var catalog_group := 0
const CATALOG_GROUPS := ["全部","宗门核心","生产设施","弟子生活","修炼设施","道路装饰"]
const CATALOG_CATEGORY := {"宗门核心":1,"仓储设施":1,"资源生产":2,"生活设施":3,
	"修炼培养":4,"道路":5,"景观装饰":5}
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
var save_store: SectSave
var save_status := "手动存档可写入当前进度"

func setup(ui: SectStyle, assets: SectArt, view: SectWorldView) -> void:
	style = ui
	art = assets
	map = view
	add_theme_stylebox_override("panel",style.frame_box())
	var whole := style.column(0)
	add_child(whole)
	var bar_content := style.row(10)
	show_icon = style.picture(art.icon("sect"),Vector2(28,28))
	bar_content.add_child(show_icon)
	show_name = style.label("宗门",21,SectStyle.GOLD,true)
	show_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_content.add_child(show_name)
	close_button = style.button("收起",null,68)
	close_button.name = "CloseDrawer"
	close_button.custom_minimum_size.x = 108
	close_button.add_theme_font_size_override("font_size",24)
	close_button.pressed.connect(func(): command.emit("close_drawer",null))
	close_button.hide()
	bar_content.add_child(close_button)
	whole.add_child(style.card(bar_content,Color("#345749"),Color("#7e9975"),12,6))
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
		"saves": _saves()
		"activity": _activity()
		"menu": _menu()
		_: _sect()
	refresh()

func refresh() -> void:
	for binding in bindings:
		var target: Object = binding[0]
		var getter: Callable = binding[2]
		if is_instance_valid(target):
			var value: Variant = getter.call()
			if target.get(binding[1]) != value:
				target.set(binding[1],value)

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
	return game.describe_resources(delta,signed_values)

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
		_catalog()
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

func _catalog() -> void:
	if mobile:
		var categories := GridContainer.new()
		categories.name = "BuildCategory"
		categories.columns = 3
		categories.add_theme_constant_override("h_separation",6)
		categories.add_theme_constant_override("v_separation",6)
		for index in range(CATALOG_GROUPS.size()):
			var tab := style.button(CATALOG_GROUPS[index],null,64)
			tab.name = "Category_%d" % index
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.add_theme_font_size_override("font_size",20)
			tab.toggle_mode = true
			tab.set_pressed_no_signal(index == catalog_group)
			tab.pressed.connect(_choose_category.bind(index))
			categories.add_child(tab)
		body.add_child(categories)
	else:
		var categories := OptionButton.new()
		categories.name = "BuildCategory"
		categories.custom_minimum_size.y = 36
		for title in CATALOG_GROUPS:
			categories.add_item(title)
		categories.select(catalog_group)
		categories.item_selected.connect(_choose_category)
		body.add_child(categories)
	var grid := GridContainer.new()
	grid.columns = 2 if mobile else 1
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",9)
	body.add_child(grid)
	for kind in game.data.buildings:
		var spec: Dictionary = game.data.buildings[kind]
		if catalog_group > 0 and CATALOG_CATEGORY[spec["category"]] != catalog_group:
			continue
		var content := style.column(4)
		var artwork := art.building_icon(kind)
		var button := style.button("" if mobile else spec["name"],null if mobile else artwork,127 if mobile else 45)
		button.name = "Build_" + kind
		button.tooltip_text = spec["name"]
		button.pressed.connect(func(): command.emit("choose_build",kind))
		if mobile:
			var illustrated := style.column(0)
			illustrated.mouse_filter = Control.MOUSE_FILTER_IGNORE
			illustrated.alignment = BoxContainer.ALIGNMENT_CENTER
			button.add_child(illustrated)
			illustrated.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			illustrated.add_child(style.picture(artwork,Vector2(108,83)))
			var name := _label(spec["name"],17,SectStyle.LIGHT,true)
			name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			illustrated.add_child(name)
		content.add_child(button)
		var job: Dictionary = spec.get("work",{})
		var purpose: String = job.get("name",spec["category"])
		var products := _resources(job.get("produce",{}))
		content.add_child(_wrapped("%s · %d×%d 格" % [CATALOG_GROUPS[CATALOG_CATEGORY[spec["category"]]],
			spec["size"][0],spec["size"][1]],SectStyle.MUTED,13))
		content.add_child(_wrapped(_resources(spec["cost"]),SectStyle.GOLD,13))
		content.add_child(_wrapped("宗门 %d 级 · %s" % [spec.get("unlock_level",1),
			"每轮 " + products if not products.is_empty() else purpose],SectStyle.MUTED,13))
		if not job.is_empty():
			content.add_child(_wrapped("%d 工作位" % int(job["slots"]),SectStyle.MUTED,13))
		var status := _wrapped("",SectStyle.JADE,13)
		_bind(status,"text",func():
			var problem := game.construction.build_problem(kind)
			return "可建造" if problem.is_empty() else problem)
		_bind(status,"modulate",func(): return Color.WHITE if game.construction.build_problem(kind).is_empty() else Color("#ffc0aa"))
		content.add_child(status)
		var card := style.card(content,SectStyle.CARD,SectStyle.EDGE,8,7)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)

func _choose_category(index: int) -> void:
	catalog_group = index
	populate("build")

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
	var line := style.row(9)
	line.add_child(style.picture(art.icon("portrait_"+person.skin),Vector2(63,67) if mobile else Vector2(40,44)))
	var facts := style.column(1)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(facts)
	facts.add_child(_label(person.name,18,SectStyle.LIGHT,true))
	var subtext := _label("",13,SectStyle.MUTED)
	facts.add_child(subtext)
	if show_rank:
		_bind(subtext,"text",func(): return "%s  ·  %.1f" % [game.rank_label(person),person.stats["cultivation"]])
	else:
		_bind(subtext,"text",func(): return "%s  ·  %s\n%s" % [person.role,game.rank_label(person),game.task_label(person)])
	var state := style.picture(art.icon("state"),Vector2(26,26) if mobile else Vector2(18,18))
	line.add_child(state)
	_bind(state,"texture",func():
		return art.icon({"WORK":"work","REST":"rest","EAT":"hunger","CULTIVATE":"cultivate","TRAIN":"work"}.get(person.state,"state")))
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
	line.add_child(style.picture(art.icon("portrait_"+person.skin),Vector2(98,103) if mobile else Vector2(58,64)))
	var identity := style.column(4)
	line.add_child(identity)
	identity.add_child(_label(person.name,23,SectStyle.LIGHT,true))
	identity.add_child(_label("%d 岁  ·  %s  ·  %s" % [person.age,person.gender,person.role],14,SectStyle.MUTED))
	identity.add_child(_label(person.root,14,SectStyle.JADE))
	body.add_child(style.card(line,Color("#365e4f"),Color("#83a17e"),12,10))
	_section("当前任务")
	var task := _wrapped("")
	body.add_child(task)
	_bind(task,"text",func():
		var site: SectBuilding = game.construction.buildings.get(person.target)
		var target: String = site.definition["name"] if site != null else "待分配"
		return "%s  ·  %s  ｜  %02d，%02d" % [game.task_label(person),target,person.tile.x+1,person.tile.y+1])
	_section("基础属性")
	var traits := _label("",15)
	body.add_child(traits)
	_bind(traits,"text",func(): return "悟性 %.1f    根骨 %.1f    修为 %.1f" % [
		person.stats["insight"],person.stats["physique"],person.stats["cultivation"]])
	_section("生活状态")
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
	_section("境界成长")
	_rank_progress(body,person)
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
	_text("大殿参悟或聚灵阵修炼会累积修为。每轮收益随场所、等级和悟性变化。")
	for person: SectDisciple in game.agents.values():
		var group := style.column(6)
		var heading := style.row(9)
		heading.add_child(style.picture(art.icon("portrait_"+person.skin),Vector2(48,51) if mobile else Vector2(33,35)))
		heading.add_child(_label(person.name,19,SectStyle.GOLD,true))
		group.add_child(heading)
		_rank_progress(group,person)
		var row := style.row(7)
		_button(row,"详情","person",person.id)
		var preference := _button(row,"优先修炼","priority",[person.id,"cultivation"],true)
		_bind(preference,"disabled",func(): return person.priority == "cultivation")
		group.add_child(row)
		body.add_child(style.card(group))

func _rank_progress(panel: Container, person: SectDisciple) -> void:
	var stage := _wrapped("",SectStyle.LIGHT,15)
	panel.add_child(stage)
	_bind(stage,"text",func():
		var info := game.cultivation_progress(person)
		if info["next"].is_empty():
			return "%s · 修为 %.1f" % [info["rank"],info["value"]]
		return "%s · %.1f / %.1f\n下一境界  %s" % [info["rank"],info["value"],info["goal"],info["next"]])
	_meter(panel,func(): return game.cultivation_progress(person)["ratio"])
	var place := _wrapped("",SectStyle.MUTED,14)
	panel.add_child(place)
	_bind(place,"text",func():
		var site: SectBuilding = game.construction.buildings.get(person.target)
		if site != null and person.action == "CULTIVATE":
			var effect := float(site.job()["effects"]["cultivation"])*game.production.level_scale(site)
			effect *= 1.0 + float(person.stats["insight"])*float(game.data.behavior["effect_insight_scale"])
			return "%s · %s · 每轮修为 +%.1f" % [game.task_label(person),site.definition["name"],effect]
		return "%s · 暂无修炼场所" % game.task_label(person))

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
	for key in game.market.deals:
		var deal: Dictionary = game.market.deals[key]
		var group := style.column(6)
		var header := style.row(7)
		header.add_child(style.picture(art.icon(deal["icon"]),Vector2(26,26)))
		header.add_child(_label(deal["label"],18,SectStyle.GOLD))
		group.add_child(header)
		group.add_child(_wrapped("每份  " + _resources(deal["delta"],true),SectStyle.LIGHT,14))
		var inventory := _wrapped("",SectStyle.MUTED,13)
		group.add_child(inventory)
		_bind(inventory,"text",func():
			var bins := PackedStringArray()
			for resource in deal["delta"]:
				bins.append("%s %d / %d" % [game.data.resources[resource]["label"],
					game.ledger.stock[resource],game.ledger.capacity[resource]])
			return "库存  " + " · ".join(bins))
		var selection := [1]
		var choices := style.row(5)
		var fewer := _button(choices,"−","market_quantity",[key,selection,-1])
		var many := _button(choices,"+","market_quantity",[key,selection,1])
		many.name = "LotsPlus_" + key
		var maximum := _button(choices,"最大","market_quantity",[key,selection,0])
		for control in [fewer,many,maximum]:
			control.custom_minimum_size.x = 56 if mobile else 34
		group.add_child(choices)
		var estimate := _wrapped("",SectStyle.JADE,14)
		group.add_child(estimate)
		_bind(estimate,"text",func():
			var cap := game.market.max_lots(key)
			var problem := game.market.problem(key,selection[0])
			if cap == 0:
				return "可交易 0 份 · " + problem
			return "%d 份 / 最多 %d 份\n%s%s" % [selection[0],cap,
				_resources(game.market.quote(key,selection[0]),true),
				"\n"+problem if not problem.is_empty() else ""])
		_bind(fewer,"disabled",func(): return selection[0] <= 1)
		_bind(many,"disabled",func(): return selection[0] >= game.market.max_lots(key))
		_bind(maximum,"disabled",func(): return game.market.max_lots(key) == 0)
		var button := _button(group,"成交","trade",[key,selection],true)
		button.name = "Deal_" + key
		_bind(button,"disabled",func(): return selection[0] > game.market.max_lots(key))
		body.add_child(style.card(group,SectStyle.CARD,SectStyle.EDGE,9,7))

func _building() -> void:
	var site: SectBuilding = game.construction.buildings.get(object_id)
	if site == null:
		_sect()
		return
	_heading("build","建筑详情")
	var card := style.row(10)
	card.add_child(style.picture(art.building_icon(site.kind,site.level),Vector2(111,84) if mobile else Vector2(66,52)))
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
	_section("升阶对比")
	if site.level < site.definition["max_level"]:
		var comparison := style.row(6)
		comparison.name = "BuildingRankPreview"
		for rank in [site.level,site.level+1]:
			var preview := style.column(2)
			preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			preview.add_child(style.picture(art.building_icon(site.kind,rank),Vector2(115,85) if mobile else Vector2(69,49)))
			var title := _label("%d 阶" % rank,14,SectStyle.GOLD)
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			preview.add_child(title)
			var tile := style.card(preview)
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			comparison.add_child(tile)
		body.add_child(comparison)
	var quote := _wrapped("",SectStyle.MUTED,14)
	quote.name = "UpgradePreview"
	body.add_child(quote)
	_bind(quote,"text",func(): return upgrade_quote(site))
	var refund := _wrapped("",SectStyle.JADE,14)
	_bind(refund,"text",func():
		var amounts := game.construction.refund(site)
		return "预计返还  " + _resources(amounts,true) if not amounts.is_empty() else "预计返还  0")
	body.add_child(refund)
	_text(game.construction.refund_rule(site),SectStyle.MUTED)
	var actions := style.row(6)
	var upgrade := _button(actions,"升级","ask_upgrade",site.id,true)
	upgrade.name = "Upgrade"
	_bind(upgrade,"disabled",func(): return not game.construction.upgrade_problem(site).is_empty())
	var remove := _button(actions,"拆除","ask_demolish",site.id)
	remove.name = "Demolish"
	style.danger(remove)
	_bind(remove,"disabled",func(): return not game.construction.demolition_problem(site).is_empty())
	body.add_child(actions)
	var protection := _wrapped("",SectStyle.MUTED,13)
	body.add_child(protection)
	_bind(protection,"text",func(): return game.construction.demolition_problem(site))

func upgrade_quote(site: SectBuilding) -> String:
	var reason := game.construction.upgrade_problem(site)
	if site.level >= site.definition["max_level"]:
		return reason
	var next := site.level+1
	var lines := PackedStringArray()
	lines.append("升级 %d → %d 阶 · 宗门 %d 级" % [site.level,next,site.definition.get("unlock_level",1)])
	lines.append("消耗  " + _resources(game.construction.upgrade_cost(site)))
	if not site.job().is_empty():
		lines.append("容量 %d → %d · 每轮 %.1f → %.1f 秒" % [
			site.capacity(),site.capacity(next),game.production.duration(site),game.production.duration(site,next)])
		var before := game.production.recipe(site)
		var after := game.production.recipe(site,next)
		if not before.is_empty():
			lines.append("%s → %s" % [_resources(before,true),_resources(after,true)])
		if site.job().has("effects"):
			lines.append("效果倍率 %.2f → %.2f" % [game.production.level_scale(site),game.production.level_scale(site,next)])
	if site.definition.get("storage",false):
		var size := int(game.data.resources["herb"]["warehouse_bonus"])
		lines.append("各项仓储增容，灵药额外 +%d" % size)
	if not reason.is_empty():
		lines.append(reason)
	return "\n".join(lines)

func _settings() -> void:
	_heading("settings","设置与存档")
	_section("游戏存档")
	var status := _wrapped("",SectStyle.JADE,14)
	body.add_child(style.card(status))
	_bind(status,"text",func(): return save_status)
	_button(body,"存档管理","save",null,true).name = "Save"
	_button(body,"继续最近进度","continue").name = "Continue"
	_button(body,"新建游戏","ask_new").name = "NewGame"
	var interval := int(game.data.calendar["autosave_days"])
	_text("每 %d 日写入独立自动槽。可查阅三个手动槽及自动备份。" % interval)
	_section("画面与反馈")
	_switch("经营飘字与状态气泡",game.options["feedback"],"feedback")
	var effects := OptionButton.new()
	effects.name = "EffectsQuality"
	effects.custom_minimum_size.y = 68 if mobile else 39
	effects.add_theme_font_size_override("font_size",23 if mobile else 15)
	for label in ["环境特效关闭","环境特效节能","环境特效标准"]:
		effects.add_item(label)
	effects.select(int(game.options["effects"]))
	effects.item_selected.connect(func(index): command.emit("effect_quality",index))
	body.add_child(effects)
	_section("声音")
	_switch("全部静音",game.options["muted"],"muted")
	for entry in [["music","音乐"],["sfx","音效"],["ambience","环境"]]:
		var key: String = entry[0]
		var row := style.row(12)
		row.add_child(_label(entry[1],14,SectStyle.LIGHT))
		var slider := HSlider.new()
		slider.name = "Volume_" + key
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = game.options[key]
		slider.custom_minimum_size.y = 73 if mobile else 39
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(level): command.emit("audio_option",[key,level]))
		row.add_child(slider)
		var current := _label("",14,SectStyle.JADE)
		row.add_child(current)
		_bind(current,"text",func(): return "%d%%" % roundi(float(game.options[key])*100.0))
		body.add_child(row)
	_section("操作")
	_text("鼠标拖动地图，滚轮缩放。触屏单指拖动、双指缩放。点选设施和弟子查看详情。")
	_text("空格暂停或恢复，Esc 取消建造。",SectStyle.MUTED)

func _switch(text: String, enabled: bool, key: String) -> void:
	var control := CheckButton.new()
	control.name = "Setting_" + key
	control.text = text
	control.button_pressed = enabled
	control.custom_minimum_size.y = 69 if mobile else 38
	control.add_theme_font_size_override("font_size",23 if mobile else 15)
	control.toggled.connect(func(value):
		if key == "feedback":
			command.emit("feedback",value)
		else:
			command.emit("audio_option",[key,value]))
	body.add_child(control)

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

func _saves() -> void:
	_heading("settings","存档管理")
	var notice := _wrapped("",SectStyle.JADE,14)
	_bind(notice,"text",func(): return save_status)
	body.add_child(notice)
	for slot in save_store.previews():
		var id: String = slot["id"]
		var card := style.column(6)
		card.add_child(_label(slot["name"],18,SectStyle.GOLD))
		if slot["valid"]:
			card.add_child(_wrapped("%s  ·  %d级  ·  %d名弟子\n%s\n灵石 %d  ·  V%s\n%s" % [
				slot["sect"],slot["level"],slot["people"],slot["date"],slot["spirit"],
				slot["game_version"],slot["real_time"]],SectStyle.LIGHT,14))
			if id == SectSave.BACKUP:
				card.add_child(_wrapped("原槽位  " + slot["source"],SectStyle.MUTED,14))
			elif slot["legacy"]:
				card.add_child(_wrapped("V0.1 旧档，可读档后保存为新格式",SectStyle.MUTED,14))
		else:
			card.add_child(_wrapped(slot["message"],SectStyle.ALERT if slot["occupied"] else SectStyle.MUTED,14))
		var writable := SectSave.MANUAL.has(id)
		if writable or slot["valid"]:
			var row := style.row(6)
			if writable:
				_button(row,"保存","ask_save",id,true).name = "SlotSave_" + id
			if slot["valid"]:
				_button(row,"恢复" if id == SectSave.BACKUP else "读取","ask_load",id).name = "SlotLoad_" + id
			card.add_child(row)
		body.add_child(style.card(card))
	_button(body,"新建游戏","ask_new").name = "NewFromSlots"
