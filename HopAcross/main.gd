extends RetroGame
## Hop Across: guide the turtle over the busy road and the river to the five lily-pad
## homes at the top. Ride the logs; don't touch the water.

const T := 32
const COLS := 20
const OY := 8
const HOMES := [2, 6, 10, 14, 18]
const TIME := 30.0

var lanes: Array = []  # {row, speed, kind, items: [{node, x, w}]}
var hero: Sprite2D
var cell := Vector2i(10, 10)
var hx := 0.0  # exact x while riding
var filled := {}
var level := 1
var timer := TIME
var dead_t := 0.0
var best_row := 10
var hop_t := 0.0


func _setup() -> void:
	game_title = "HOP ACROSS"
	tagline = "Cross the road and the river. Fill all five lily-pad homes."
	controls = [
		"HOP  WASD / ARROWS / LEFT STICK",
		"MOUSE  CLICK THE WAY YOU WANT TO HOP",
		"PAUSE  ESC / START",
	]
	music_seed = 177
	music_bpm = 136.0


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/grass.png", Rect2(0, 0, W, H), -20)
	Fx.tile(world, "res://assets/water.png", Rect2(0, 120, W, 96), -19)
	var h := Fx.sprite(world, "res://assets/hero.png", Vector2(W / 2, 320))
	h.scale = Vector2(1.5, 1.5)


func hud_text() -> String:
	return "LEVEL %d   TIME %d" % [level, ceili(timer)]


func _game_start() -> void:
	level = 1
	filled.clear()
	_build()


func _build() -> void:
	_clear_world()
	lanes.clear()
	var speed_mul := 1.0 + (level - 1) * 0.25
	Fx.tile(world, "res://assets/grass.png", Rect2(0, OY, W, T), -20)
	Fx.tile(world, "res://assets/water.png", Rect2(0, OY + T, W, T * 4), -20)
	Fx.tile(world, "res://assets/grass.png", Rect2(0, OY + T * 5, W, T), -20)
	Fx.tile(world, "res://assets/road.png", Rect2(0, OY + T * 6, W, T * 4), -20)
	Fx.tile(world, "res://assets/grass.png", Rect2(0, OY + T * 10, W, T), -20)
	for i in range(1, 4):
		Fx.rect(world, Rect2(0, OY + T * (6 + i) - 1, W, 2), Color(1, 1, 0.6, 0.35), -18)
	for h in HOMES:
		var pad := Fx.sprite(world, "res://assets/lily.png", _pos(Vector2i(h, 0)))
		pad.z_index = -15
		if filled.has(h):
			var t := Fx.sprite(world, "res://assets/hero.png", _pos(Vector2i(h, 0)))
			t.modulate = Color(0.7, 1, 0.7)
	# river lanes: row, speed, kind, count, gap
	_lane(1, 40.0 * speed_mul, "log", 3)
	_lane(2, -55.0 * speed_mul, "lily", 4)
	_lane(3, 70.0 * speed_mul, "log", 2)
	_lane(4, -45.0 * speed_mul, "lily", 3)
	_lane(6, -60.0 * speed_mul, "truck", 2)
	_lane(7, 80.0 * speed_mul, "car", 3)
	_lane(8, -100.0 * speed_mul, "car", 2)
	_lane(9, 55.0 * speed_mul, "car", 3)
	hero = Fx.sprite(world, "res://assets/hero.png")
	hero.z_index = 20
	_reset_hero()


func _lane(row: int, speed: float, kind: String, count: int) -> void:
	var lane := {"row": row, "speed": speed, "kind": kind, "items": []}
	var span := float(W + 160)
	for i in count:
		var n: Node2D
		var w := 32.0
		if kind == "lily":
			n = Node2D.new()
			world.add_child(n)
			for k in 2:
				var s := Sprite2D.new()
				s.texture = load("res://assets/lily.png")
				s.position = Vector2(k * 32 + 16, 0)
				n.add_child(s)
			w = 64.0
		else:
			var s := Fx.sprite(world, "res://assets/%s.png" % kind)
			if kind == "log":
				s.scale = Vector2(110.0 / s.texture.get_width(), 26.0 / s.texture.get_height())
				w = 110.0
			elif kind == "truck":
				s.scale = Vector2.ONE * (60.0 / s.texture.get_width())
				w = 60.0
			else:
				w = 28.0
			s.flip_h = speed < 0
			s.centered = false
			s.offset = -s.texture.get_size() / 2
			n = s
		n.z_index = -10 if kind in ["log", "lily"] else 10
		var x := -80.0 + span * i / count + randf_range(0, 40)
		lane["items"].append({"node": n, "x": x, "w": w})
	lanes.append(lane)


func _pos(c: Vector2i) -> Vector2:
	return Vector2(c.x * T + T / 2, OY + c.y * T + T / 2)


func _reset_hero() -> void:
	cell = Vector2i(10, 10)
	hx = _pos(cell).x
	best_row = 10
	timer = TIME
	dead_t = 0.0
	hero.show()
	hero.rotation = 0.0
	hero.position = _pos(cell)


func _game_update(delta: float) -> void:
	# lanes move
	var span := float(W + 160)
	for lane in lanes:
		for it in lane["items"]:
			it["x"] = wrapf(it["x"] + lane["speed"] * delta, -80.0, -80.0 + span)
			var n: Node2D = it["node"]
			if lane["kind"] == "lily":
				n.position = Vector2(it["x"] - it["w"] / 2, OY + lane["row"] * T + T / 2)
			else:
				n.position = Vector2(it["x"], OY + lane["row"] * T + T / 2)
	if dead_t > 0.0:
		dead_t -= delta
		if dead_t <= 0.0:
			_reset_hero()
		return
	timer -= delta
	if timer <= 0.0:
		_die("Out of time!")
		return
	hop_t -= delta
	var d := Pad.step()
	if d == Vector2i.ZERO and Pad.pressed("click"):
		var to := get_global_mouse_position() - hero.position
		if to.length() > 8.0:
			d = Vector2i(int(signf(to.x)), 0) if absf(to.x) > absf(to.y) else Vector2i(0, int(signf(to.y)))
	if d != Vector2i.ZERO and hop_t <= 0.0:
		hop_t = 0.1
		cell = Vector2i(clampi(roundi((hx - T / 2) / T) + d.x, 0, COLS - 1), clampi(cell.y + d.y, 0, 10))
		hx = _pos(cell).x
		Sfx.play("jump", 1.4)
		hero.rotation = Vector2(d).angle() + PI / 2
		hero.scale = Vector2(1.2, 1.2)
		hero.create_tween().tween_property(hero, "scale", Vector2.ONE, 0.1)
		if cell.y < best_row:
			best_row = cell.y
			add_score(10)
	# what is under the turtle
	var row := cell.y
	if row >= 1 and row <= 4:
		var lane: Dictionary = _lane_at(row)
		var riding := false
		for it in lane["items"]:
			if absf(hx - it["x"]) < it["w"] / 2 + 2:
				riding = true
				break
		if not riding:
			_die("Splash!")
			return
		hx += lane["speed"] * delta
		if hx < 4 or hx > W - 4:
			_die("Swept away!")
			return
	elif row >= 6 and row <= 9:
		var lane: Dictionary = _lane_at(row)
		for it in lane["items"]:
			if absf(hx - it["x"]) < it["w"] / 2 + 8:
				_die("Squashed!")
				return
	elif row == 0:
		var col := roundi((hx - T / 2) / T)
		var home := -1
		for h in HOMES:
			if absi(h - col) <= 0:
				home = h
		if home < 0 or filled.has(home):
			_die("Missed the lily pad!")
			return
		filled[home] = true
		var t := Fx.sprite(world, "res://assets/hero.png", _pos(Vector2i(home, 0)))
		t.modulate = Color(0.7, 1, 0.7)
		add_score(200 + int(timer) * 10, _pos(Vector2i(home, 0)))
		Sfx.play("win")
		if filled.size() == HOMES.size():
			add_score(1000 * level)
			level += 1
			filled.clear()
			banner("LEVEL %d" % level)
			_build()
			return
		_reset_hero()
		return
	hero.position = Vector2(hx, _pos(cell).y)


func _lane_at(row: int) -> Dictionary:
	for l in lanes:
		if l["row"] == row:
			return l
	return {"items": [], "speed": 0.0}


func _die(msg: String) -> void:
	Fx.burst(world, hero.position, Color(0.4, 1, 0.5) if msg != "Splash!" else Color(0.4, 0.6, 1), 20, 120.0)
	Fx.popup(world, hero.position, msg.to_upper(), Color(1, 0.6, 0.6))
	hero.hide()
	shake(4)
	if lose_life():
		dead_t = 1.2
