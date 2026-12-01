class_name RetroGame
extends Node2D
## Base for every game's main scene: title screen, pause menu, game over, HUD, high score,
## music and screen shake. A game extends this and overrides the virtual methods:
##   _setup()           set game_title, controls, music, colours (once, before the title)
##   _game_start()      build a fresh game inside `world`
##   _game_update(dt)   run one frame of play (not called while paused or over)
##   hud_text()         extra text for the HUD's right side
## and calls add_score(), lose_life(), end_game(won), banner(text) and shake(amount).

const W := 640
const H := 360

enum State { TITLE, PLAY, PAUSED, OVER }

var game_title := "GAME"
var tagline := ""
## Lines shown on the title screen, e.g. "MOVE  WASD / LEFT STICK".
var controls: Array[String] = []
var music_seed := 1
var music_bpm := 132.0
var music_minor := false
var start_lives := 3
var show_lives := true
var show_score := true
## Higher is better unless this is set (e.g. strokes in golf).
var lower_score_wins := false

var state := State.TITLE
var score := 0
var lives := 3
var high_score := 0
## Goes up on every start, so a delayed callback can tell the run it belongs to has ended.
var run := 0
## Everything that belongs to one play goes in here; it is cleared on every start.
var world: Node2D
var ui: CanvasLayer
## A scrolling game sets this to its Camera2D so screen shake moves the camera.
var camera: Camera2D

var _hud_left: Label
var _hud_right: Label
var _panel: Control
var _panel_title: Label
var _panel_body: Label
var _menu: VBoxContainer
var _banner: Label
var _shake := 0.0
var _grace := 0.0
var _has_high := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.set_default_clear_color(Color(0.05, 0.05, 0.09))
	_setup()
	_load_high()
	world = Node2D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	_build_ui()
	show_title()


# --- Virtual ---------------------------------------------------------------------------

func _setup() -> void:
	pass


func _game_start() -> void:
	pass


func _game_update(_delta: float) -> void:
	pass


func hud_text() -> String:
	return ""


## Shown on the title screen behind the menu; override to draw a backdrop in `world`.
func _title_backdrop() -> void:
	pass


# --- Flow ------------------------------------------------------------------------------

func show_title() -> void:
	state = State.TITLE
	get_tree().paused = false
	Sfx.pause_music(false)
	_clear_world()
	_title_backdrop()
	var body := tagline + "\n\n" if tagline != "" else ""
	body += "\n".join(controls)
	if _has_high and (high_score > 0 or lower_score_wins):
		body += "\n\nBEST  %d" % high_score
	_show_panel(game_title, body, [["START", start_game], ["QUIT", _quit]])
	Sfx.music(music_seed + 1000, music_bpm * 0.8, music_minor, 4)


func start_game() -> void:
	_clear_world()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	run += 1
	score = 0
	lives = start_lives
	state = State.PLAY
	get_tree().paused = false
	_panel.hide()
	_grace = 0.15
	Sfx.music(music_seed, music_bpm, music_minor)
	_game_start()


func pause() -> void:
	if state != State.PLAY:
		return
	state = State.PAUSED
	get_tree().paused = true
	Sfx.pause_music(true)
	Sfx.play("back")
	_show_panel("PAUSED", "", [["RESUME", resume], ["RESTART", start_game], ["TITLE", show_title]])


func resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAY
	get_tree().paused = false
	Sfx.pause_music(false)
	_panel.hide()
	_grace = 0.15


## End the run. won picks the heading; msg is shown under it.
func end_game(won := false, msg := "") -> void:
	if state != State.PLAY:
		return
	state = State.OVER
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var best := not _has_high or (score < high_score if lower_score_wins else score > high_score)
	if best and (won or not lower_score_wins):
		high_score = score
		_has_high = true
		_save_high()
	var body := msg + "\n\n" if msg != "" else ""
	if show_score:
		body += "SCORE  %d\nBEST  %d" % [score, high_score]
		if best and (won or not lower_score_wins):
			body += "\nNEW RECORD!"
	Sfx.stop_music()
	Sfx.play("win" if won else "lose")
	_show_panel("YOU WIN!" if won else "GAME OVER", body, [["PLAY AGAIN", start_game], ["TITLE", show_title]])


func add_score(n: int, at := Vector2.INF) -> void:
	score += n
	if at != Vector2.INF and n != 0:
		Fx.popup(world, at, ("+%d" % n) if n > 0 else str(n), Color(1, 0.9, 0.3), 12)


## Take a life; ends the game when none are left. Returns true if lives remain.
func lose_life() -> bool:
	lives -= 1
	shake(6.0)
	Pad.rumble(0.6, 0.6, 0.3)
	if lives <= 0:
		end_game(false)
		return false
	Sfx.play("hurt")
	return true


## Big text across the middle of the screen for a moment.
func banner(text: String, time := 1.4, color := Color(1, 0.85, 0.3)) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.modulate.a = 1.0
	_banner.show()
	var t := _banner.create_tween()
	t.tween_interval(time)
	t.tween_property(_banner, "modulate:a", 0.0, 0.3)
	t.tween_callback(_banner.hide)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func is_playing() -> bool:
	return state == State.PLAY


func _process(delta: float) -> void:
	if state == State.PLAY:
		if Pad.pressed("pause"):
			pause()
		elif _grace > 0.0:
			_grace -= delta
		else:
			_game_update(delta)
	elif state == State.PAUSED and Pad.pressed("pause"):
		resume()
	var jolt := Vector2.ZERO
	if _shake > 0.05 and state != State.PAUSED:
		_shake = lerpf(_shake, 0.0, minf(1.0, delta * 12.0))
		jolt = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)).round()
	if is_instance_valid(camera):
		camera.offset = jolt
		world.position = Vector2.ZERO
	else:
		world.position = jolt
	_update_hud()


# --- UI --------------------------------------------------------------------------------

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 10
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)
	_hud_left = _make_label(16, HORIZONTAL_ALIGNMENT_LEFT)
	_hud_left.position = Vector2(8, 4)
	_hud_left.size = Vector2(300, 20)
	ui.add_child(_hud_left)
	_hud_right = _make_label(16, HORIZONTAL_ALIGNMENT_RIGHT)
	_hud_right.position = Vector2(W - 308, 4)
	_hud_right.size = Vector2(300, 20)
	ui.add_child(_hud_right)
	_banner = _make_label(32, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.position = Vector2(0, H / 2 - 30)
	_banner.size = Vector2(W, 60)
	_banner.hide()
	ui.add_child(_banner)

	_panel = Control.new()
	_panel.size = Vector2(W, H)
	ui.add_child(_panel)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.size = Vector2(W, H)
	_panel.add_child(shade)
	var box := VBoxContainer.new()
	box.position = Vector2(40, 20)
	box.size = Vector2(W - 80, H - 40)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	_panel_title = _make_label(32, HORIZONTAL_ALIGNMENT_CENTER)
	_panel_title.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	box.add_child(_panel_title)
	_panel_body = _make_label(16, HORIZONTAL_ALIGNMENT_CENTER)
	_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_body.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	box.add_child(_panel_body)
	_menu = VBoxContainer.new()
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_menu)


func _make_label(size: int, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _show_panel(title: String, body: String, options: Array) -> void:
	_panel_title.text = title
	_panel_body.text = body
	_panel_body.visible = body != ""
	for c in _menu.get_children():
		c.queue_free()
	var first: Button = null
	for opt in options:
		var b := Button.new()
		b.text = opt[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", Color(0.6, 0.62, 0.7))
		b.add_theme_color_override("font_hover_color", Color(1, 0.85, 0.3))
		b.add_theme_color_override("font_focus_color", Color(1, 0.85, 0.3))
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", Color.BLACK)
		b.add_theme_constant_override("outline_size", 4)
		for s in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var cb: Callable = opt[1]
		b.pressed.connect(func():
			Sfx.play("select")
			cb.call_deferred())
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func(): Sfx.play("blip", 1.5))
		_menu.add_child(b)
		if first == null:
			first = b
	_panel.show()
	if first:
		first.call_deferred("grab_focus")


func _update_hud() -> void:
	var playing := state == State.PLAY or state == State.PAUSED
	_hud_left.visible = playing
	_hud_right.visible = playing
	if not playing:
		return
	var left := ""
	if show_score:
		left = "SCORE %d" % score
	if show_lives:
		left += "   LIVES %d" % lives
	_hud_left.text = left
	_hud_right.text = hud_text()


func _clear_world() -> void:
	for c in world.get_children():
		world.remove_child(c)
		c.queue_free()


func _quit() -> void:
	get_tree().quit()


func _load_high() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK and cfg.has_section_key("scores", "high"):
		high_score = cfg.get_value("scores", "high")
		_has_high = true


func _save_high() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "high", high_score)
	cfg.save("user://save.cfg")
