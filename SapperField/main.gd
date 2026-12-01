extends RetroGame
## Sapper Field: clear three minefields. Numbers count the mines in the eight cells
## around them; flag the mines and uncover everything else.

const CS := 32
const FIELDS := [[12, 8, 14], [16, 9, 26], [18, 10, 38]]
const NUM_COLORS := [Color.WHITE, Color(0.3, 0.6, 1), Color(0.3, 0.85, 0.3), Color(1, 0.35, 0.35), Color(0.6, 0.3, 1), Color(0.8, 0.4, 0.1), Color(0.2, 0.8, 0.8), Color(0.1, 0.1, 0.1), Color(0.5, 0.5, 0.5)]

var field := 0
var gw := 0
var gh := 0
var mines_n := 0
var origin := Vector2.ZERO
var mines := {}
var opened := {}
var flags := {}
var cell_nodes := {}  # Vector2i -> Sprite2D (cover)
var flag_nodes := {}
var placed := false
var cursor := Vector2i.ZERO
var cursor_box: Line2D
var elapsed := 0.0
var tex_hidden: Texture2D
var tex_open: Texture2D
var busy := false


func _setup() -> void:
	game_title = "SAPPER FIELD"
	tagline = "Uncover every safe square in three minefields. Numbers count neighbouring mines."
	controls = [
		"MOUSE  LEFT UNCOVER, RIGHT FLAG",
		"KEYS / PAD  MOVE, SPACE / A UNCOVER,",
		"X / B FLAG",
		"UNCOVER A FINISHED NUMBER TO CLEAR AROUND IT",
	]
	music_seed = 144
	music_bpm = 100.0
	show_lives = false


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/hidden.png", Rect2(0, 0, W, H), -20)


func hud_text() -> String:
	return "FIELD %d/3   MINES %d   TIME %d" % [field + 1, mines_n - flags.size(), int(elapsed)]


func _game_start() -> void:
	tex_hidden = load("res://assets/hidden.png")
	tex_open = load("res://assets/open.png")
	field = 0
	_start_field()


func _start_field() -> void:
	_clear_world()
	busy = false
	gw = FIELDS[field][0]
	gh = FIELDS[field][1]
	mines_n = FIELDS[field][2]
	origin = Vector2((W - gw * CS) / 2, 26 + (H - 26 - gh * CS) / 2)
	mines.clear()
	opened.clear()
	flags.clear()
	cell_nodes.clear()
	flag_nodes.clear()
	placed = false
	elapsed = 0.0
	cursor = Vector2i(gw / 2, gh / 2)
	Fx.rect(world, Rect2(0, 0, W, H), Color(0.12, 0.1, 0.08), -30)
	Fx.tile(world, "res://assets/open.png", Rect2(origin, Vector2(gw, gh) * CS), -20)
	for x in gw:
		for y in gh:
			var s := Sprite2D.new()
			s.texture = tex_hidden
			s.centered = false
			s.position = origin + Vector2(x, y) * CS
			s.scale = Vector2(CS, CS) / s.texture.get_size()
			world.add_child(s)
			cell_nodes[Vector2i(x, y)] = s
	cursor_box = Line2D.new()
	for p in [Vector2(1, 1), Vector2(CS - 1, 1), Vector2(CS - 1, CS - 1), Vector2(1, CS - 1)]:
		cursor_box.add_point(p)
	cursor_box.closed = true
	cursor_box.width = 2.0
	cursor_box.default_color = Color(1, 0.9, 0.3)
	cursor_box.z_index = 20
	world.add_child(cursor_box)
	banner("FIELD %d" % (field + 1))


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < gw and c.y < gh


func _around(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			if n != c and _inside(n):
				out.append(n)
	return out


func _count(c: Vector2i) -> int:
	var n := 0
	for a in _around(c):
		if mines.has(a):
			n += 1
	return n


func _place_mines(safe: Vector2i) -> void:
	var keep := {safe: true}
	for a in _around(safe):
		keep[a] = true
	while mines.size() < mines_n:
		var c := Vector2i(randi() % gw, randi() % gh)
		if not keep.has(c):
			mines[c] = true
	placed = true


func _game_update(delta: float) -> void:
	if busy:
		return
	if placed:
		elapsed += delta
	var mc := Vector2i(((get_global_mouse_position() - origin) / CS).floor())
	if Pad.using_mouse and _inside(mc):
		cursor = mc
	var d := Pad.step()
	if d != Vector2i.ZERO:
		cursor = Vector2i(clampi(cursor.x + d.x, 0, gw - 1), clampi(cursor.y + d.y, 0, gh - 1))
		Sfx.play("blip", 0.9)
	cursor_box.position = origin + Vector2(cursor) * CS
	var mouse_ok := Pad.using_mouse and _inside(mc)
	if Pad.pressed("a") or (Pad.pressed("click") and mouse_ok):
		_reveal_or_chord(cursor)
	elif Pad.pressed("b") or Pad.pressed("x") or (Pad.pressed("rclick") and mouse_ok):
		_toggle_flag(cursor)


func _toggle_flag(c: Vector2i) -> void:
	if opened.has(c):
		return
	if flags.has(c):
		flags.erase(c)
		flag_nodes[c].queue_free()
		flag_nodes.erase(c)
		Sfx.play("back")
	else:
		flags[c] = true
		var f := Fx.sprite(world, "res://assets/flag.png", origin + Vector2(c) * CS + Vector2(CS, CS) / 2)
		f.scale = Vector2.ONE * (24.0 / maxf(f.texture.get_width(), f.texture.get_height()))
		f.z_index = 5
		flag_nodes[c] = f
		Sfx.play("select")


func _reveal_or_chord(c: Vector2i) -> void:
	if flags.has(c):
		return
	if opened.has(c):
		var n := _count(c)
		var f := 0
		for a in _around(c):
			if flags.has(a):
				f += 1
		if n > 0 and f == n:
			for a in _around(c):
				if not flags.has(a) and not opened.has(a):
					if not _open(a):
						return
			_check_win()
		return
	if not placed:
		_place_mines(c)
	if _open(c):
		_check_win()


## Uncover a cell (flood-filling zeros). Returns false if it was a mine.
func _open(start: Vector2i) -> bool:
	if mines.has(start):
		_boom(start)
		return false
	var stack: Array[Vector2i] = [start]
	var count := 0
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		if opened.has(c) or flags.has(c):
			continue
		opened[c] = true
		count += 1
		cell_nodes[c].hide()
		var n := _count(c)
		if n > 0:
			var l := Fx.label(world, str(n), origin + Vector2(c) * CS + Vector2(10, 6), 16, NUM_COLORS[n])
			l.z_index = 4
		else:
			for a in _around(c):
				if not opened.has(a):
					stack.append(a)
	add_score(count * 5)
	Sfx.play("step" if count < 4 else "coin", 1.0)
	if count > 6:
		Fx.burst(world, origin + Vector2(start) * CS + Vector2(16, 16), Color(0.8, 0.65, 0.4), 12, 80.0)
	return true


func _boom(c: Vector2i) -> void:
	busy = true
	var p := origin + Vector2(c) * CS + Vector2(CS, CS) / 2
	cell_nodes[c].hide()
	var b := Fx.sprite(world, "res://assets/boom.png", p)
	b.scale = Vector2(1.5, 1.5)
	b.z_index = 10
	Fx.burst(world, p, Color(1, 0.6, 0.2), 30, 180.0, 0.7)
	Sfx.play("boom")
	shake(10)
	Pad.rumble(1.0, 1.0, 0.4)
	for m in mines:
		if m != c and not flags.has(m):
			cell_nodes[m].hide()
			var s := Fx.sprite(world, "res://assets/mine.png", origin + Vector2(m) * CS + Vector2(CS, CS) / 2)
			s.scale = Vector2.ONE * (24.0 / maxf(s.texture.get_width(), s.texture.get_height()))
	var r := run
	await get_tree().create_timer(1.2, false).timeout
	if r == run:
		end_game(false, "Boom! On field %d." % (field + 1))


func _check_win() -> void:
	if opened.size() < gw * gh - mines_n:
		return
	busy = true
	var bonus := maxi(0, 3000 - int(elapsed) * 15) + (field + 1) * 1000
	add_score(bonus)
	Sfx.play("win")
	for m in mines:
		if not flags.has(m):
			_toggle_flag(m)
	var r := run
	if field >= FIELDS.size() - 1:
		await get_tree().create_timer(1.0, false).timeout
		if r == run:
			end_game(true, "All three fields cleared!")
		return
	banner("FIELD CLEAR!  +%d" % bonus)
	await get_tree().create_timer(1.8, false).timeout
	if r != run:
		return
	field += 1
	_start_field()
