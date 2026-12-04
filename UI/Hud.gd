class_name SectHud
extends Control

signal command(name: String, value: Variant)
signal map_resized(area: Rect2, first: bool, portrait: bool)
signal map_interrupted

const TABS := {
	"build": ["build","建造"], "disciples": ["people","弟子"], "cultivation": ["cultivate","修炼"],
	"inventory": ["storage","仓库"], "market": ["trade","交易"], "sect": ["sect","宗门"],
	"settings": ["settings","设置"]
}

var style := SectStyle.new()
var art: SectArt
var view: SectWorldView
var game: SectSimulation
var top: VBoxContainer
var toolbar: PanelContainer
var phone: SectPortraitChrome
var is_portrait := false
var physical_safe_area := Rect2i()
var details: SectDetails
var date_label: Label
var time_label: Label
var sect_label: Label
var map_hint: Label
var valley_label: Label
var definitions: SectData
var map_title: PanelContainer
var controls: PanelContainer
var zoom_buttons: Array[Button] = []
var detail_labels: Dictionary = {}
var speed_buttons: Dictionary = {}
var nav_buttons: Dictionary = {}
var map_area: Rect2
var notification: PanelContainer
var notification_label: Label
var notification_life := 0.0
var confirmation: SectConfirm
var pending_confirmation: Array = []
var elapsed := 0.0
var first_layout := true

func setup(graphics: SectArt, world_view: SectWorldView, config: SectData, portrait := false) -> void:
	definitions = config
	art = graphics
	view = world_view
	theme = style.theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_make_top()
	_make_toolbar()
	phone = SectPortraitChrome.new()
	add_child(phone)
	phone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	phone.setup(style,art,definitions,TABS)
	phone.command.connect(func(action,value): command.emit(action,value))
	details = SectDetails.new()
	details.setup(style,art,view)
	details.command.connect(func(action,value): command.emit(action,value))
	add_child(details)
	_make_map_chrome()
	confirmation = preload("res://UI/Confirmation.tscn").instantiate()
	add_child(confirmation)
	confirmation.setup(style,art)
	confirmation.confirmed.connect(_confirmed)
	confirmation.canceled.connect(func(): pending_confirmation.clear())
	resized.connect(_layout)
	set_portrait(portrait)

func bind_game(simulation: SectSimulation) -> void:
	game = simulation
	details.game = game
	details.reset_activity()
	valley_label.text = game.data.game["initial"]["valley_name"]
	sect_label.text = "%s   /   %s" % [game.sect_name,valley_label.text]
	open_page("sect")
	close_drawer()

func _make_top() -> void:
	top = style.column(0)
	add_child(top)
	var header := style.row(11)
	header.add_child(style.picture(art.texture("UI/app_icon"),Vector2(37,37)))
	header.add_child(style.label("修仙宗门物语",26,SectStyle.LIGHT,true))
	var divider := style.label("│",20,Color("#6d8979"))
	header.add_child(divider)
	sect_label = style.label("",15,SectStyle.JADE)
	header.add_child(sect_label)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(space)
	header.add_child(style.label("时速",14,SectStyle.MUTED))
	for specified in definitions.calendar["speeds"]:
		var speed := int(specified)
		var text := "暂停" if speed == 0 else "%d×" % speed
		var button := style.button(text,null,37)
		button.custom_minimum_size.x = 45 if speed == 0 else 39
		button.toggle_mode = true
		button.pressed.connect(func(): command.emit("speed",speed))
		button.name = "Speed" + str(speed)
		speed_buttons[speed] = button
		header.add_child(button)
	top.add_child(style.card(header,SectStyle.BACK,Color("#516c5c"),15,8))

	var resources := style.row(5)
	var date := style.row(9)
	date.add_child(style.label("◈",22,SectStyle.GOLD))
	var date_text := style.column(0)
	date_label = style.label("",17,SectStyle.LIGHT,true)
	time_label = style.label("",12,SectStyle.MUTED)
	date_text.add_child(date_label)
	date_text.add_child(time_label)
	date.add_child(date_text)
	date.custom_minimum_size.x = 166
	resources.add_child(date)
	for entry in [["spirit","灵石"],["wood","木材"],["stone","石材"],["food","粮食"],
			["herb","灵药"],["pill","丹药"],["people","弟子"]]:
		var cell := style.row(5)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(style.label("│",17,Color("#4f6b5b")))
		cell.add_child(style.picture(art.icon(entry[0]),Vector2(27,27)))
		var words := style.column(0)
		words.add_child(style.label(entry[1],12,SectStyle.MUTED))
		var count := style.label("—",18,SectStyle.LIGHT)
		words.add_child(count)
		cell.add_child(words)
		detail_labels[entry[0]] = count
		resources.add_child(cell)
	top.add_child(style.card(resources,Color("#233e36"),Color("#647d66"),18,4))

func _make_toolbar() -> void:
	var buttons := style.row(9)
	for tab in TABS:
		var spec: Array = TABS[tab]
		var button := style.button(spec[1],art.icon(spec[0]),48)
		button.name = "Tab_" + tab
		button.custom_minimum_size.x = 86
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",17)
		button.toggle_mode = true
		button.pressed.connect(func(): command.emit("page",tab))
		buttons.add_child(button)
		nav_buttons[tab] = button
	toolbar = style.card(buttons,Color("#18302b"),Color("#627c67"),10,7)
	add_child(toolbar)

func _make_map_chrome() -> void:
	var title := style.column(0)
	valley_label = style.label("",22,SectStyle.LIGHT,true)
	title.add_child(valley_label)
	map_hint = style.label("",12,SectStyle.JADE)
	title.add_child(map_hint)
	map_title = style.card(title,Color(0.10,0.23,0.19,0.91),Color("#668376"),14,7)
	add_child(map_title)
	var zoom_row := style.row(4)
	for spec in [["−","zoom_out"],["+","zoom_in"],["归中","home"]]:
		var button := style.button(spec[0],null,39)
		button.name = "Map_" + spec[1]
		button.custom_minimum_size.x = 43
		button.pressed.connect(func(): command.emit(spec[1],null))
		zoom_row.add_child(button)
		zoom_buttons.append(button)
	controls = style.card(zoom_row,Color("#1b3b31"),Color("#779383"),5,5)
	add_child(controls)
	notification_label = style.label("",15,SectStyle.LIGHT)
	notification_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notification_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notification = style.card(notification_label,Color("#28473b"),Color("#a0aa78"),12,7)
	notification.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in notification.get_children():
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(notification)
	notification.hide()

func set_portrait(enabled: bool) -> void:
	is_portrait = enabled
	top.visible = not enabled
	toolbar.visible = not enabled
	phone.visible = enabled
	details.set_mobile(enabled)
	notification_label.add_theme_font_size_override("font_size",22 if enabled else 15)
	for button in zoom_buttons:
		button.custom_minimum_size = Vector2(77,66) if enabled else Vector2(43,39)
		button.add_theme_font_size_override("font_size",23 if enabled else 15)
	if game != null:
		map_interrupted.emit()
		var page := details.page
		if page == "menu" and not enabled:
			page = "sect"
		details.populate(page,details.object_id,details.build_kind)
		if not enabled:
			details.show()
		_layout()

func set_physical_safe_area(area: Rect2i) -> void:
	if area != physical_safe_area:
		physical_safe_area = area
		map_interrupted.emit()
		_layout()

func _safe_rect() -> Rect2:
	return SectDisplayLayout.logical_safe_rect(size,get_window().size,physical_safe_area)

func _layout() -> void:
	if game == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var safe := _safe_rect()
	if confirmation.visible:
		confirmation.fit(safe,is_portrait)
	if is_portrait:
		phone.fit(safe,details)
		map_area = phone.map_area
	else:
		_fit_landscape(safe)
	var modal := is_portrait and details.visible and not details.is_placement()
	map_title.visible = not modal
	controls.visible = not modal
	map_title.position = map_area.position + Vector2(16,5)
	if is_portrait:
		controls.position = map_area.end-controls.get_combined_minimum_size()-Vector2(13,11)
	else:
		controls.position = map_area.end-Vector2(154,56)
	_position_toast()
	map_resized.emit(map_area,first_layout,is_portrait)
	first_layout = false

func _fit_landscape(safe: Rect2) -> void:
	top.position = safe.position
	top.size.x = safe.size.x
	var top_height := top.get_combined_minimum_size().y
	var footer_y := safe.end.y - 72.0
	toolbar.position = Vector2(safe.position.x+13.0,footer_y)
	toolbar.size = Vector2(safe.size.x-26.0,62.0)
	var panel_width := clampf(safe.size.x*0.226,268.0,306.0)
	var panel_top := safe.position.y+top_height+11.0
	details.position = Vector2(safe.end.x-panel_width-13.0,panel_top)
	details.size = Vector2(panel_width,maxf(230.0,footer_y-panel_top-10.0))
	map_area = Rect2(Vector2(safe.position.x,panel_top),
		Vector2(details.position.x-safe.position.x-7.0,footer_y-panel_top-2.0))

func _position_toast() -> void:
	var font := notification_label.get_theme_font("font")
	var points := notification_label.get_theme_font_size("font_size")
	var length := font.get_string_size(notification_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	var width := clampf(length+35.0,142.0,maxf(142.0,map_area.size.x-26.0))
	var bottom := map_area.end.y-47.0
	if is_portrait and details.visible and not details.is_placement():
		bottom = details.position.y-10.0
	var height := float(points*2)+13.0 if length > width-24.0 else float(points)+22.0
	notification.size = Vector2(width,height)
	notification.position = Vector2(map_area.get_center().x-width*0.5,bottom-height)

func accepts_map(point: Vector2) -> bool:
	if confirmation.visible or (is_portrait and details.visible and not details.is_placement()):
		return false
	return map_area.has_point(point) and not controls.get_rect().has_point(point) \
		and not map_title.get_rect().has_point(point)

func close_drawer() -> void:
	if is_portrait and details.visible:
		map_interrupted.emit()
		details.hide()
		_layout()
		refresh()

func open_page(page: String, id := 0, kind := "") -> void:
	map_interrupted.emit()
	details.populate(page,id,kind)
	details.show()
	_layout()
	var tab := page
	if page == "person":
		tab = "disciples"
	elif page == "building":
		tab = "sect"
	for key in nav_buttons:
		nav_buttons[key].set_pressed_no_signal(key == tab)
	refresh()

func refresh() -> void:
	if game == null:
		return
	date_label.text = game.calendar.label()
	time_label.text = game.calendar.hour_label()
	for key in game.data.resources:
		detail_labels[key].text = str(game.ledger.stock[key])
	detail_labels["people"].text = str(game.agents.size())
	for speed in speed_buttons:
		speed_buttons[speed].set_pressed_no_signal(game.calendar.speed == speed)
	map_hint.text = "宗门驻地   ·   %d × %d" % [game.world.size.x,game.world.size.y]
	if is_portrait:
		phone.refresh(game,details.page,details.visible,details.latest_activity())
	if details.visible:
		details.refresh()

func _process(delta: float) -> void:
	if game == null:
		return
	elapsed += delta
	if elapsed >= 0.12:
		elapsed = 0.0
		if OS.has_feature("android"):
			set_physical_safe_area(DisplayServer.get_display_safe_area())
		refresh()
	if notification.visible:
		notification_life -= delta
		if notification_life <= 0.0:
			notification.hide()

func record_activity(message: String) -> void:
	details.remember_activity(message)
	toast(message)

func toast(message: String) -> void:
	notification_label.text = message
	notification_life = 3.2
	notification.show()
	_position_toast()

func ask(title: String, message: String, action: String, value: Variant = null) -> void:
	map_interrupted.emit()
	pending_confirmation = [action,value]
	confirmation.present(title,message,action in ["demolish","save_slot","new"],_safe_rect(),is_portrait,art)

func _confirmed() -> void:
	if pending_confirmation.size() == 2:
		var action := pending_confirmation[0] as String
		var value = pending_confirmation[1]
		pending_confirmation.clear()
		command.emit(action,value)
