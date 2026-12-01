extends Control
## Between-level upgrade shop: spend score on health, speed and gun damage.

const SKY := preload("res://assets/sprites/bg_sky.png")

const ITEMS := [
	{"key": "health", "name": "HULL PLATING", "desc": "+2 max health"},
	{"key": "speed", "name": "THRUSTERS", "desc": "+30 move speed"},
	{"key": "damage", "name": "GUN CALIBER", "desc": "+50% bullet damage"},
]

var _score_label: Label
var _buttons := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = SKY
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.5, 0.45, 0.45)
	add_child(bg)

	var title := Hud.make_label("SCRAPYARD - UPGRADES", 28, Color(1, 0.6, 0.25))
	title.position = Vector2(0, 20)
	title.size = Vector2(640, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	_score_label = Hud.make_label("", 16, Color(1, 0.85, 0.5))
	_score_label.position = Vector2(0, 62)
	_score_label.size = Vector2(640, 24)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_score_label)

	var list := VBoxContainer.new()
	list.position = Vector2(170, 100)
	list.add_theme_constant_override("separation", 8)
	add_child(list)

	var first: Button
	for item in ITEMS:
		var b := _make_button()
		b.pressed.connect(_buy.bind(item["key"]))
		list.add_child(b)
		_buttons[item["key"]] = b
		if first == null:
			first = b

	var next := _make_button()
	next.text = "LAUNCH LEVEL %d" % (Game.level + 1)
	next.pressed.connect(_on_continue)
	list.add_child(next)

	_refresh()
	first.grab_focus()


func _make_button() -> Button:
	var b := TitleScreen._button("")
	b.custom_minimum_size = Vector2(300, 40)
	b.add_theme_font_size_override("font_size", 12)
	return b


func _refresh() -> void:
	_score_label.text = "SCORE TO SPEND: %d" % Game.score
	for item in ITEMS:
		var key: String = item["key"]
		var lvl: int = Game.upgrades[key]
		var b: Button = _buttons[key]
		var pips := "#".repeat(lvl) + "-".repeat(Game.MAX_UPGRADE - lvl)
		if lvl >= Game.MAX_UPGRADE:
			b.text = "%s  [%s]  MAXED" % [item["name"], pips]
		else:
			b.text = "%s  [%s]  %s  -  %d" % [item["name"], pips, item["desc"], Game.upgrade_cost(key)]
		b.modulate = Color.WHITE if Game.score >= Game.upgrade_cost(key) and lvl < Game.MAX_UPGRADE else Color(0.6, 0.6, 0.6)


func _buy(key: String) -> void:
	Game.try_buy(key)
	_refresh()


func _on_continue() -> void:
	Game.level += 1
	get_tree().change_scene_to_file("res://scenes/level.tscn")
