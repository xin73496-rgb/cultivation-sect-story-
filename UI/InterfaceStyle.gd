class_name SectStyle
extends RefCounted

const BACK := Color("#16332f")
const PANEL := Color("#193831")
const CARD := Color("#294b40")
const EDGE := Color("#60816b")
const LIGHT := Color("#fff1d0")
const GOLD := Color("#ecc989")
const MUTED := Color("#b6ccbb")
const JADE := Color("#bce2bb")
const ALERT := Color("#f4b29b")

var theme: Theme
var serif: Font

func _init() -> void:
	theme = Theme.new()
	theme.default_font = load("res://Assets/Fonts/YunqiSans.otf")
	theme.default_font_size = 16
	serif = load("res://Assets/Fonts/YunqiSerif.otf")
	theme.set_color("font_color", "Label", LIGHT)
	var states := {
		"normal": box(Color("#2a5044"), Color("#63866d"), 5),
		"hover": box(Color("#3a6654"), Color("#8aa682"), 5),
		"pressed": box(Color("#566b46"), GOLD, 5),
		"disabled": box(Color("#243731"), Color("#3c5148"), 5),
		"focus": box(Color(0,0,0,0), GOLD, 5)
	}
	for state in states:
		for control in ["Button","OptionButton","CheckButton"]:
			theme.set_stylebox(state,control,states[state])
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		for control in ["Button","OptionButton","CheckButton"]:
			theme.set_color(state,control,LIGHT if state != "font_pressed_color" else Color("#ffe7ac"))
	theme.set_color("font_disabled_color","Button",Color("#81958a"))
	theme.set_constant("h_separation","Button",8)
	theme.set_stylebox("slider","HSlider",box(Color("#183930"),EDGE,3,1,3))
	theme.set_stylebox("grabber_area","HSlider",box(Color("#75a384"),EDGE,3,0,3))
	theme.set_stylebox("grabber_area_highlight","HSlider",box(Color("#98b98f"),EDGE,3,0,3))
	var knob = preload("res://Assets/Icons/state.png")
	for part in ["grabber","grabber_highlight","grabber_disabled"]:
		theme.set_icon(part,"HSlider",knob)
	theme.set_stylebox("background","ProgressBar",box(Color("#162c27"),Color("#435d51"),3))
	theme.set_stylebox("fill","ProgressBar",box(Color("#72a88a"),Color(0,0,0,0),3,0))
	theme.set_stylebox("panel","PopupMenu",box(BACK,EDGE,6))
	theme.set_stylebox("hover","PopupMenu",box(CARD,EDGE,3))
	theme.set_color("font_color","PopupMenu",LIGHT)
	theme.set_constant("v_separation","PopupMenu",10)
	theme.set_stylebox("scroll","VScrollBar",box(Color("#20352e"),Color(0,0,0,0),4,0,3))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		theme.set_stylebox(state,"VScrollBar",box(Color("#5c7f6d"),Color(0,0,0,0),4,0,4))

func box(fill: Color, border: Color, radius := 5, width := 1, margin := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = radius > 0
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_content_margin(side,margin)
	return style

func label(text: String, size := 16, color := LIGHT, display := false) -> Label:
	var node := Label.new()
	node.text = text
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_color_override("font_color",color)
	node.add_theme_font_size_override("font_size",size)
	if display:
		node.add_theme_font_override("font",serif)
	return node

func button(text: String, icon: Texture2D = null, height := 40) -> Button:
	var node := Button.new()
	node.text = text
	node.icon = icon
	node.custom_minimum_size.y = height
	node.focus_mode = Control.FOCUS_NONE
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_constant_override("icon_max_width",30)
	node.add_theme_font_size_override("font_size",15)
	return node

func row(spacing := 8) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation",spacing)
	return node

func column(spacing := 8) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation",spacing)
	return node

func pad(x: int, y: int) -> MarginContainer:
	var node := MarginContainer.new()
	node.add_theme_constant_override("margin_left",x)
	node.add_theme_constant_override("margin_right",x)
	node.add_theme_constant_override("margin_top",y)
	node.add_theme_constant_override("margin_bottom",y)
	return node

func picture(texture: Texture2D, size: Vector2) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = size
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func wrapped(text: String, color := MUTED, size := 15) -> Label:
	var node := label(text,size,color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node

func card(content: Control, tint := CARD, edge := EDGE, x := 11, y := 9) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",box(tint,edge,6))
	var inner := pad(x,y)
	inner.add_child(content)
	panel.add_child(inner)
	return panel

func accent(button_node: Button) -> void:
	button_node.add_theme_stylebox_override("normal",box(Color("#554a33"),Color("#aa8d5e"),5))
	button_node.add_theme_stylebox_override("hover",box(Color("#675739"),GOLD,5))

func frame_box() -> StyleBoxTexture:
	var decoration := StyleBoxTexture.new()
	decoration.texture = preload("res://Assets/UI/lacquer_frame.png")
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		decoration.set_texture_margin(side,9)
		decoration.set_content_margin(side,4)
	return decoration

func danger(button_node: Button) -> void:
	button_node.add_theme_stylebox_override("normal",box(Color("#734945"),Color("#c98672"),6))
	button_node.add_theme_stylebox_override("hover",box(Color("#8b5650"),ALERT,6))
	button_node.add_theme_stylebox_override("pressed",box(Color("#593d37"),ALERT,6))
