extends Node2D
## Retro Arcade launcher: pick any of the twenty games and it starts in its own window.
## Mouse, keyboard or controller. Games are found relative to this folder:
## the Retro Arcade games beside it, Rustwake beside the RetroArcade folder.

const W := 640
const H := 360
const COLS := 4
const CELL := Vector2(100, 64)
const GRID := Vector2(14, 34)
const PANEL_X := 424.0

## [folder, display name, genre, blurb]
const GAMES := [
	["../Rustwake", "RUSTWAKE", "Side-scrolling shooter", "Fight through three levels of drones and gunships, upgrade your ship, and bring down the War Engine."],
	["Hopscale", "HOPSCALE", "Platformer", "Run, jump and stomp across four stages to reach the flag."],
	["Cryptdelver", "CRYPTDELVER", "Dungeon crawler", "Clear rooms, find the stairs and slay the demon lord on floor 3."],
	["Gemfall", "GEMFALL", "Match-three puzzle", "Swap gems into lines and reach each goal before your moves run out."],
	["TurboDust", "TURBO DUST", "Top-down racer", "Three laps against three rivals. Stay off the grass."],
	["OrbitSmash", "ORBIT SMASH", "Brick breaker", "Clear five sectors of bricks; catch capsules for power-ups."],
	["StarfieldSiege", "STARFIELD SIEGE", "Fixed shooter", "Hold off endless alien waves behind crumbling bunkers."],
	["BastionPath", "BASTION PATH", "Tower defence", "Build and upgrade towers to survive fifteen waves."],
	["SerpentGarden", "SERPENT GARDEN", "Snake", "Eat apples, grow long, and don't bite your own tail."],
	["RockDrift", "ROCK DRIFT", "Asteroid shooter", "Shatter drifting rocks in a wrap-around field; dodge saucers."],
	["NeonPit", "NEON PIT", "Twin-stick shooter", "Survive the swarm. Quick kills raise your multiplier."],
	["IronFists", "IRON FISTS", "Fighting", "Beat three rivals, best of three rounds each."],
	["RooftopDash", "ROOFTOP DASH", "Endless runner", "Jump, double-jump and slide across the city rooftops."],
	["SapperField", "SAPPER FIELD", "Mine sweeper", "Uncover every safe square in three minefields."],
	["EmberQuest", "EMBER QUEST", "Turn-based RPG", "Lead three heroes through five battles to the red dragon."],
	["CrateKeeper", "CRATE KEEPER", "Crate pushing puzzle", "Push every crate onto a target in ten warehouses."],
	["HopAcross", "HOP ACROSS", "Crossing", "Cross the road and the river to fill five lily-pad homes."],
	["GlowMaze", "GLOW MAZE", "Maze chase", "Eat every glow-dot while four lantern spirits hunt you."],
	["PixelPutt", "PIXEL PUTT", "Mini golf", "Nine holes. Fewest strokes wins."],
	["BeatLanes", "BEAT LANES", "Rhythm", "Hit the arrows on the beat through three songs."],
]

var index := 0
var cells: Array[Sprite2D] = []
var frame: Line2D
var preview: Sprite2D
var name_label: Label
var genre_label: Label
var blurb_label: Label
var status_label: Label
var cooldown := 0.0
## The game we started and are waiting on, or -1.
var child_pid := -1
var playing: ColorRect
var playing_label: Label


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.05, 0.05, 0.1))
	_label("RETRO ARCADE", Vector2(GRID.x, 6), 16, Color(1, 0.85, 0.3))
	_label("%d GAMES" % GAMES.size(), Vector2(GRID.x + 200, 6), 16, Color(0.6, 0.62, 0.75))
	for i in GAMES.size():
		var s := Sprite2D.new()
		s.texture = load("res://assets/thumbs/%s_small.png" % _key(i))
		s.centered = false
		s.position = _cell_pos(i)
		add_child(s)
		cells.append(s)
	frame = Line2D.new()
	for p in [Vector2(-2, -2), Vector2(98, -2), Vector2(98, 56), Vector2(-2, 56)]:
		frame.add_point(p)
	frame.closed = true
	frame.width = 2.0
	frame.default_color = Color(1, 0.85, 0.3)
	add_child(frame)
	# right panel
	var back := ColorRect.new()
	back.position = Vector2(PANEL_X - 6, 30)
	back.size = Vector2(W - PANEL_X, 324)
	back.color = Color(0, 0, 0, 0.35)
	add_child(back)
	preview = Sprite2D.new()
	preview.centered = false
	preview.position = Vector2(PANEL_X, 36)
	add_child(preview)
	name_label = _label("", Vector2(PANEL_X, 160), 16, Color(1, 0.85, 0.3))
	genre_label = _label("", Vector2(PANEL_X, 180), 16, Color(0.55, 0.85, 1))
	blurb_label = _label("", Vector2(PANEL_X, 204), 16, Color(0.85, 0.88, 0.95))
	blurb_label.size = Vector2(208, 90)
	blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("PLAY  CLICK / SPACE / A", Vector2(PANEL_X, 300), 16, Color(0.6, 0.62, 0.7))
	_label("QUIT  ESC / B", Vector2(PANEL_X, 318), 16, Color(0.6, 0.62, 0.7))
	status_label = _label("", Vector2(PANEL_X, 336), 16, Color(0.5, 1, 0.6))
	# shown over everything while a launched game is running
	playing = ColorRect.new()
	playing.size = Vector2(W, H)
	playing.color = Color(0, 0, 0, 0.8)
	add_child(playing)
	playing_label = _label("", Vector2(0, H / 2 - 30), 16, Color(1, 0.85, 0.3))
	playing_label.reparent(playing)
	playing_label.size = Vector2(W, 60)
	playing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	playing.hide()
	_select(0, false)
	Sfx.music(2026, 112.0, false, 4)
	# test hook: `-- autolaunch=N` starts game N at once
	for a in OS.get_cmdline_user_args():
		if a.begins_with("autolaunch="):
			_select(clampi(int(a.substr(11)), 0, GAMES.size() - 1), false)
			_launch.call_deferred(index)


func _key(i: int) -> String:
	return String(GAMES[i][0]).get_file()


func _cell_pos(i: int) -> Vector2:
	return GRID + Vector2(i % COLS, i / COLS) * CELL


func _label(text: String, pos: Vector2, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _select(i: int, sound := true) -> void:
	if sound and i != index:
		Sfx.play("blip", 1.4)
	index = i
	frame.position = _cell_pos(i)
	for c in cells.size():
		cells[c].modulate = Color.WHITE if c == i else Color(0.55, 0.55, 0.65)
	var g: Array = GAMES[i]
	preview.texture = load("res://assets/thumbs/%s.png" % _key(i))
	name_label.text = g[1]
	genre_label.text = g[2]
	blurb_label.text = g[3]


func _process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	# While a game we started is open, ignore all input: a controller reaches every
	# Godot window, focused or not, so A would otherwise launch another copy.
	if child_pid > 0:
		if OS.is_process_running(child_pid):
			return
		_game_closed()
		return
	var d := Pad.step()
	if d != Vector2i.ZERO:
		var col := posmod(index % COLS + d.x, COLS)
		var row := posmod(index / COLS + d.y, (GAMES.size() + COLS - 1) / COLS)
		_select(mini(row * COLS + col, GAMES.size() - 1))
	var m := get_global_mouse_position()
	var hovered := -1
	for i in GAMES.size():
		if Rect2(_cell_pos(i), Vector2(96, 54)).has_point(m):
			hovered = i
	if Pad.using_mouse and hovered >= 0 and hovered != index:
		_select(hovered)
	var on_preview := Rect2(preview.position, Vector2(208, 117)).has_point(m)
	if Pad.pressed("a") or (Pad.pressed("click") and (hovered >= 0 or on_preview)):
		_launch(index)
	elif Pad.pressed("pause") or Pad.pressed("b"):
		get_tree().quit()
	frame.default_color = Color(1, 0.85, 0.3) if int(Time.get_ticks_msec() / 400) % 2 == 0 else Color(1, 1, 1)


func _launch(i: int) -> void:
	if cooldown > 0.0:
		return
	cooldown = 1.5
	var exe := OS.get_executable_path()
	var args: PackedStringArray = []
	var dir := ""
	if OS.has_feature("template"):
		# exported: each game is <Key>.exe beside the launcher
		dir = exe.get_base_dir().path_join(_key(i) + ".exe")
		exe = dir
	else:
		# in the editor: run the game's project with this same Godot
		dir = ProjectSettings.globalize_path("res://").path_join("..").path_join(GAMES[i][0]).simplify_path()
		args = ["--path", dir]
		dir = dir.path_join("project.godot")
	if not FileAccess.file_exists(dir):
		Sfx.play("back")
		status_label.text = "NOT FOUND"
		status_label.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
		push_warning("Game not found: " + dir)
		return
	var pid := OS.create_process(exe, args)
	if pid <= 0:
		Sfx.play("back")
		status_label.text = "COULD NOT START"
		status_label.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
		return
	Sfx.play("select")
	status_label.text = ""
	print("LAUNCHED ", GAMES[i][1], " pid=", pid, " from ", dir)
	child_pid = pid
	playing_label.text = "PLAYING %s\n\nCLOSE THE GAME TO COME BACK HERE" % GAMES[i][1]
	playing.show()
	Sfx.pause_music(true)
	# step out of the way; we come back when the game closes
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)


func _game_closed() -> void:
	child_pid = -1
	playing.hide()
	Sfx.pause_music(false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_move_to_foreground()
	# a button still held from quitting the game shouldn't launch something at once
	cooldown = 0.6
	print("GAME CLOSED")
