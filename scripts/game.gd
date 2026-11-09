extends Node
## Global game state (autoloaded as `Game`): score, lives, upgrades and the input map.

const START_LIVES := 4
const START_BOMBS := 1
const MAX_UPGRADE := 5
const LEVEL_COUNT := 3

const BASE_HEALTH := 5
const BASE_SPEED := 220.0
const BASE_DAMAGE := 1.0

var score := 0
var lives := START_LIVES
var bombs := START_BOMBS
var level := 1
var upgrades := {"health": 0, "speed": 0, "damage": 0}


func _ready() -> void:
	_setup_input()


func new_game() -> void:
	score = 0
	lives = START_LIVES
	bombs = START_BOMBS
	level = 1
	upgrades = {"health": 0, "speed": 0, "damage": 0}


func max_health() -> int:
	return BASE_HEALTH + upgrades["health"] * 2


func move_speed() -> float:
	return BASE_SPEED + upgrades["speed"] * 30.0


func gun_damage() -> float:
	return BASE_DAMAGE + upgrades["damage"] * 0.5


func upgrade_cost(key: String) -> int:
	return 1500 * (upgrades[key] + 1)


func try_buy(key: String) -> bool:
	if upgrades[key] >= MAX_UPGRADE:
		return false
	var cost := upgrade_cost(key)
	if score < cost:
		return false
	score -= cost
	upgrades[key] += 1
	return true


# --- Input -------------------------------------------------------------------

func _setup_input() -> void:
	_add_keys("move_up", [KEY_W])
	_add_keys("move_down", [KEY_S])
	_add_keys("move_left", [KEY_A])
	_add_keys("move_right", [KEY_D])
	_add_keys("fire", [KEY_SPACE])
	_add_keys("bomb", [KEY_E])
	_add_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_button("fire", JOY_BUTTON_A)
	_add_button("bomb", JOY_BUTTON_X)
	for action in ["move_up", "move_down", "move_left", "move_right"]:
		InputMap.action_set_deadzone(action, 0.2)


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _add_keys(action: String, keys: Array) -> void:
	_ensure(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_axis(action: String, axis: JoyAxis, value: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _add_button(action: String, button: JoyButton) -> void:
	_ensure(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
