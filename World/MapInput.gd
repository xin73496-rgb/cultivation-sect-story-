class_name SectMapInput
extends Node

signal tapped(point: Vector2)
signal long_pressed(point: Vector2)
signal pointed(cell: Vector2i)

var view: SectWorldView
var accepts: Callable
var touches: Dictionary = {}
var held_fingers: Dictionary = {}
var discarded: Dictionary = {}
var touch_start := Vector2.ZERO
var touch_start_ms := 0
var touch_moved := false
var block_confirmation := false
var first_finger := -1
var first_finger_start := Vector2.ZERO
var emulated_map_press := false
var emulated_start := Vector2.ZERO
var mouse_button: MouseButton = MOUSE_BUTTON_NONE
var mouse_start := Vector2.ZERO
var mouse_previous := Vector2.ZERO
var mouse_moved := false

func cancel_gesture() -> void:
	for finger in touches:
		discarded[finger] = true
	touches.clear()
	mouse_button = MOUSE_BUTTON_NONE

func reset_gesture() -> void:
	cancel_gesture()
	held_fingers.clear()
	discarded.clear()
	emulated_map_press = false
	block_confirmation = true

func _input(event: InputEvent) -> void:
	if view == null:
		return
	if event is InputEventScreenTouch:
		_touch(event)
	elif event is InputEventScreenDrag:
		if event.index == first_finger and first_finger_start.distance_to(event.position) > _slop():
			block_confirmation = true
		if touches.has(event.index):
			_touch_drag(event)
			get_viewport().set_input_as_handled()
		elif discarded.has(event.index):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		_emulated_mouse(event)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		block_confirmation = false
	elif event is InputEventMouseMotion and mouse_button != MOUSE_BUTTON_NONE:
		_mouse_drag(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == mouse_button:
		var click := not mouse_moved and mouse_button == MOUSE_BUTTON_LEFT \
			and mouse_start.distance_to(event.position) <= _slop()
		mouse_button = MOUSE_BUTTON_NONE
		get_viewport().set_input_as_handled()
		if click:
			_tap(event.position)

func _unhandled_input(event: InputEvent) -> void:
	if view == null or not event is InputEventMouse or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		var cell := view.cell_at(event.position) if accepts.call(event.position) else Vector2i(-1,-1)
		pointed.emit(cell)
	elif event is InputEventMouseButton and event.pressed and accepts.call(event.position):
		_mouse_press(event)

func _touch(event: InputEventScreenTouch) -> void:
	var finger := event.index
	if event.pressed:
		if held_fingers.is_empty():
			first_finger = finger
			first_finger_start = event.position
			block_confirmation = false
		else:
			block_confirmation = true
		held_fingers[finger] = true
		if touches.is_empty():
			if held_fingers.size() != 1 or not accepts.call(event.position):
				return
			touch_start = event.position
			touch_start_ms = Time.get_ticks_msec()
			touch_moved = false
		else:
			# A second finger belongs to the current map gesture even over a control.
			touch_moved = true
		touches[finger] = event.position
		get_viewport().set_input_as_handled()
		return

	held_fingers.erase(finger)
	if event.canceled:
		block_confirmation = true
	if discarded.erase(finger):
		get_viewport().set_input_as_handled()
		return
	if not touches.erase(finger):
		return
	get_viewport().set_input_as_handled()
	if touches.is_empty() and not touch_moved and not event.canceled \
			and touch_start.distance_to(event.position) <= _slop():
		var ms := Time.get_ticks_msec()-touch_start_ms
		if ms >= int(view.game.data.game["camera"]["long_press_ms"]) and accepts.call(event.position):
			long_pressed.emit(event.position)
		else:
			_tap(event.position)

func _emulated_mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			emulated_start = event.position
			emulated_map_press = not touches.is_empty() or accepts.call(event.position)
		elif emulated_start.distance_to(event.position) > _slop():
			block_confirmation = true
		if emulated_map_press:
			get_viewport().set_input_as_handled()
		if not event.pressed:
			emulated_map_press = false
	elif emulated_map_press:
		get_viewport().set_input_as_handled()

func _slop() -> float:
	return float(view.game.data.game["camera"]["drag_slop"])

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
			view.zoom_by(event.position.distance_to(other) / previous_range, (before + other) * 0.5,
				(event.position - before) * 0.5)
	elif touch_moved:
		view.pan(event.position - before)
	elif touch_start.distance_to(event.position) > _slop():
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
	elif mouse_start.distance_to(point) > _slop():
		mouse_moved = true
		view.pan(point - mouse_start)
	mouse_previous = point
