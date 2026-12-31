extends Control

signal movement_changed(value: Vector2)
signal look_dragged(relative: Vector2)
signal action_changed(action: StringName, pressed: bool)
signal pause_pressed

var controls_enabled := true
var move_touch_index := -1
var look_touch_index := -1
var button_touches: Dictionary = {}
var move_value := Vector2.ZERO

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	resized.connect(queue_redraw)
	queue_redraw()

func set_controls_enabled(value: bool) -> void:
	controls_enabled = value
	visible = true
	if not value:
		_release_all_touches()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if not controls_enabled:
				if _button_at(touch.position) == &"pause":
					pause_pressed.emit()
				accept_event()
				return
			_handle_touch_begin(touch.index, touch.position)
		else:
			_handle_touch_end(touch.index)
		accept_event()
	elif event is InputEventScreenDrag and controls_enabled:
		var drag := event as InputEventScreenDrag
		if drag.index == move_touch_index:
			_update_move(drag.position)
		elif drag.index == look_touch_index:
			look_dragged.emit(drag.relative)
		accept_event()
	elif DisplayServer.is_touchscreen_available() and (event is InputEventMouseButton or event is InputEventMouseMotion):
		# Suppress synthetic mouse clicks on mobile; screen-touch events drive the overlay directly.
		accept_event()

func _handle_touch_begin(index: int, position: Vector2) -> void:
	var action := _button_at(position)
	if action == &"pause":
		pause_pressed.emit()
		return
	if action != &"":
		button_touches[index] = action
		action_changed.emit(action, true)
		queue_redraw()
		return
	if position.x < size.x * 0.43 and move_touch_index == -1:
		move_touch_index = index
		_update_move(position)
	elif position.x >= size.x * 0.43 and look_touch_index == -1:
		look_touch_index = index

func _handle_touch_end(index: int) -> void:
	if index == move_touch_index:
		move_touch_index = -1
		move_value = Vector2.ZERO
		movement_changed.emit(Vector2.ZERO)
	if index == look_touch_index:
		look_touch_index = -1
	if button_touches.has(index):
		var action: StringName = button_touches[index]
		button_touches.erase(index)
		var still_pressed := button_touches.values().has(action)
		if not still_pressed:
			action_changed.emit(action, false)
	queue_redraw()

func _release_all_touches() -> void:
	if move_touch_index != -1:
		move_touch_index = -1
		move_value = Vector2.ZERO
		movement_changed.emit(Vector2.ZERO)
	look_touch_index = -1
	var released: Dictionary = {}
	for action in button_touches.values():
		if not released.has(action):
			action_changed.emit(action, false)
			released[action] = true
	button_touches.clear()

func _update_move(position: Vector2) -> void:
	var center := _joystick_center()
	var radius := _joystick_radius()
	var offset := position - center
	if offset.length() > radius:
		offset = offset.normalized() * radius
	var value := offset / radius
	if value.length() < 0.13:
		value = Vector2.ZERO
	move_value = value
	movement_changed.emit(move_value)
	queue_redraw()

func _button_definitions() -> Array[Dictionary]:
	var button_radius := clampf(minf(size.x, size.y) * 0.075, 34.0, 58.0)
	var small_radius := button_radius * 0.88
	return [
		{"action": &"dash", "label": "DASH", "center": Vector2(size.x * 0.88, size.y * 0.62), "radius": small_radius},
		{"action": &"echo", "label": "ECHO", "center": Vector2(size.x * 0.73, size.y * 0.80), "radius": small_radius},
		{"action": &"jump", "label": "JUMP", "center": Vector2(size.x * 0.88, size.y * 0.80), "radius": small_radius},
		{"action": &"pause", "label": "II", "center": Vector2(size.x * 0.50, size.y * 0.095), "radius": button_radius * 0.52}
	]

func _button_at(position: Vector2) -> StringName:
	var definitions := _button_definitions()
	for i in range(definitions.size() - 1, -1, -1):
		var definition: Dictionary = definitions[i]
		var center: Vector2 = definition["center"]
		var radius: float = definition["radius"]
		if position.distance_to(center) <= radius * 1.18:
			return definition["action"]
	return &""

func _joystick_center() -> Vector2:
	return Vector2(size.x * 0.16, size.y * 0.79)

func _joystick_radius() -> float:
	return clampf(minf(size.x, size.y) * 0.105, 50.0, 82.0)

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if not controls_enabled:
		var pause_def := _button_definitions()[3]
		var pause_center: Vector2 = pause_def["center"]
		var pause_radius: float = pause_def["radius"]
		draw_circle(pause_center, pause_radius, Color(0.015, 0.028, 0.03, 0.34))
		draw_arc(pause_center, pause_radius, 0.0, TAU, 32, Color(0.36, 0.65, 0.6, 0.72), 2.0, true)
		_draw_text(pause_center + Vector2(-pause_radius, pause_radius * 0.32), "II", pause_radius * 2.0, 13, Color(0.9, 0.96, 0.9, 0.94))
		return
	var radius := _joystick_radius()
	var center := _joystick_center()
	draw_circle(center, radius, Color(0.015, 0.028, 0.03, 0.34))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.22, 0.72, 0.66, 0.62), 2.2, true)
	draw_arc(center, radius * 0.62, 0.0, TAU, 36, Color(0.42, 0.59, 0.55, 0.25), 1.0, true)
	var knob_center := center + move_value * radius * 0.7
	draw_circle(knob_center, radius * 0.34, Color(0.1, 0.36, 0.34, 0.62))
	draw_arc(knob_center, radius * 0.34, 0.0, TAU, 32, Color(0.4, 0.95, 0.83, 0.78), 2.0, true)
	_draw_text(center + Vector2(-radius, radius * 0.82), "MOVE", radius * 2.0, 12, Color(0.8, 0.9, 0.84, 0.85))

	for definition in _button_definitions():
		var action: StringName = definition["action"]
		var button_center: Vector2 = definition["center"]
		var button_radius: float = definition["radius"]
		var active := button_touches.values().has(action)
		var fill := Color(0.025, 0.045, 0.048, 0.38)
		var outline := Color(0.36, 0.65, 0.6, 0.72)
		if active:
			fill = Color(0.07, 0.34, 0.31, 0.72)
			outline = Color(0.45, 1.0, 0.86, 0.98)
		draw_circle(button_center, button_radius, fill)
		draw_arc(button_center, button_radius, 0.0, TAU, 40, outline, 2.0, true)
		_draw_text(button_center + Vector2(-button_radius, button_radius * 0.32), str(definition["label"]), button_radius * 2.0, int(clampf(button_radius * 0.33, 10.0, 15.0)), Color(0.9, 0.96, 0.9, 0.94))

	_draw_text(Vector2(size.x * 0.43, size.y * 0.19), "DRAG TO LOOK", size.x * 0.24, 11, Color(0.72, 0.84, 0.8, 0.48))

func _draw_text(position: Vector2, value: String, width: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	draw_string(font, position, value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
