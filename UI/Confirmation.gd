class_name SectConfirm
extends Control
## An in-canvas modal shares the game's input, theme and safe-area coordinates.

signal confirmed
signal canceled

var style: SectStyle
var icon: TextureRect
var heading: Label
var message: Label
var card: PanelContainer
var body: ScrollContainer
var cancel_button: Button
var ok_button: Button
var dialog_text := ""
var previous_focus: Control
var dangerous := false

func setup(ui_style: SectStyle, art: SectArt) -> void:
	style = ui_style
	theme = style.theme
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03,0.09,0.08,0.82)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var stack := style.column(14)
	var header := style.row(12)
	icon = style.picture(art.icon("alert"),Vector2(44,44))
	header.add_child(icon)
	heading = style.label("",32,SectStyle.GOLD,true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(heading)
	stack.add_child(header)
	var divider := ColorRect.new()
	divider.color = Color("#6c8166")
	divider.custom_minimum_size.y = 2
	divider.mouse_filter = MOUSE_FILTER_IGNORE
	stack.add_child(divider)
	body = ScrollContainer.new()
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.scroll_deadzone = 12
	message = style.wrapped("",SectStyle.LIGHT,24)
	message.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(message)
	stack.add_child(body)
	var row := style.row(12)
	cancel_button = style.button("取消",null,105)
	cancel_button.name = "CancelAction"
	cancel_button.focus_mode = FOCUS_ALL
	cancel_button.pressed.connect(cancel)
	ok_button = style.button("确认",null,105)
	ok_button.name = "ConfirmAction"
	ok_button.focus_mode = FOCUS_ALL
	ok_button.pressed.connect(_accept)
	for button in [cancel_button,ok_button]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)
	stack.add_child(row)
	card = style.card(stack,SectStyle.BACK,SectStyle.GOLD,25,22)
	card.add_theme_stylebox_override("panel",style.frame_box())
	add_child(card)
	hide()

func present(title: String, text: String, risk: bool, safe: Rect2, portrait: bool, art: SectArt) -> void:
	previous_focus = get_viewport().gui_get_focus_owner()
	dangerous = risk
	heading.text = title
	heading.add_theme_color_override("font_color",SectStyle.ALERT if risk else SectStyle.GOLD)
	icon.texture = art.icon("alert" if risk else "sect")
	dialog_text = text
	message.text = text
	if risk:
		style.danger(ok_button)
	else:
		style.accent(ok_button)
	fit(safe,portrait)
	body.set_deferred("scroll_vertical",0)
	show()
	cancel_button.grab_focus()

func fit(safe: Rect2, portrait: bool) -> void:
	if card == null:
		return
	var width := minf(safe.size.x-28,610.0 if portrait else 476.0)
	var font_size := 24 if portrait else 17
	heading.add_theme_font_size_override("font_size",31 if portrait else 23)
	message.add_theme_font_size_override("font_size",font_size)
	for button in [cancel_button,ok_button]:
		button.custom_minimum_size.y = 108 if portrait else 50
		button.add_theme_font_size_override("font_size",25 if portrait else 18)
	var approximate_chars := maxf(1.0,(width-62)/font_size)
	var lines := 0.0
	for line in dialog_text.split("\n"):
		lines += maxf(1.0,ceilf(line.length()/approximate_chars))
	body.custom_minimum_size.y = clampf(lines*(font_size+10.0)+8.0,66.0,minf(safe.size.y*0.42,300.0))
	card.reset_size()
	card.size.x = width
	card.position = safe.get_center()-Vector2(card.size.x,card.get_combined_minimum_size().y)*0.5

func get_ok_button() -> Button:
	return ok_button

func get_cancel_button() -> Button:
	return cancel_button

func _accept() -> void:
	if not visible:
		return
	_close()
	confirmed.emit()

func cancel() -> void:
	if not visible:
		return
	_close()
	canceled.emit()

func _close() -> void:
	hide()
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	previous_focus = null
