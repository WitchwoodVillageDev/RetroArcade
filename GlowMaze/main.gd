extends RetroGame
## Glow Maze: eat every glow-dot in the maze while four lantern spirits hunt you.
## Power orbs turn the tables for a few seconds.

const C := 16
const MW := 31
const MH := 21
const SPIRITS := ["red", "pink", "cyan", "orange"]

var origin := Vector2((W - MW * C) / 2, 24)
var walls := {}
var dots := {}  # Vector2i -> node
var orbs := {}
var hero: Dictionary
var ghosts: Array = []
var level := 1
var fright := 0.0
var eat_chain := 0
var mode_t := 0.0
var scatter := false
var fruit: Sprite2D
var fruit_t := 0.0
var eaten := 0
var dying := 0.0
var want := Vector2i.LEFT
var start_cell := Vector2i(15, 15)
var home_cell := Vector2i(15, 9)
var scared_tex: Texture2D


func _setup() -> void:
	game_title = "GLOW MAZE"
	tagline = "Eat every glow-dot. Grab a power orb to chase the spirits back."
	controls = [
		"MOVE  WASD / ARROWS / LEFT STICK",
		"MOUSE  HOLD TO STEER TOWARD POINTER",
		"PAUSE  ESC / START",
	]
	music_seed = 188
	music_bpm = 142.0


func _title_backdrop() -> void:
	for i in 5:
		var tex := "res://assets/hero.png" if i == 0 else "res://assets/spirit_%s.png" % SPIRITS[i - 1]
		var s := Fx.sprite(world, tex, Vector2(200 + i * 60, 320))
		s.scale = Vector2(1.5, 1.5)


func hud_text() -> String:
	return "LEVEL %d" % level


func _game_start() -> void:
	scared_tex = load("res://assets/scared.png")
	level = 1
	_build_level()


# --- Maze ------------------------------------------------------------------------------

func _gen_maze() -> void:
	walls.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5000 + level
	for x in MW:
		for y in MH:
			walls[Vector2i(x, y)] = true
	# perfect maze on the left half's odd cells, then mirrored
	var half := (MW + 1) / 2  # 16 columns, x 0..15
	var start := Vector2i(1, 1)
	var stack: Array[Vector2i] = [start]
	walls.erase(start)
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var opts: Array[Vector2i] = []
		for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			var n: Vector2i = c + d
			if n.x >= 1 and n.x <= half - 1 and n.y >= 1 and n.y <= MH - 2 and walls.has(n):
				opts.append(n)
		if opts.is_empty():
			stack.pop_back()
			continue
		var n: Vector2i = opts[rng.randi() % opts.size()]
		walls.erase(n)
		walls.erase((c + n) / 2)
		stack.append(n)
	# braid: open extra walls so there are loops and no dead ends
	for x in range(1, half):
		for y in range(1, MH - 1):
			var c := Vector2i(x, y)
			if walls.has(c):
				continue
			var exits := 0
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if not walls.has(c + d):
					exits += 1
			if exits <= 1 or rng.randf() < 0.12:
				var dirs: Array = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
				dirs.shuffle()
				for d in dirs:
					var w: Vector2i = c + d
					if walls.has(w) and w.x >= 1 and w.x <= half - 1 and w.y >= 1 and w.y <= MH - 2:
						walls.erase(w)
						break
	# centre column joins the halves
	for y in range(1, MH - 1):
		if not walls.has(Vector2i(half - 2, y)) and rng.randf() < 0.5:
			walls.erase(Vector2i(half - 1, y))
	# mirror
	for x in range(half, MW):
		for y in MH:
			var m := Vector2i(MW - 1 - x, y)
			if walls.has(m):
				walls[Vector2i(x, y)] = true
			else:
				walls.erase(Vector2i(x, y))
	# spirit room in the middle and a clear start row
	for x in range(12, 19):
		for y in range(8, 11):
			walls.erase(Vector2i(x, y))
	for x in range(11, 20):
		walls.erase(Vector2i(x, 15))
	for y in range(10, 16):
		walls.erase(Vector2i(15, y))
	# keep the border solid
	for x in MW:
		walls[Vector2i(x, 0)] = true
		walls[Vector2i(x, MH - 1)] = true
	for y in MH:
		walls[Vector2i(0, y)] = true
		walls[Vector2i(MW - 1, y)] = true
	# wall up anything the start can't reach, so every dot can be eaten
	var seen := {start_cell: true}
	var q: Array[Vector2i] = [start_cell]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if not walls.has(n) and not seen.has(n):
				seen[n] = true
				q.append(n)
	for x in MW:
		for y in MH:
			if not seen.has(Vector2i(x, y)):
				walls[Vector2i(x, y)] = true


func _build_level() -> void:
	_clear_world()
	_gen_maze()
	dots.clear()
	orbs.clear()
	eaten = 0
	fright = 0.0
	fruit = null
	# neon outlines along wall edges
	var hue := fmod(0.55 + level * 0.13, 1.0)
	var col := Color.from_hsv(hue, 0.8, 1.0)
	for c in walls:
		Fx.rect(world, Rect2(origin + Vector2(c) * C, Vector2(C, C)), Color.from_hsv(hue, 0.7, 0.15), -20)
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if walls.has(n) or n.x < 0 or n.y < 0 or n.x >= MW or n.y >= MH:
				continue
			var p := origin + Vector2(c) * C
			var a := Vector2.ZERO
			var b := Vector2.ZERO
			match d:
				Vector2i.UP: a = p; b = p + Vector2(C, 0)
				Vector2i.DOWN: a = p + Vector2(0, C - 1); b = p + Vector2(C, C - 1)
				Vector2i.LEFT: a = p; b = p + Vector2(0, C)
				Vector2i.RIGHT: a = p + Vector2(C - 1, 0); b = p + Vector2(C - 1, C)
			var l := Line2D.new()
			l.points = PackedVector2Array([a, b])
			l.width = 2.0
			l.default_color = col
			l.z_index = -15
			world.add_child(l)
	# dots and orbs
	var orb_cells := [Vector2i(1, 1), Vector2i(MW - 2, 1), Vector2i(1, MH - 2), Vector2i(MW - 2, MH - 2)]
	for x in MW:
		for y in MH:
			var c := Vector2i(x, y)
			if walls.has(c) or (x >= 12 and x <= 18 and y >= 8 and y <= 10) or c == start_cell:
				continue
			if orb_cells.has(c):
				var o := Fx.sprite(world, "res://assets/orb.png", _pos(c))
				o.scale = Vector2.ONE * (12.0 / o.texture.get_width())
				orbs[c] = o
			else:
				dots[c] = Fx.rect(world, Rect2(_pos(c) - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 0.95, 0.7), -5)
	hero = _actor("res://assets/hero.png", start_cell, 92.0 + level * 4.0)
	hero["dir"] = Vector2i.LEFT
	want = Vector2i.LEFT
	ghosts.clear()
	for i in 4:
		var g := _actor("res://assets/spirit_%s.png" % SPIRITS[i], home_cell + Vector2i(i - 2 + (1 if i >= 2 else 0), 0), 80.0 + level * 5.0)
		g["kind"] = SPIRITS[i]
		g["tex"] = g["node"].texture
		g["release"] = i * 3.0
		g["eaten"] = false
		g["dir"] = Vector2i.UP
		ghosts.append(g)
	mode_t = 0.0
	dying = 0.0
	banner("LEVEL %d" % level, 1.2)


func _actor(tex: String, c: Vector2i, speed: float) -> Dictionary:
	var s := Fx.sprite(world, tex, _pos(c))
	s.scale = Vector2.ONE * (15.0 / maxf(s.texture.get_width(), s.texture.get_height()))
	s.z_index = 10
	return {"node": s, "cell": c, "pos": _pos(c), "dir": Vector2i.ZERO, "speed": speed}


func _pos(c: Vector2i) -> Vector2:
	return origin + Vector2(c) * C + Vector2(C, C) / 2


func _open(c: Vector2i) -> bool:
	return not walls.has(c)


# --- Play ------------------------------------------------------------------------------

func _game_update(delta: float) -> void:
	if dying > 0.0:
		dying -= delta
		hero["node"].rotation += delta * 12.0
		hero["node"].scale *= 0.97
		if dying <= 0.0:
			if lives > 0:
				_reset_positions()
		return
	var d := Pad.step_once()
	var mv := Pad.move()
	if d == Vector2i.ZERO and mv.length() > 0.5:
		d = Vector2i(int(signf(mv.x)), 0) if absf(mv.x) > absf(mv.y) else Vector2i(0, int(signf(mv.y)))
	if d == Vector2i.ZERO and Input.is_action_pressed("click"):
		var to: Vector2 = get_global_mouse_position() - hero["pos"]
		if to.length() > 6.0:
			d = Vector2i(int(signf(to.x)), 0) if absf(to.x) > absf(to.y) else Vector2i(0, int(signf(to.y)))
	if d != Vector2i.ZERO:
		want = d
	# hero may reverse at once
	if want == -hero["dir"]:
		hero["dir"] = want
	_move(hero, delta, hero["speed"], func(a): return want if _open(a["cell"] + want) else (a["dir"] if _open(a["cell"] + a["dir"]) else Vector2i.ZERO))
	var hn: Sprite2D = hero["node"]
	if hero["dir"] != Vector2i.ZERO:
		hn.flip_h = hero["dir"].x < 0
	hn.scale = Vector2.ONE * (15.0 / maxf(hn.texture.get_width(), hn.texture.get_height())) * (1.0 + absf(sin(Time.get_ticks_msec() / 70.0)) * 0.12)
	var hc: Vector2i = hero["cell"]
	if dots.has(hc):
		dots[hc].queue_free()
		dots.erase(hc)
		eaten += 1
		add_score(10)
		if eaten % 2 == 0:
			Sfx.tone(660.0 if eaten % 4 == 0 else 520.0, 0.04, 0, 0.18)
		if eaten == 70 or eaten == 170:
			fruit = Fx.sprite(world, "res://assets/fruit.png", _pos(start_cell))
			fruit.scale = Vector2.ONE * (14.0 / fruit.texture.get_width())
			fruit_t = 9.0
	if orbs.has(hc):
		orbs[hc].queue_free()
		orbs.erase(hc)
		add_score(50)
		fright = maxf(3.0, 8.0 - level * 0.7)
		eat_chain = 0
		Sfx.play("power")
		for g in ghosts:
			if not g["eaten"]:
				g["dir"] = -g["dir"]
	if is_instance_valid(fruit):
		fruit_t -= delta
		if hc == start_cell:
			add_score(300 * level, fruit.position)
			Sfx.play("coin")
			fruit.queue_free()
		elif fruit_t <= 0.0:
			fruit.queue_free()
	if dots.is_empty() and orbs.is_empty():
		add_score(1000)
		Sfx.play("win")
		level += 1
		_build_level()
		return

	fright = maxf(0.0, fright - delta)
	mode_t += delta
	scatter = fmod(mode_t, 27.0) > 20.0
	for g in ghosts:
		_ghost(g, delta)
		var dist: float = g["pos"].distance_to(hero["pos"])
		if dist < 10.0:
			if g["eaten"]:
				continue
			if fright > 0.0:
				eat_chain += 1
				var pts := 100 * int(pow(2, eat_chain))
				add_score(pts, g["pos"])
				Sfx.play("hit", 1.3)
				g["eaten"] = true
			else:
				_caught()
				return


func _move(a: Dictionary, delta: float, speed: float, choose: Callable) -> void:
	var left := speed * delta
	while left > 0.0:
		var center := _pos(a["cell"])
		if a["pos"].distance_to(center) < 0.01:
			a["dir"] = choose.call(a)
			if a["dir"] == Vector2i.ZERO:
				break
			a["cell"] = a["cell"] + a["dir"]
		var target := _pos(a["cell"])
		var to: Vector2 = target - a["pos"]
		var step := minf(left, to.length())
		a["pos"] += to.normalized() * step if to.length() > 0.0 else Vector2.ZERO
		left -= step
		if step <= 0.0:
			break
	a["node"].position = a["pos"]


func _ghost(g: Dictionary, delta: float) -> void:
	var n: Sprite2D = g["node"]
	if g["release"] > 0.0:
		g["release"] -= delta
		n.position = g["pos"] + Vector2(0, sin(Time.get_ticks_msec() / 150.0) * 2.0)
		return
	var target := _ghost_target(g)
	var speed: float = g["speed"]
	if g["eaten"]:
		speed *= 2.2
	elif fright > 0.0:
		speed *= 0.55
	_move(g, delta, speed, func(a):
		var best := Vector2i.ZERO
		var bd := INF
		var dirs: Array = [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]
		if fright > 0.0 and not a["eaten"]:
			dirs.shuffle()
		for dd in dirs:
			if dd == -a["dir"] or not _open(a["cell"] + dd):
				continue
			var dist := Vector2(a["cell"] + dd).distance_to(Vector2(target))
			if fright > 0.0 and not a["eaten"]:
				return dd
			if dist < bd:
				bd = dist
				best = dd
		if best == Vector2i.ZERO and _open(a["cell"] - a["dir"]):
			best = -a["dir"]
		return best)
	if g["eaten"] and g["cell"] == home_cell:
		g["eaten"] = false
	var scared: bool = fright > 0.0 and not g["eaten"]
	n.texture = scared_tex if scared else g["tex"]
	n.modulate = Color(1, 1, 1, 0.35) if g["eaten"] else (Color.WHITE if fright > 2.0 or int(fright * 8) % 2 == 0 else Color(2, 2, 2))
	n.offset.y = sin(Time.get_ticks_msec() / 120.0) * 1.5


func _ghost_target(g: Dictionary) -> Vector2i:
	if g["eaten"]:
		return home_cell
	var hc: Vector2i = hero["cell"]
	if scatter:
		return {"red": Vector2i(MW, -2), "pink": Vector2i(0, -2), "cyan": Vector2i(MW, MH + 2), "orange": Vector2i(0, MH + 2)}[g["kind"]]
	match g["kind"]:
		"red": return hc
		"pink": return hc + hero["dir"] * 4
		"cyan": return hc + (hc - ghosts[0]["cell"])
		_: return hc if Vector2(g["cell"]).distance_to(Vector2(hc)) > 8.0 else Vector2i(0, MH + 2)


func _caught() -> void:
	Sfx.play("lose", 1.5)
	shake(5)
	dying = 1.2
	lives -= 1
	Pad.rumble(0.6, 0.6, 0.3)
	if lives <= 0:
		var r := run
		await get_tree().create_timer(1.2, false).timeout
		if r == run:
			end_game(false, "Caught on level %d." % level)


func _reset_positions() -> void:
	hero["cell"] = start_cell
	hero["pos"] = _pos(start_cell)
	hero["dir"] = Vector2i.LEFT
	hero["node"].rotation = 0.0
	want = Vector2i.LEFT
	fright = 0.0
	for i in ghosts.size():
		var g: Dictionary = ghosts[i]
		g["cell"] = home_cell + Vector2i(i - 2 + (1 if i >= 2 else 0), 0)
		g["pos"] = _pos(g["cell"])
		g["release"] = i * 2.0
		g["eaten"] = false
		g["dir"] = Vector2i.UP
		g["node"].position = g["pos"]
