extends RetroGame
## Hopscale: a side-scrolling platformer. Run and jump through four generated stages,
## stomp slimes and bats, grab gems and reach the flag.

const T := 32
const ROWS := 12
const LEVELS := 4
const GRAVITY := 1000.0
const JUMP := 420.0
const WALK := 150.0
const RUN := 230.0
const COYOTE := 0.1
const BUFFER := 0.12
const PW := 18.0
const PH := 28.0

enum Cell { EMPTY, GROUND, BRICK }

var level := 1
var cols := 0
var grid: Array = []  # grid[x][y] = Cell
var spikes := {}  # Vector2i -> Sprite2D
var gems: Array = []  # {node}
var enemies: Array = []  # {node, kind, vel, base_y, t, alive}
var flag_pos := Vector2.ZERO
var start_pos := Vector2.ZERO

var player: Sprite2D
var bg: Sprite2D
var tex_stand: Texture2D
var tex_jump: Texture2D
var pos := Vector2.ZERO  # player centre
var vel := Vector2.ZERO
var on_floor := false
var coyote := 0.0
var buffer := 0.0
var invuln := 0.0
var facing := 1.0
var time_left := 0.0
var finishing := false


func _setup() -> void:
	game_title = "HOPSCALE"
	tagline = "Run, jump and stomp across four stages. Reach the flag!"
	controls = [
		"MOVE  A D / ARROWS / LEFT STICK",
		"JUMP  SPACE / W / CLICK / A",
		"RUN  HOLD SHIFT / B",
		"PAUSE  ESC / START",
	]
	music_seed = 11
	music_bpm = 140.0


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50


func _game_start() -> void:
	tex_stand = load("res://assets/player.png")
	tex_jump = load("res://assets/player_jump.png")
	level = 1
	_build_level()


func hud_text() -> String:
	return "STAGE %d/%d   TIME %d" % [level, LEVELS, ceili(time_left)]


# --- Level building --------------------------------------------------------------------

func _build_level() -> void:
	_clear_world()
	spikes.clear()
	gems.clear()
	enemies.clear()
	finishing = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 4000 + level * 97
	cols = 70 + level * 25
	grid = []
	for x in cols:
		var c := []
		c.resize(ROWS)
		c.fill(Cell.EMPTY)
		grid.append(c)
	var gem_cells: Array[Vector2i] = []
	var spike_cells: Array[Vector2i] = []
	var foes: Array = []  # [kind, cell]
	var h := 10  # row of the ground's top
	var x := 0
	_fill_ground(0, 8, h)
	start_pos = Vector2(2 * T + T / 2, h * T - PH / 2)
	x = 8
	while x < cols - 12:
		var kind := rng.randi_range(0, 6)
		match kind:
			0, 1:  # flat stretch, maybe a slime and gems
				var n := rng.randi_range(4, 8)
				_fill_ground(x, n, h)
				if rng.randf() < 0.4 + level * 0.12:
					foes.append(["slime", Vector2i(x + n / 2, h - 1)])
				if rng.randf() < 0.6:
					for i in range(1, n - 1, 2):
						gem_cells.append(Vector2i(x + i, h - 2))
				x += n
			2:  # gap with gems in an arc
				var g := rng.randi_range(2, 3 if level < 4 else 4)
				for i in g:
					gem_cells.append(Vector2i(x + i, h - 3 - (1 if i > 0 and i < g - 1 else 0)))
				x += g
				_fill_ground(x, 3, h)
				x += 3
			3:  # step up or down
				var nh := clampi(h + (rng.randi_range(-2, 2) if h < 10 else -rng.randi_range(1, 2)), 6, 10)
				if nh == h:
					nh = h - 1
				h = nh
				var n := rng.randi_range(4, 6)
				_fill_ground(x, n, h)
				x += n
			4:  # spikes
				_fill_ground(x, 7, h)
				var n := rng.randi_range(1, mini(1 + level, 3))
				for i in n:
					spike_cells.append(Vector2i(x + 3 + i, h - 1))
				gem_cells.append(Vector2i(x + 3, h - 4))
				x += 7
			5:  # floating bricks over a wide gap
				var g := rng.randi_range(5, 7)
				var py := h - 2
				for i in range(1, g - 1):
					grid[x + i][py] = Cell.BRICK
					if i % 2 == 0:
						gem_cells.append(Vector2i(x + i, py - 1))
				x += g
				_fill_ground(x, 3, h)
				x += 3
			6:  # bats over flat ground
				var n := rng.randi_range(6, 9)
				_fill_ground(x, n, h)
				foes.append(["bat", Vector2i(x + n / 2, h - 3)])
				if level >= 3:
					foes.append(["slime", Vector2i(x + 1, h - 1)])
				x += n
	_fill_ground(x, cols - x, h)
	flag_pos = Vector2((cols - 5) * T + T / 2, h * T)

	# Background
	var layer := CanvasLayer.new()
	layer.layer = -1
	world.add_child(layer)
	bg = Sprite2D.new()
	bg.texture = load("res://assets/bg.png")
	bg.centered = false
	bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	bg.region_enabled = true
	bg.region_rect = Rect2(0, 0, W, H)
	layer.add_child(bg)

	# Tiles
	var ground: Texture2D = load("res://assets/ground.png")
	var dirt: Texture2D = load("res://assets/dirt.png")
	var brick: Texture2D = load("res://assets/brick.png")
	for cx in cols:
		for cy in ROWS:
			var c: int = grid[cx][cy]
			if c == Cell.EMPTY:
				continue
			var s := Sprite2D.new()
			s.centered = false
			s.position = Vector2(cx * T, cy * T)
			if c == Cell.BRICK:
				s.texture = brick
			else:
				s.texture = ground if cy == 0 or grid[cx][cy - 1] == Cell.EMPTY else dirt
			s.scale = Vector2(T, T) / s.texture.get_size()
			world.add_child(s)
	for cell in spike_cells:
		var s := Fx.sprite(world, "res://assets/spikes.png", Vector2(cell) * T + Vector2(T / 2, T))
		s.scale = Vector2(T / s.texture.get_size().x, 1.4)
		s.offset.y = -s.texture.get_size().y / 2.0
		spikes[cell] = s
	for cell in gem_cells:
		if _solid_cell(cell.x, cell.y):
			continue
		var s := Fx.sprite(world, "res://assets/gem.png", Vector2(cell) * T + Vector2(T / 2, T / 2))
		gems.append({"node": s, "base": s.position.y})
	for f in foes:
		var path := "res://assets/%s.png" % f[0]
		var s := Fx.sprite(world, path, Vector2(f[1]) * T + Vector2(T / 2, T / 2 + 4))
		enemies.append({"node": s, "kind": f[0], "vel": -40.0 - level * 8.0, "base_y": s.position.y, "t": randf() * 6.0, "alive": true})
	var flag := Fx.sprite(world, "res://assets/flag.png", flag_pos)
	flag.offset = Vector2(0, -flag.texture.get_height() / 2.0)

	player = Sprite2D.new()
	player.texture = tex_stand
	player.z_index = 10
	world.add_child(player)
	pos = start_pos
	vel = Vector2.ZERO
	invuln = 1.0

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_right = cols * T
	camera.limit_top = 0
	camera.limit_bottom = ROWS * T
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	world.add_child(camera)
	camera.position = pos
	camera.make_current()
	camera.reset_smoothing()
	time_left = 120.0 + level * 30.0
	banner("STAGE %d" % level)


func _fill_ground(x: int, n: int, h: int) -> void:
	for i in n:
		if x + i >= cols:
			return
		for y in range(h, ROWS):
			grid[x + i][y] = Cell.GROUND


func _solid_cell(cx: int, cy: int) -> bool:
	if cx < 0 or cx >= cols:
		return true
	if cy < 0 or cy >= ROWS:
		return false
	return grid[cx][cy] != Cell.EMPTY


# --- Play ------------------------------------------------------------------------------

func _game_update(delta: float) -> void:
	if finishing:
		return
	time_left -= delta
	if time_left <= 0.0:
		_hurt(true)
		time_left = 60.0
	var dir := Pad.move().x
	if absf(dir) < 0.25:
		dir = 0.0
	var top := RUN if Pad.held("b") else WALK
	var target := signf(dir) * top if absf(dir) > 0.0 else 0.0
	var accel := 1400.0 if on_floor else 900.0
	vel.x = move_toward(vel.x, target, accel * delta)
	if dir != 0.0:
		facing = signf(dir)

	var jump_pressed := Pad.pressed("a") or Pad.pressed("up") or Input.is_action_just_pressed("click")
	var jump_held := Pad.held("a") or Pad.held("up") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	buffer = BUFFER if jump_pressed else buffer - delta
	coyote = COYOTE if on_floor else coyote - delta
	if buffer > 0.0 and coyote > 0.0:
		vel.y = -JUMP
		buffer = 0.0
		coyote = 0.0
		Sfx.play("jump")
	if not jump_held and vel.y < -JUMP * 0.45:
		vel.y = -JUMP * 0.45
	vel.y = minf(vel.y + GRAVITY * delta, 700.0)

	_move(delta)
	invuln = maxf(0.0, invuln - delta)

	# Pickups, hazards, enemies
	for g in gems.duplicate():
		var n: Sprite2D = g["node"]
		n.position.y = g["base"] + sin(Time.get_ticks_msec() / 200.0 + n.position.x) * 2.0
		if n.position.distance_to(pos) < 20.0:
			add_score(50, n.position)
			Sfx.play("coin")
			Fx.burst(world, n.position, Color(0.4, 0.8, 1.0), 8, 80.0)
			n.queue_free()
			gems.erase(g)
	var feet := Vector2i(floori(pos.x / T), floori((pos.y + PH / 2 - 4) / T))
	for dx in [-1, 0, 1]:
		var c := Vector2i(feet.x + dx, feet.y)
		if spikes.has(c) and absf(pos.x - (c.x * T + T / 2)) < 18.0:
			_hurt()
	for e in enemies:
		if not e["alive"]:
			continue
		_update_enemy(e, delta)
		var n: Sprite2D = e["node"]
		var d: Vector2 = n.position - pos
		if absf(d.x) < 20.0 and absf(d.y) < 22.0:
			if vel.y > 50.0 and d.y > 6.0:
				e["alive"] = false
				vel.y = -JUMP * 0.7
				add_score(100, n.position)
				Sfx.play("hit")
				Fx.burst(world, n.position, Color(0.5, 1.0, 0.4) if e["kind"] == "slime" else Color(0.7, 0.4, 1.0))
				var t := n.create_tween()
				t.tween_property(n, "scale", Vector2(1.4, 0.2), 0.12)
				t.tween_callback(n.queue_free)
			else:
				_hurt()
	if pos.y > ROWS * T + 40:
		_hurt(true)
	if pos.x > flag_pos.x - 10 and absf(pos.y - flag_pos.y) < 80:
		_finish_level()

	# Look
	player.position = pos.round()
	player.flip_h = facing < 0
	player.texture = tex_stand if on_floor else tex_jump
	var bob := sin(Time.get_ticks_msec() / 60.0) * 1.5 if on_floor and absf(vel.x) > 20.0 else 0.0
	player.offset.y = -absf(bob)
	player.visible = invuln <= 0.0 or int(invuln * 20) % 2 == 0
	camera.position = pos + Vector2(facing * 40.0, -20.0)
	bg.region_rect.position.x = camera.get_screen_center_position().x * 0.3


func _move(delta: float) -> void:
	var was_floor := on_floor
	pos.x += vel.x * delta
	if _hits():
		var step := signf(vel.x)
		while _hits():
			pos.x -= step
		vel.x = 0.0
	pos.y += vel.y * delta
	on_floor = false
	if _hits():
		var step := signf(vel.y)
		while _hits():
			pos.y -= step
		if vel.y > 0.0:
			on_floor = true
			if not was_floor:
				player.scale = Vector2(1.25, 0.8)
				player.create_tween().tween_property(player, "scale", Vector2.ONE, 0.12)
		vel.y = 0.0
	else:
		# standing still on ground: check one pixel below
		pos.y += 1.0
		on_floor = _hits()
		pos.y -= 1.0


func _hits() -> bool:
	var r := Rect2(pos - Vector2(PW, PH) / 2, Vector2(PW, PH))
	for cx in range(floori(r.position.x / T), floori((r.end.x - 0.01) / T) + 1):
		for cy in range(floori(r.position.y / T), floori((r.end.y - 0.01) / T) + 1):
			if _solid_cell(cx, cy):
				return true
	return false


func _update_enemy(e: Dictionary, delta: float) -> void:
	var n: Sprite2D = e["node"]
	e["t"] += delta
	if e["kind"] == "slime":
		var nx: float = n.position.x + e["vel"] * delta
		var ahead := floori((nx + signf(e["vel"]) * 12.0) / T)
		var row := floori(n.position.y / T)
		if _solid_cell(ahead, row) or not _solid_cell(ahead, row + 1):
			e["vel"] = -e["vel"]
		else:
			n.position.x = nx
		n.flip_h = e["vel"] > 0
		n.scale = Vector2(1.0 + sin(e["t"] * 8.0) * 0.08, 1.0 - sin(e["t"] * 8.0) * 0.08)
	else:
		n.position.x += e["vel"] * 0.8 * delta
		n.position.y = e["base_y"] + sin(e["t"] * 3.0) * 26.0
		if fmod(e["t"], 4.0) < delta:
			e["vel"] = -e["vel"]
		n.flip_h = e["vel"] > 0


func _hurt(fatal := false) -> void:
	if invuln > 0.0 and not fatal:
		return
	Fx.burst(world, pos, Color(1, 0.5, 0.2), 16)
	if not lose_life():
		return
	pos = start_pos
	vel = Vector2.ZERO
	invuln = 1.5
	camera.position = pos
	camera.reset_smoothing()


func _finish_level() -> void:
	finishing = true
	var bonus := ceili(time_left) * 10
	add_score(1000 + bonus, pos + Vector2(0, -30))
	Sfx.play("win")
	if level >= LEVELS:
		end_game(true, "All four stages cleared!")
		return
	banner("STAGE CLEAR!  +%d" % (1000 + bonus))
	var r := run
	await get_tree().create_timer(1.6, false).timeout
	if state != State.PLAY or r != run:
		return
	level += 1
	_build_level()
