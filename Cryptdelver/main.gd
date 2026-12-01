extends RetroGame
## Cryptdelver: a top-down dungeon crawler. Clear each room to open its doors, find the
## stairs on each floor, and defeat the demon lord on floor 3.

const T := 32
const RW := 20
const RH := 11
const OY := 8
const FLOORS := 3
const SPEED := 125.0
const MAX_HP := 6
const R := 10.0  # body radius

var floor_no := 1
var rooms := {}  # Vector2i -> {cleared, stairs, boss, seed, pillars}
var here := Vector2i.ZERO
var solid := {}  # Vector2i -> true (walls and closed doors)
var doors: Array = []  # door sprites, shown while enemies remain
var door_cells := {}  # Vector2i -> true
var room_node: Node2D
var enemies: Array = []
var shots: Array = []
var drops: Array = []
var stairs_cell := Vector2i(-1, -1)

var player: Sprite2D
var pos := Vector2.ZERO
var face := Vector2.DOWN
var hp := MAX_HP
var invuln := 0.0
var attack_cd := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var changing := false


func _setup() -> void:
	game_title = "CRYPTDELVER"
	tagline = "Clear each room, find the stairs, slay the demon lord on floor 3."
	controls = [
		"MOVE  WASD / LEFT STICK",
		"SWORD  SPACE / CLICK / A",
		"AIM  MOUSE / RIGHT STICK",
		"DASH  SHIFT / RIGHT CLICK / B",
		"PAUSE  ESC / START",
	]
	music_seed = 23
	music_bpm = 118.0
	music_minor = true
	show_lives = false


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/floor.png", Rect2(0, 0, W, H), -20)
	var h := Fx.sprite(world, "res://assets/hero.png", Vector2(90, H - 70))
	h.scale = Vector2(2, 2)


func hud_text() -> String:
	return "FLOOR %d   HP %d/%d" % [floor_no, hp, MAX_HP]


func _game_start() -> void:
	floor_no = 1
	hp = MAX_HP
	changing = false
	invuln = 0.0
	_new_floor()


# --- Floors and rooms ------------------------------------------------------------------

func _new_floor() -> void:
	rooms.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cell := Vector2i.ZERO
	rooms[cell] = _room_data(rng)
	rooms[cell]["cleared"] = true
	var target := 6 + floor_no * 2
	while rooms.size() < target:
		var d: Vector2i = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].pick_random()
		cell += d
		if absi(cell.x) > 3 or absi(cell.y) > 3:
			cell = rooms.keys().pick_random()
			continue
		if not rooms.has(cell):
			rooms[cell] = _room_data(rng)
	# farthest room holds the stairs, or the boss on the last floor
	var far := Vector2i.ZERO
	for c in rooms:
		if absi(c.x) + absi(c.y) > absi(far.x) + absi(far.y):
			far = c
	if floor_no == FLOORS:
		rooms[far]["boss"] = true
	else:
		rooms[far]["stairs"] = true
	here = Vector2i.ZERO
	pos = Vector2(RW * T / 2, OY + RH * T / 2)
	_enter_room()
	banner("FLOOR %d" % floor_no)


func _room_data(rng: RandomNumberGenerator) -> Dictionary:
	return {"cleared": false, "stairs": false, "boss": false, "seed": rng.randi()}


func _enter_room() -> void:
	_clear_world()
	enemies.clear()
	shots.clear()
	drops.clear()
	doors.clear()
	door_cells.clear()
	solid.clear()
	stairs_cell = Vector2i(-1, -1)
	var data: Dictionary = rooms[here]
	var rng := RandomNumberGenerator.new()
	rng.seed = data["seed"]
	Fx.tile(world, "res://assets/floor.png", Rect2(0, OY, RW * T, RH * T), -20)
	var wall_tex: Texture2D = load("res://assets/wall.png")
	# border walls with openings toward neighbours
	var gaps := {}
	if rooms.has(here + Vector2i.UP):
		for x in [9, 10]: gaps[Vector2i(x, 0)] = true
	if rooms.has(here + Vector2i.DOWN):
		for x in [9, 10]: gaps[Vector2i(x, RH - 1)] = true
	if rooms.has(here + Vector2i.LEFT):
		gaps[Vector2i(0, 5)] = true
	if rooms.has(here + Vector2i.RIGHT):
		gaps[Vector2i(RW - 1, 5)] = true
	for x in RW:
		for y in RH:
			var c := Vector2i(x, y)
			var edge := x == 0 or y == 0 or x == RW - 1 or y == RH - 1
			if edge and not gaps.has(c):
				_wall(c, wall_tex)
	# pillars
	if not data["boss"]:
		for i in rng.randi_range(0, 3):
			var c := Vector2i(rng.randi_range(3, RW - 4), rng.randi_range(3, RH - 4))
			if absi(c.x - RW / 2) > 1:
				_wall(c, wall_tex)
				if rng.randf() < 0.5:
					_wall(c + Vector2i(1, 0), wall_tex)
	# doors close the gaps while the room has enemies
	for c in gaps:
		door_cells[c] = true
	if data["stairs"]:
		stairs_cell = Vector2i(RW / 2, RH / 2)
		solid.erase(stairs_cell)
		var s := Fx.sprite(world, "res://assets/stairs.png", _cell_center(stairs_cell))
		s.z_index = -15
	if not data["cleared"]:
		if data["boss"]:
			_spawn("boss", Vector2(RW * T / 2, OY + 3 * T))
		else:
			var kinds := ["skeleton", "bat", "ghost"]
			var n := rng.randi_range(2, 3) + floor_no
			for i in n:
				var p := _cell_center(Vector2i(rng.randi_range(2, RW - 3), rng.randi_range(2, RH - 3)))
				if p.distance_to(pos) < 120.0 or solid.has(_cell_of(p)):
					continue
				_spawn(kinds[rng.randi_range(0, mini(floor_no, 2))], p)
		_set_doors(enemies.size() > 0)
	player = Sprite2D.new()
	player.texture = load("res://assets/hero.png")
	player.z_index = 10
	world.add_child(player)
	player.position = pos


func _wall(c: Vector2i, tex: Texture2D) -> void:
	solid[c] = true
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(c.x * T, OY + c.y * T)
	s.scale = Vector2(T, T) / tex.get_size()
	s.z_index = -10
	world.add_child(s)


func _set_doors(closed: bool) -> void:
	for d in doors:
		d.queue_free()
	doors.clear()
	for c in door_cells:
		if closed:
			solid[c] = true
			var s := Fx.sprite(world, "res://assets/door.png", _cell_center(c))
			s.z_index = -5
			doors.append(s)
		else:
			solid.erase(c)


func _spawn(kind: String, p: Vector2) -> void:
	var s := Fx.sprite(world, "res://assets/%s.png" % kind, p)
	s.z_index = 5
	var stats := {"skeleton": [3, 55.0], "bat": [1, 95.0], "ghost": [2, 45.0], "boss": [40, 50.0]}
	var hpv: int = stats[kind][0] + (floor_no - 1) * (1 if kind != "boss" else 0)
	enemies.append({"node": s, "kind": kind, "hp": hpv, "max": hpv, "speed": stats[kind][1], "t": randf() * 3.0, "cd": 1.5, "knock": Vector2.ZERO, "dir": Vector2.RIGHT})


func _cell_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * T + T / 2, OY + c.y * T + T / 2)


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / T), floori((p.y - OY) / T))


func _blocked(p: Vector2, r: float) -> bool:
	for off in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		if solid.has(_cell_of(p + off)):
			return true
	return false


## Move with wall sliding; returns the new position.
func _slide(p: Vector2, v: Vector2, r: float) -> Vector2:
	var nx := p + Vector2(v.x, 0)
	if not _blocked(nx, r):
		p = nx
	var ny := p + Vector2(0, v.y)
	if not _blocked(ny, r):
		p = ny
	return p


# --- Play ------------------------------------------------------------------------------

func _game_update(delta: float) -> void:
	if changing:
		return
	invuln = maxf(0.0, invuln - delta)
	attack_cd = maxf(0.0, attack_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	var mv := Pad.move()
	if mv.length() > 0.2:
		face = mv.normalized()
	var aim := Pad.aim(player, pos, face)
	if (Pad.pressed("b") or Pad.pressed("rclick")) and dash_cd <= 0.0:
		dash_t = 0.16
		dash_cd = 0.6
		dash_dir = mv.normalized() if mv.length() > 0.2 else face
		invuln = maxf(invuln, 0.2)
		Sfx.play("step", 0.6)
	if dash_t > 0.0:
		dash_t -= delta
		pos = _slide(pos, dash_dir * 420.0 * delta, R)
		Fx.burst(world, pos, Color(0.6, 0.7, 1.0, 0.6), 2, 20.0, 0.2, 2.0)
	else:
		pos = _slide(pos, mv * SPEED * delta, R)
	if (Pad.pressed("a") or Pad.pressed("click")) and attack_cd <= 0.0:
		_swing(aim)
	player.position = pos.round()
	player.flip_h = aim.x < -0.1
	player.visible = invuln <= 0.0 or int(invuln * 20) % 2 == 0
	if mv.length() > 0.2:
		player.offset.y = -absf(sin(Time.get_ticks_msec() / 70.0)) * 2.0

	_update_enemies(delta)
	_update_shots(delta)
	for d in drops.duplicate():
		var n: Sprite2D = d["node"]
		if n.position.distance_to(pos) < 18.0:
			if d["kind"] == "potion":
				hp = mini(MAX_HP, hp + 2)
				Sfx.play("power")
				Fx.popup(world, n.position, "+2 HP", Color(1, 0.4, 0.4))
			else:
				add_score(25, n.position)
				Sfx.play("coin")
			n.queue_free()
			drops.erase(d)

	if stairs_cell.x >= 0 and _cell_of(pos) == stairs_cell and enemies.is_empty():
		_descend()
		return
	# leave through an open door
	var c := _cell_of(pos)
	var dir := Vector2i.ZERO
	if pos.x < 4: dir = Vector2i.LEFT
	elif pos.x > RW * T - 4: dir = Vector2i.RIGHT
	elif pos.y < OY + 4: dir = Vector2i.UP
	elif pos.y > OY + RH * T - 4: dir = Vector2i.DOWN
	if dir != Vector2i.ZERO and rooms.has(here + dir):
		_change_room(dir)


func _swing(aim: Vector2) -> void:
	attack_cd = 0.32
	Sfx.play("shoot", 0.7)
	var arc := Line2D.new()
	arc.width = 4.0
	arc.default_color = Color(1, 1, 0.85)
	arc.z_index = 20
	var a0 := aim.angle()
	for i in 9:
		var a := a0 - 1.1 + 2.2 * i / 8.0
		arc.add_point(pos + Vector2.from_angle(a) * 26.0)
	world.add_child(arc)
	var t := arc.create_tween()
	t.tween_property(arc, "modulate:a", 0.0, 0.15)
	t.tween_callback(arc.queue_free)
	for e in enemies.duplicate():
		if not enemies.has(e):
			continue
		var n: Sprite2D = e["node"]
		var to: Vector2 = n.position - pos
		var reach := 40.0 if e["kind"] != "boss" else 58.0
		if to.length() < reach and (to.length() < 14.0 or absf(aim.angle_to(to)) < 1.25):
			_damage(e, 1, to.normalized())


func _damage(e: Dictionary, amount: int, dir: Vector2) -> void:
	e["hp"] -= amount
	e["knock"] = dir * (260.0 if e["kind"] != "boss" else 60.0)
	var n: Sprite2D = e["node"]
	Fx.flash(n)
	Sfx.play("hit")
	shake(2.0)
	if e["hp"] <= 0:
		_kill(e)


func _kill(e: Dictionary) -> void:
	var n: Sprite2D = e["node"]
	enemies.erase(e)
	Fx.burst(world, n.position, Color(0.9, 0.9, 0.8), 16)
	add_score(500 if e["kind"] == "boss" else 100, n.position)
	n.queue_free()
	if e["kind"] == "boss":
		rooms[here]["cleared"] = true
		shake(10.0)
		Sfx.play("boom")
		end_game(true, "The demon lord is slain!")
		return
	var roll := randf()
	if roll < 0.15:
		_drop("potion", n.position)
	elif roll < 0.55:
		_drop("coin", n.position)
	if enemies.is_empty():
		rooms[here]["cleared"] = true
		_set_doors(false)
		Sfx.play("power")
		if stairs_cell.x >= 0:
			banner("STAIRS OPEN")


func _drop(kind: String, p: Vector2) -> void:
	var s := Fx.sprite(world, "res://assets/%s.png" % kind, p)
	drops.append({"node": s, "kind": kind})


func _update_enemies(delta: float) -> void:
	for e in enemies.duplicate():
		var n: Sprite2D = e["node"]
		e["t"] += delta
		var to: Vector2 = pos - n.position
		var v := Vector2.ZERO
		match e["kind"]:
			"skeleton":
				v = to.normalized() * e["speed"]
			"bat":
				if fmod(e["t"], 0.7) < delta:
					e["dir"] = (to.normalized() + Vector2(randf_range(-1, 1), randf_range(-1, 1))).normalized()
				v = e["dir"] * e["speed"]
			"ghost":
				v = to.normalized() * e["speed"]
				e["cd"] -= delta
				if e["cd"] <= 0.0 and to.length() < 260.0:
					e["cd"] = 2.4
					_shoot(n.position, to.normalized() * 110.0, Color(0.6, 0.8, 1.0))
			"boss":
				var center := Vector2(RW * T / 2, OY + RH * T / 2)
				var orbit := center + Vector2(cos(e["t"] * 0.6) * 180.0, sin(e["t"] * 0.9) * 80.0)
				v = (orbit - n.position) * 1.5
				e["cd"] -= delta
				var angry: bool = e["hp"] < e["max"] / 2
				if e["cd"] <= 0.0:
					e["cd"] = 1.2 if angry else 1.8
					var count := 14 if angry else 10
					for i in count:
						var a: float = TAU * i / count + e["t"]
						_shoot(n.position, Vector2.from_angle(a) * 120.0, Color(1, 0.5, 0.2))
					if angry:
						_shoot(n.position, to.normalized() * 180.0, Color(1, 0.2, 0.2))
		v += e["knock"]
		e["knock"] = e["knock"].move_toward(Vector2.ZERO, 1400.0 * delta)
		var r := 10.0 if e["kind"] != "boss" else 24.0
		if e["kind"] == "ghost" or e["kind"] == "boss":
			n.position += v * delta
			n.position = n.position.clamp(Vector2(T + r, OY + T + r), Vector2((RW - 1) * T - r, OY + (RH - 1) * T - r))
		else:
			n.position = _slide(n.position, v * delta, r)
		n.flip_h = to.x < 0
		if e["kind"] == "ghost":
			n.modulate.a = 0.65 + sin(e["t"] * 4.0) * 0.25
		if to.length() < r + R:
			_hurt(1)


func _shoot(from: Vector2, vel: Vector2, color: Color) -> void:
	var c := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(Vector2.from_angle(TAU * i / 8) * 4.0)
	c.polygon = pts
	c.color = color
	c.position = from
	c.z_index = 15
	world.add_child(c)
	shots.append({"node": c, "vel": vel})


func _update_shots(delta: float) -> void:
	for s in shots.duplicate():
		var n: Polygon2D = s["node"]
		n.position += s["vel"] * delta
		var dead := solid.has(_cell_of(n.position)) or n.position.x < 0 or n.position.x > W or n.position.y < 0 or n.position.y > H
		if n.position.distance_to(pos) < R + 3:
			_hurt(1)
			dead = true
		if dead:
			n.queue_free()
			shots.erase(s)


func _hurt(amount: int) -> void:
	if invuln > 0.0:
		return
	hp -= amount
	invuln = 1.0
	shake(5.0)
	Pad.rumble()
	Sfx.play("hurt")
	Fx.flash(player, Color(3, 0.5, 0.5))
	if hp <= 0:
		end_game(false, "Fell on floor %d." % floor_no)


func _change_room(dir: Vector2i) -> void:
	here += dir
	if dir == Vector2i.LEFT: pos = Vector2((RW - 1) * T - 8, OY + 5 * T + T / 2)
	elif dir == Vector2i.RIGHT: pos = Vector2(T + 8, OY + 5 * T + T / 2)
	elif dir == Vector2i.UP: pos = Vector2(RW * T / 2, OY + (RH - 1) * T - 8)
	else: pos = Vector2(RW * T / 2, OY + T + 8)
	_enter_room()
	Sfx.play("step")


func _descend() -> void:
	changing = true
	add_score(300, pos)
	Sfx.play("win")
	var r := run
	await get_tree().create_timer(0.8, false).timeout
	if r != run or state != State.PLAY:
		return
	changing = false
	floor_no += 1
	_new_floor()
