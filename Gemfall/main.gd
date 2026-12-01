extends RetroGame
## Gemfall: swap neighbouring gems to make lines of three or more. Each level gives a
## goal score and a number of moves; cascades multiply the points.

const N := 8
const CS := 38
const KINDS := ["red", "blue", "green", "yellow", "purple", "white"]
const COLORS := [Color(1, 0.3, 0.3), Color(0.3, 0.6, 1), Color(0.3, 1, 0.5), Color(1, 0.9, 0.3), Color(0.8, 0.4, 1), Color(0.95, 0.95, 1)]

var origin := Vector2(W / 2 - N * CS / 2, H / 2 - N * CS / 2 + 8)
var board: Array = []  # board[x][y] -> int kind
var nodes: Array = []  # nodes[x][y] -> Sprite2D
var textures: Array[Texture2D] = []
var cursor := Vector2i(3, 3)
var selected := Vector2i(-1, -1)
var busy := false
var level := 1
var moves := 0
var goal := 0
var cursor_box: Line2D
var select_box: Line2D
var drag_from := Vector2i(-1, -1)


func _setup() -> void:
	game_title = "GEMFALL"
	tagline = "Swap gems to line up three or more. Reach the goal before your moves run out."
	controls = [
		"MOUSE  CLICK A GEM, THEN A NEIGHBOUR",
		"KEYS / PAD  MOVE, SPACE / A TO PICK UP,",
		"THEN PUSH A DIRECTION TO SWAP",
		"CANCEL  X / B      PAUSE  ESC / START",
	]
	music_seed = 31
	music_bpm = 112.0
	show_lives = false


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50


func hud_text() -> String:
	return "LEVEL %d   GOAL %d   MOVES %d" % [level, goal, moves]


func _game_start() -> void:
	textures.clear()
	for k in KINDS:
		textures.append(load("res://assets/gem_%s.png" % k))
	level = 1
	_start_level()


func _start_level() -> void:
	_clear_world()
	busy = false
	selected = Vector2i(-1, -1)
	moves = 20
	goal = score + 2000 + (level - 1) * 600
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	Fx.rect(world, Rect2(origin - Vector2(6, 6), Vector2(N * CS + 12, N * CS + 12)), Color(0, 0, 0, 0.55), -10)
	for x in N:
		for y in N:
			if (x + y) % 2 == 0:
				Fx.rect(world, Rect2(origin + Vector2(x, y) * CS, Vector2(CS, CS)), Color(1, 1, 1, 0.05), -9)
	var kinds := mini(4 + level, KINDS.size())
	board = []
	nodes = []
	for x in N:
		board.append([])
		nodes.append([])
		for y in N:
			var k := randi() % kinds
			while (x >= 2 and board[x - 1][y] == k and board[x - 2][y] == k) or (y >= 2 and board[x][y - 1] == k and board[x][y - 2] == k):
				k = randi() % kinds
			board[x].append(k)
			nodes[x].append(_make_gem(k, Vector2i(x, y)))
	cursor_box = _box(Color(1, 1, 1, 0.9))
	select_box = _box(Color(1, 0.85, 0.2))
	select_box.hide()
	banner("LEVEL %d" % level)


func _box(color: Color) -> Line2D:
	var l := Line2D.new()
	l.width = 2.0
	l.default_color = color
	l.closed = true
	for p in [Vector2(1, 1), Vector2(CS - 1, 1), Vector2(CS - 1, CS - 1), Vector2(1, CS - 1)]:
		l.add_point(p)
	l.z_index = 20
	world.add_child(l)
	return l


func _make_gem(k: int, c: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = textures[k]
	var sz := s.texture.get_size()
	s.scale = Vector2.ONE * (30.0 / maxf(sz.x, sz.y))
	s.position = _cell_pos(c)
	world.add_child(s)
	return s


func _cell_pos(c: Vector2i) -> Vector2:
	return origin + Vector2(c) * CS + Vector2(CS, CS) / 2


func _cell_at(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - origin) / CS).floor())
	if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
		return Vector2i(-1, -1)
	return c


# --- Input -----------------------------------------------------------------------------

func _game_update(_delta: float) -> void:
	var mouse_cell := _cell_at(get_global_mouse_position())
	if Pad.using_mouse and mouse_cell.x >= 0:
		cursor = mouse_cell
	if not busy:
		if Pad.pressed("click") and mouse_cell.x >= 0:
			drag_from = mouse_cell
			_pick(mouse_cell)
		elif Input.is_action_pressed("click") and drag_from.x >= 0 and mouse_cell.x >= 0 and mouse_cell != drag_from:
			if _adjacent(drag_from, mouse_cell) and selected == drag_from:
				_try_swap(drag_from, mouse_cell)
			drag_from = Vector2i(-1, -1)
		if not Input.is_action_pressed("click"):
			drag_from = Vector2i(-1, -1)
		var d := Pad.step()
		if d != Vector2i.ZERO:
			if selected.x >= 0:
				var to := selected + d
				if to.x >= 0 and to.y >= 0 and to.x < N and to.y < N:
					_try_swap(selected, to)
			else:
				cursor = Vector2i(clampi(cursor.x + d.x, 0, N - 1), clampi(cursor.y + d.y, 0, N - 1))
				Sfx.play("blip", 0.8)
		if Pad.pressed("a"):
			_pick(cursor)
		if Pad.pressed("b") or Pad.pressed("rclick"):
			selected = Vector2i(-1, -1)
	cursor_box.position = origin + Vector2(cursor) * CS
	select_box.visible = selected.x >= 0
	if selected.x >= 0:
		select_box.position = origin + Vector2(selected) * CS
		var n: Sprite2D = nodes[selected.x][selected.y]
		n.rotation = sin(Time.get_ticks_msec() / 80.0) * 0.15


func _pick(c: Vector2i) -> void:
	if selected.x >= 0 and _adjacent(selected, c):
		_try_swap(selected, c)
		return
	if selected == c:
		selected = Vector2i(-1, -1)
		return
	_unwobble()
	selected = c
	Sfx.play("select")


func _unwobble() -> void:
	if selected.x >= 0:
		nodes[selected.x][selected.y].rotation = 0.0


func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


# --- Board logic -----------------------------------------------------------------------

func _try_swap(a: Vector2i, b: Vector2i) -> void:
	_unwobble()
	selected = Vector2i(-1, -1)
	cursor = b
	busy = true
	var r := run
	_swap(a, b)
	await _animate_to_cells(0.15)
	if r != run:
		return
	if _find_matches().is_empty():
		Sfx.play("back")
		_swap(a, b)
		await _animate_to_cells(0.15)
		busy = false
		return
	moves -= 1
	await _resolve()
	if r != run:
		return
	if score >= goal:
		add_score(moves * 100)
		banner("LEVEL CLEAR!  +%d" % (moves * 100))
		Sfx.play("win")
		await get_tree().create_timer(1.5, false).timeout
		if r != run:
			return
		level += 1
		_start_level()
	elif moves <= 0:
		end_game(false, "Reached level %d." % level)
	else:
		busy = false


func _swap(a: Vector2i, b: Vector2i) -> void:
	var k: int = board[a.x][a.y]
	board[a.x][a.y] = board[b.x][b.y]
	board[b.x][b.y] = k
	var n: Sprite2D = nodes[a.x][a.y]
	nodes[a.x][a.y] = nodes[b.x][b.y]
	nodes[b.x][b.y] = n


func _animate_to_cells(time: float) -> void:
	var t := create_tween().set_parallel()
	t.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	var any := false
	for x in N:
		for y in N:
			var n: Sprite2D = nodes[x][y]
			if n and n.position != _cell_pos(Vector2i(x, y)):
				t.tween_property(n, "position", _cell_pos(Vector2i(x, y)), time).set_trans(Tween.TRANS_QUAD)
				any = true
	if not any:
		t.tween_interval(0.01)
	await t.finished


func _find_matches() -> Dictionary:
	var found := {}
	for y in N:
		var x := 0
		while x < N:
			var e := x
			while e + 1 < N and board[e + 1][y] == board[x][y] and board[x][y] >= 0:
				e += 1
			if e - x >= 2:
				for i in range(x, e + 1):
					found[Vector2i(i, y)] = true
			x = e + 1
	for x in N:
		var y := 0
		while y < N:
			var e := y
			while e + 1 < N and board[x][e + 1] == board[x][y] and board[x][y] >= 0:
				e += 1
			if e - y >= 2:
				for i in range(y, e + 1):
					found[Vector2i(x, i)] = true
			y = e + 1
	return found


func _resolve() -> void:
	var r := run
	var combo := 1
	var kinds := mini(4 + level, KINDS.size())
	while true:
		var m := _find_matches()
		if m.is_empty():
			break
		var pts := m.size() * 50 * combo + (150 if m.size() >= 4 else 0)
		var center := Vector2.ZERO
		for c in m:
			var n: Sprite2D = nodes[c.x][c.y]
			center += n.position
			Fx.burst(world, n.position, COLORS[board[c.x][c.y]], 6, 90.0, 0.4)
			var t := n.create_tween()
			t.tween_property(n, "scale", Vector2.ZERO, 0.15)
			t.tween_callback(n.queue_free)
			nodes[c.x][c.y] = null
			board[c.x][c.y] = -1
		add_score(pts, center / m.size())
		if combo > 1:
			Fx.popup(world, center / m.size() + Vector2(0, -18), "COMBO x%d" % combo, Color(1, 0.6, 1))
		Sfx.play("coin", 0.8 + combo * 0.15)
		shake(1.0 + combo)
		await get_tree().create_timer(0.17, false).timeout
		if r != run:
			return
		# gravity and refill
		for x in N:
			var write := N - 1
			for y in range(N - 1, -1, -1):
				if board[x][y] >= 0:
					board[x][write] = board[x][y]
					nodes[x][write] = nodes[x][y]
					if write != y:
						board[x][y] = -1
						nodes[x][y] = null
					write -= 1
			var spawn := 0
			for y in range(write, -1, -1):
				spawn += 1
				var k := randi() % kinds
				board[x][y] = k
				var n := _make_gem(k, Vector2i(x, y))
				n.position.y = origin.y - spawn * CS
				nodes[x][y] = n
		await _animate_to_cells(0.22)
		if r != run:
			return
		combo += 1
	if not _has_move():
		banner("SHUFFLE")
		_shuffle()
		await _animate_to_cells(0.3)


func _has_move() -> bool:
	for x in N:
		for y in N:
			for d in [Vector2i.RIGHT, Vector2i.DOWN]:
				var b: Vector2i = Vector2i(x, y) + d
				if b.x >= N or b.y >= N:
					continue
				_swap(Vector2i(x, y), b)
				var ok := not _find_matches().is_empty()
				_swap(Vector2i(x, y), b)
				if ok:
					return true
	return false


func _shuffle() -> void:
	var tries := 0
	while tries < 50:
		tries += 1
		var cells: Array = []
		for x in N:
			for y in N:
				cells.append([board[x][y], nodes[x][y]])
		cells.shuffle()
		var i := 0
		for x in N:
			for y in N:
				board[x][y] = cells[i][0]
				nodes[x][y] = cells[i][1]
				i += 1
		if _find_matches().is_empty() and _has_move():
			return
