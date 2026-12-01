class_name Hud
extends CanvasLayer
## On-screen info: score, health, lives, bombs, powerup timers, boss bar, big center text and the controls key.

const SHIP_ICON := preload("res://assets/sprites/ship_level.png")
const BOMB_ICON := preload("res://assets/sprites/pickup_bomb.png")

var player: Player

var _score: Label
var _health_bar: ProgressBar
var _shield_label: Label
var _lives_box: HBoxContainer
var _bomb_label: Label
var _powerups: Label
var _center: Label
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _center_tween: Tween


static func make_label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.04))
	l.add_theme_constant_override("outline_size", maxi(2, size / 6))
	return l


static func make_bar(fill: Color, width: float, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, height)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.07, 0.07, 0.85)
	bg.border_color = Color(0.45, 0.3, 0.2)
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left: score, health, lives, bombs, active powerups.
	var tl := VBoxContainer.new()
	tl.position = Vector2(8, 6)
	tl.add_theme_constant_override("separation", 2)
	root.add_child(tl)
	_score = make_label("SCORE 0", 14, Color(1, 0.85, 0.5))
	tl.add_child(_score)
	var hrow := HBoxContainer.new()
	hrow.add_child(make_label("HP", 10))
	_health_bar = make_bar(Color(0.85, 0.25, 0.15), 90, 8)
	_health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hrow.add_child(_health_bar)
	_shield_label = make_label("", 10, Color(0.4, 0.95, 1))
	hrow.add_child(_shield_label)
	tl.add_child(hrow)
	var row2 := HBoxContainer.new()
	_lives_box = HBoxContainer.new()
	_lives_box.add_theme_constant_override("separation", 0)
	row2.add_child(_lives_box)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(8, 0)
	row2.add_child(spacer)
	var bomb_icon := TextureRect.new()
	bomb_icon.texture = BOMB_ICON
	bomb_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bomb_icon.custom_minimum_size = Vector2(16, 16)
	row2.add_child(bomb_icon)
	_bomb_label = make_label("x1", 10)
	row2.add_child(_bomb_label)
	tl.add_child(row2)
	_powerups = make_label("", 10, Color(0.6, 1, 0.5))
	tl.add_child(_powerups)

	# Top-center: boss health.
	_boss_box = VBoxContainer.new()
	_boss_box.position = Vector2(200, 6)
	_boss_box.visible = false
	var boss_label := make_label("WAR ENGINE", 10, Color(1, 0.4, 0.3))
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(boss_label)
	_boss_bar = make_bar(Color(0.9, 0.15, 0.2), 240, 8)
	_boss_box.add_child(_boss_bar)
	root.add_child(_boss_box)

	# Center: countdown and announcements.
	_center = make_label("", 64, Color(1, 0.8, 0.35))
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.pivot_offset = Vector2(320, 180)
	root.add_child(_center)

	# Bottom-right: controls key.
	root.add_child(_make_controls_key())


func _make_controls_key() -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.05, 0.05, 0.7)
	style.border_color = Color(0.55, 0.35, 0.2)
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel", style)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 0)
	for row in [["", "KEYBOARD", "PAD"], ["Fire", "SPACE", "(A)"], ["Bomb", "E", "(X)"], ["Move", "WASD", "L-Stick"]]:
		for i in row.size():
			var c := Color(0.75, 0.7, 0.65) if i == 0 or row[0] == "" else Color(1, 0.85, 0.5)
			grid.add_child(make_label(row[i], 9, c))
	panel.add_child(grid)
	# Pin to the bottom-right corner and grow up/left to fit the contents.
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -6
	panel.offset_top = -6
	panel.offset_right = -6
	panel.offset_bottom = -6
	return panel


func _process(_delta: float) -> void:
	_score.text = "SCORE %d" % Game.score
	_bomb_label.text = "x%d" % Game.bombs
	if _lives_box.get_child_count() != Game.lives:
		for c in _lives_box.get_children():
			c.queue_free()
		for i in Game.lives:
			var icon := TextureRect.new()
			icon.texture = SHIP_ICON
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.custom_minimum_size = Vector2(24, 12)
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_lives_box.add_child(icon)
	if player:
		_health_bar.max_value = Game.max_health()
		_health_bar.value = maxi(player.health, 0) if player.alive else 0
		_shield_label.text = "SHIELD %d" % player.shield if player.shield > 0 else ""
		var parts: Array[String] = []
		if player.triple_time > 0.0:
			parts.append("TRIPLE %ds" % ceili(player.triple_time))
		if player.auto_time > 0.0:
			parts.append("AUTO-FIRE %ds" % ceili(player.auto_time))
		_powerups.text = "  ".join(parts)


## Shows big center text. Pops in with a scale tween; clears after `hold` seconds (0 = stays).
func announce(text: String, hold: float = 0.0, color := Color(1, 0.8, 0.35)) -> void:
	if _center_tween:
		_center_tween.kill()  # stop the previous message from fading this one out
	_center.text = text
	_center.add_theme_color_override("font_color", color)
	_center.scale = Vector2(1.6, 1.6)
	_center.modulate.a = 1.0
	var tw := create_tween()
	_center_tween = tw
	tw.tween_property(_center, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if hold > 0.0:
		tw.tween_interval(hold)
		tw.tween_property(_center, "modulate:a", 0.0, 0.25)


func show_boss_bar(on: bool) -> void:
	_boss_box.visible = on
	_boss_bar.max_value = 1.0
	_boss_bar.step = 0.001
	_boss_bar.value = 1.0


func set_boss_health(ratio: float) -> void:
	_boss_bar.value = ratio
