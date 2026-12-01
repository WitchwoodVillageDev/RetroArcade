class_name TitleScreen
extends Control
## Title screen: Start, Settings (disabled for now) and Quit.

const SKY := preload("res://assets/sprites/bg_sky.png")
const CITY := preload("res://assets/sprites/bg_city.png")
const SHIP := preload("res://assets/sprites/ship_level.png")

var _ship: TextureRect
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var sky := TextureRect.new()
	sky.texture = SKY
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(sky)

	var city := TextureRect.new()
	city.texture = CITY
	city.position = Vector2(0, 360 - 160)
	city.size = Vector2(640, 160)
	city.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	city.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(city)

	_ship = TextureRect.new()
	_ship.texture = SHIP
	_ship.size = Vector2(128, 64)
	_ship.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ship.position = Vector2(80, 150)
	add_child(_ship)

	var title := Hud.make_label("RUSTWAKE", 64, Color(1, 0.6, 0.25))
	title.position = Vector2(0, 36)
	title.size = Vector2(640, 80)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	var sub := Hud.make_label("the scrap skies will not save you", 12, Color(0.85, 0.75, 0.7))
	sub.position = Vector2(0, 112)
	sub.size = Vector2(640, 20)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)

	var menu := VBoxContainer.new()
	menu.position = Vector2(400, 160)
	menu.custom_minimum_size = Vector2(150, 0)
	menu.add_theme_constant_override("separation", 6)
	add_child(menu)

	var start := _button("START")
	start.pressed.connect(_on_start)
	menu.add_child(start)

	var settings := _button("SETTINGS")
	settings.disabled = true
	settings.focus_mode = Control.FOCUS_NONE
	settings.mouse_default_cursor_shape = Control.CURSOR_ARROW
	menu.add_child(settings)

	var quit := _button("QUIT")
	quit.pressed.connect(func(): get_tree().quit())
	menu.add_child(quit)

	start.grab_focus()


static func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 30)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color(1, 0.85, 0.6))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.42))
	var states := {
		"normal": Color(0.18, 0.1, 0.08, 0.85),
		"hover": Color(0.45, 0.2, 0.1, 0.95),
		"focus": Color(0.45, 0.2, 0.1, 0.95),
		"pressed": Color(0.6, 0.28, 0.12, 1.0),
		"disabled": Color(0.12, 0.1, 0.1, 0.6),
	}
	for state in states:
		var sb := StyleBoxFlat.new()
		sb.bg_color = states[state]
		sb.border_color = Color(0.7, 0.4, 0.2) if state != "disabled" else Color(0.3, 0.27, 0.27)
		sb.set_border_width_all(2 if state == "focus" else 1)
		b.add_theme_stylebox_override(state, sb)
	return b


func _process(delta: float) -> void:
	_t += delta
	_ship.position.y = 150 + sin(_t * 2.0) * 6.0


func _on_start() -> void:
	Game.new_game()
	get_tree().change_scene_to_file("res://scenes/level.tscn")
