class_name SectPortraitChrome
extends Control
## The portrait controls and drawer geometry share one safe-area coordinate system.

signal command(action: String, value: Variant)

const SHORT_TABS := ["build", "disciples", "cultivation", "market", "menu"]
const RESOURCE_KEYS := ["spirit","wood","stone","food","herb","pill","people"]
const RESOURCE_NAMES := ["灵石","木材","石材","粮食","灵药","丹药","弟子"]

var style: SectStyle
var art: SectArt
var top: VBoxContainer
var toolbar: PanelContainer
var shade: ColorRect
var news_bar: PanelContainer
var news_button: Button
var headline: Label
var date_label: Label
var time_label: Label
var sect_label: Label
var level_label: Label
var resources: Dictionary = {}
var speed_buttons: Dictionary = {}
var nav_buttons: Dictionary = {}
var map_area := Rect2()

func setup(ui_style: SectStyle, sprites: SectArt, definitions: SectData, tabs: Dictionary) -> void:
	style = ui_style
	art = sprites
	mouse_filter = MOUSE_FILTER_IGNORE
	_make_top(definitions)
	_make_news()
	shade = ColorRect.new()
	shade.color = Color(0.035,0.08,0.07,0.64)
	shade.mouse_filter = MOUSE_FILTER_STOP
	add_child(shade)
	_make_toolbar(tabs)

func _make_top(definitions: SectData) -> void:
	top = style.column(2)
	add_child(top)
	var heading := style.row(10)
	heading.add_child(style.picture(art.texture("UI/app_icon"),Vector2(47,43)))
	heading.add_child(style.label("修仙宗门物语",30,SectStyle.LIGHT,true))
	sect_label = style.label("",21,SectStyle.JADE)
	sect_label.size_flags_horizontal = SIZE_EXPAND_FILL
	sect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(sect_label)
	level_label = style.label("",22,SectStyle.GOLD)
	heading.add_child(style.card(level_label,Color("#445b42"),Color("#a1a77a"),12,3))
	var crown := style.card(heading,SectStyle.BACK,SectStyle.GOLD,17,6)
	crown.add_theme_stylebox_override("panel",style.frame_box())
	top.add_child(crown)

	var clock := style.row(9)
	var date := style.row(10)
	date.size_flags_horizontal = SIZE_EXPAND_FILL
	date_label = style.label("",24,SectStyle.LIGHT,true)
	time_label = style.label("",20,SectStyle.JADE)
	date.add_child(date_label)
	date.add_child(time_label)
	clock.add_child(date)
	for entry in definitions.calendar["speeds"]:
		var speed := int(entry)
		var button := style.button("暂停" if speed == 0 else "%d×" % speed,null,59)
		button.custom_minimum_size.x = 74 if speed == 0 else 58
		button.add_theme_font_size_override("font_size",22)
		button.name = "PhoneSpeed%d" % speed
		button.toggle_mode = true
		button.pressed.connect(func(): command.emit("speed",speed))
		speed_buttons[speed] = button
		clock.add_child(button)
	top.add_child(style.card(clock,Color("#24473d"),Color("#668970"),15,4))

	var supplies := style.row(5)
	for index in range(RESOURCE_KEYS.size()):
		var key: String = RESOURCE_KEYS[index]
		var chip := style.button("",null,64)
		chip.name = "Resource_" + key
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		chip.pressed.connect(func(): command.emit("page","disciples" if key == "people" else "inventory"))
		var stack := style.column(0)
		stack.mouse_filter = MOUSE_FILTER_IGNORE
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		chip.add_child(stack)
		stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var caption := style.row(3)
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		caption.alignment = BoxContainer.ALIGNMENT_CENTER
		caption.add_child(style.picture(art.icon(key),Vector2(23,23)))
		caption.add_child(style.label(RESOURCE_NAMES[index],17,SectStyle.MUTED))
		stack.add_child(caption)
		var count := style.label("",24,SectStyle.LIGHT)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(count)
		resources[key] = count
		supplies.add_child(chip)
	top.add_child(style.card(supplies,Color("#1c3b33"),Color("#719176"),9,5))

static func count_label(amount: int) -> String:
	if amount < 10000:
		return str(amount)
	if amount < 100000000:
		return "%.1f万" % (floorf(amount/1000.0)/10.0)
	return "%.1f亿" % (floorf(amount/10000000.0)/10.0)

func _make_news() -> void:
	var line := style.row(10)
	news_button = style.button("宗门动态",null,49)
	news_button.name = "PhoneNews"
	news_button.custom_minimum_size.x = 142
	news_button.add_theme_font_size_override("font_size",21)
	news_button.pressed.connect(func(): command.emit("toggle_activity",null))
	line.add_child(news_button)
	headline = style.label("",21,SectStyle.MUTED)
	headline.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	headline.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(headline)
	news_bar = style.card(line,Color("#192f2b"),Color("#526f5d"),6,4)
	add_child(news_bar)

func _make_toolbar(tabs: Dictionary) -> void:
	var row := style.row(7)
	for id in SHORT_TABS:
		var spec: Array = tabs.get(id,["more","更多"])
		var button := style.button("",null,108)
		button.name = "PhoneTab_" + id
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.toggle_mode = true
		var stack := style.column(2)
		stack.mouse_filter = MOUSE_FILTER_IGNORE
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var icon := style.picture(art.icon(spec[0]),Vector2(44,40))
		icon.size_flags_horizontal = SIZE_SHRINK_CENTER
		stack.add_child(icon)
		var label := style.label(spec[1],22)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(label)
		button.add_child(stack)
		button.pressed.connect(func(): command.emit("page",id))
		row.add_child(button)
		nav_buttons[id] = button
	toolbar = style.card(row,SectStyle.BACK,SectStyle.EDGE,8,6)
	toolbar.add_theme_stylebox_override("panel",style.frame_box())
	add_child(toolbar)

func fit(safe: Rect2, drawer: SectDetails) -> void:
	var inset := 10.0
	top.position = safe.position
	top.size.x = safe.size.x
	var footer_height := toolbar.get_combined_minimum_size().y
	toolbar.position = Vector2(safe.position.x+inset,safe.end.y-footer_height-inset)
	toolbar.size = Vector2(safe.size.x-inset*2.0,footer_height)
	var news_height := news_bar.get_combined_minimum_size().y
	news_bar.position = Vector2(toolbar.position.x,toolbar.position.y-news_height-6.0)
	news_bar.size = Vector2(toolbar.size.x,news_height)

	var map_top := safe.position.y+top.get_combined_minimum_size().y
	map_area = Rect2(Vector2(safe.position.x,map_top),Vector2(safe.size.x,
		news_bar.position.y-map_top-5.0))
	shade.position = map_area.position
	shade.size = Vector2(map_area.size.x,toolbar.position.y-map_top)
	shade.visible = drawer.visible and not drawer.is_placement()
	if drawer.visible:
		var available := toolbar.position.y-map_top-18.0
		var desired := 271.0 if drawer.is_placement() else clampf(safe.size.y*0.54,465.0,770.0)
		var height := minf(available,desired)
		drawer.position = Vector2(toolbar.position.x,toolbar.position.y-height-6.0)
		drawer.size = Vector2(toolbar.size.x,height)
		if drawer.is_placement():
			map_area.size.y = drawer.position.y-map_top-5.0

func refresh(game: SectSimulation, page: String, drawer_visible: bool, latest: String) -> void:
	sect_label.text = game.sect_name
	level_label.text = "%d 级" % game.sect_level
	date_label.text = game.calendar.label()
	time_label.text = game.calendar.hour_label()
	for key in game.data.resources:
		var amount: int = game.ledger.stock[key]
		var count: Label = resources[key]
		count.text = count_label(amount)
		count.get_parent().get_parent().tooltip_text = "%s %d / %d" % [game.data.resources[key]["label"],
			amount,game.ledger.capacity[key]]
	resources["people"].text = str(game.agents.size())
	for speed in speed_buttons:
		speed_buttons[speed].set_pressed_no_signal(game.calendar.speed == speed)
	var tab := page
	if page == "person":
		tab = "disciples"
	elif page in ["inventory","sect","building","settings","saves","activity"]:
		tab = "menu"
	for key in nav_buttons:
		nav_buttons[key].set_pressed_no_signal(drawer_visible and key == tab)
	headline.text = latest
	news_button.text = "收起动态" if drawer_visible and page == "activity" else "宗门动态"
