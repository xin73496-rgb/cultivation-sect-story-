class_name SectMapInput
extends Node

signal tapped(point: Vector2)
signal pointed(cell: Vector2i)

var view: SectWorldView
var accepts: Callable
var touches: Dictionary = {}
var touch_start := Vector2.ZERO
var touch_moved := false
var mouse_button: MouseButton = MOUSE_BUTTON_NONE
var mouse_start := Vector2.ZERO
var mouse_previous := Vector2.ZERO
var mouse_moved := false

func _input(event: InputEvent) -> void:
	if view == null:
		return
	if event is InputEventScreenDrag and touches.has(event.index):
		_touch_drag(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed and touches.has(event.index):
		touches.erase(event.index)
		if touches.is_empty() and not touch_moved and not event.canceled:
			_tap(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and mouse_button != MOUSE_BUTTON_NONE:
		_mouse_drag(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == mouse_button:
		var click := not mouse_moved and mouse_button == MOUSE_BUTTON_LEFT
		mouse_button = MOUSE_BUTTON_NONE
		if click:
			_tap(event.position)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if view == null:
		return
	if event is InputEventScreenTouch and event.pressed \
			and (not touches.is_empty() or accepts.call(event.position)):
		if touches.is_empty():
			touch_start = event.position
			touch_moved = false
		else:
			touch_moved = true
		touches[event.index] = event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion:
			var cell := view.cell_at(event.position) if accepts.call(event.position) else Vector2i(-1,-1)
			pointed.emit(cell)
		elif event is InputEventMouseButton and event.pressed and accepts.call(event.position):
			_mouse_press(event)

func _tap(point: Vector2) -> void:
	if accepts.call(point):
		tapped.emit(point)

func _touch_drag(event: InputEventScreenDrag) -> void:
	var before: Vector2 = touches[event.index]
	touches[event.index] = event.position
	if touches.size() >= 2:
		var ids := touches.keys()
		if event.index not in [ids[0], ids[1]]:
			return
		var other_index = ids[1] if ids[0] == event.index else ids[0]
		var other: Vector2 = touches[other_index]
		var previous_range := before.distance_to(other)
		if previous_range > 1.0:
			view.zoom_by(event.position.distance_to(other) / previous_range, (before + other) * 0.5)
			view.pan((event.position - before) * 0.5)
	elif touch_moved:
		view.pan(event.position - before)
	elif touch_start.distance_to(event.position) > float(view.game.data.game["camera"]["drag_slop"]):
		touch_moved = true
		view.pan(event.position - touch_start)

func _mouse_press(event: InputEventMouseButton) -> void:
	var step := float(view.game.data.game["camera"]["zoom_step"])
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		view.zoom_by(step if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / step, event.position)
	elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
		mouse_button = event.button_index
		mouse_start = event.position
		mouse_previous = mouse_start
		mouse_moved = false
	else:
		return
	get_viewport().set_input_as_handled()

func _mouse_drag(point: Vector2) -> void:
	if mouse_moved:
		view.pan(point - mouse_previous)
	elif mouse_start.distance_to(point) > float(view.game.data.game["camera"]["drag_slop"]):
		mouse_moved = true
		view.pan(point - mouse_start)
	mouse_previous = point
