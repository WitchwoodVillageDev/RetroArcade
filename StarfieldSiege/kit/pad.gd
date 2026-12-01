extends Node
## Input for every game (autoload `Pad`): one set of actions that keyboard, mouse and
## controller all drive, plus helpers for aiming, grid movement and which device is in use.
##
## Actions: up, down, left, right (WASD, arrows, d-pad, left stick)
##          a (Space, Enter, Z, J / A), b (X, K, Shift / B), x (C, L / X), y (V, I / Y)
##          lb (Q / LB), rb (E / RB), pause (Esc, P / Start), click / rclick (mouse buttons)
##          aim_up, aim_down, aim_left, aim_right (right stick)

const REPEAT_DELAY := 0.22
const REPEAT_RATE := 0.07

## True when the mouse was the last thing used (moved or clicked).
var using_mouse := false
## True when a controller was the last thing used.
var using_pad := false

var _held_dir := Vector2i.ZERO
var _repeat_timer := 0.0
var _repeat_dir := Vector2i.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_keys("up", [KEY_W, KEY_UP])
	_keys("down", [KEY_S, KEY_DOWN])
	_keys("left", [KEY_A, KEY_LEFT])
	_keys("right", [KEY_D, KEY_RIGHT])
	_keys("a", [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_J])
	_keys("b", [KEY_X, KEY_K, KEY_SHIFT])
	_keys("x", [KEY_C, KEY_L])
	_keys("y", [KEY_V, KEY_I])
	_keys("lb", [KEY_Q])
	_keys("rb", [KEY_E])
	_keys("pause", [KEY_ESCAPE, KEY_P])
	_buttons("up", [JOY_BUTTON_DPAD_UP])
	_buttons("down", [JOY_BUTTON_DPAD_DOWN])
	_buttons("left", [JOY_BUTTON_DPAD_LEFT])
	_buttons("right", [JOY_BUTTON_DPAD_RIGHT])
	_buttons("a", [JOY_BUTTON_A])
	_buttons("b", [JOY_BUTTON_B])
	_buttons("x", [JOY_BUTTON_X])
	_buttons("y", [JOY_BUTTON_Y])
	_buttons("lb", [JOY_BUTTON_LEFT_SHOULDER])
	_buttons("rb", [JOY_BUTTON_RIGHT_SHOULDER])
	_buttons("pause", [JOY_BUTTON_START])
	_mouse("click", MOUSE_BUTTON_LEFT)
	_mouse("rclick", MOUSE_BUTTON_RIGHT)
	_axis("up", JOY_AXIS_LEFT_Y, -1.0)
	_axis("down", JOY_AXIS_LEFT_Y, 1.0)
	_axis("left", JOY_AXIS_LEFT_X, -1.0)
	_axis("right", JOY_AXIS_LEFT_X, 1.0)
	_axis("aim_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis("aim_down", JOY_AXIS_RIGHT_Y, 1.0)
	_axis("aim_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("aim_right", JOY_AXIS_RIGHT_X, 1.0)
	_axis("lb", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis("rb", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for action in ["up", "down", "left", "right"]:
		InputMap.action_set_deadzone(action, 0.35)
	for action in ["aim_up", "aim_down", "aim_left", "aim_right"]:
		InputMap.action_set_deadzone(action, 0.25)
	# Menus (Godot's focus navigation) answer to the same keys and the left stick.
	for pair in [["ui_up", "up"], ["ui_down", "down"], ["ui_left", "left"], ["ui_right", "right"], ["ui_accept", "a"], ["ui_cancel", "b"]]:
		for ev in InputMap.action_get_events(pair[1]):
			if not InputMap.action_has_event(pair[0], ev):
				InputMap.action_add_event(pair[0], ev)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length() > 1.0 or event is InputEventMouseButton:
		using_mouse = true
		using_pad = false
	elif event is InputEventKey:
		using_mouse = false
		using_pad = false
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		using_mouse = false
		using_pad = true


func _process(delta: float) -> void:
	var d := _digital_dir()
	_repeat_dir = Vector2i.ZERO
	if d != _held_dir:
		_held_dir = d
		_repeat_timer = REPEAT_DELAY
		_repeat_dir = d
	elif d != Vector2i.ZERO:
		_repeat_timer -= delta
		if _repeat_timer <= 0.0:
			_repeat_timer = REPEAT_RATE
			_repeat_dir = d


## Analog movement, -1..1 on each axis.
func move() -> Vector2:
	return Input.get_vector("left", "right", "up", "down")


## A grid step this frame: once on press, then repeating while held. One axis only.
func step() -> Vector2i:
	return _repeat_dir


## A grid step only on the frame the direction is first pressed.
func step_once() -> Vector2i:
	var d := Vector2i.ZERO
	if Input.is_action_just_pressed("up"): d = Vector2i.UP
	elif Input.is_action_just_pressed("down"): d = Vector2i.DOWN
	elif Input.is_action_just_pressed("left"): d = Vector2i.LEFT
	elif Input.is_action_just_pressed("right"): d = Vector2i.RIGHT
	return d


## The right stick, or zero when it is at rest.
func aim_stick() -> Vector2:
	return Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")


## Which way to aim from `from` (global position): the right stick when it is pushed,
## the mouse when the mouse was used last, otherwise `fallback`.
func aim(node: CanvasItem, from: Vector2, fallback := Vector2.RIGHT) -> Vector2:
	var s := aim_stick()
	if s.length() > 0.3:
		return s.normalized()
	if using_mouse:
		var d := node.get_global_mouse_position() - from
		if d.length() > 2.0:
			return d.normalized()
	return fallback


func pressed(action: String) -> bool:
	return Input.is_action_just_pressed(action)


func held(action: String) -> bool:
	return Input.is_action_pressed(action)


## Shake the controller (if any).
func rumble(weak := 0.4, strong := 0.2, time := 0.15) -> void:
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, weak, strong, time)


func _digital_dir() -> Vector2i:
	var v := move()
	if v.length() < 0.5:
		return Vector2i.ZERO
	if absf(v.x) > absf(v.y):
		return Vector2i(signi(int(signf(v.x))), 0)
	return Vector2i(0, int(signf(v.y)))


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _keys(action: String, keys: Array) -> void:
	_ensure(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _buttons(action: String, buttons: Array) -> void:
	_ensure(action)
	for b in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		InputMap.action_add_event(action, ev)


func _mouse(action: String, button: MouseButton) -> void:
	_ensure(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _axis(action: String, axis: JoyAxis, value: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)
