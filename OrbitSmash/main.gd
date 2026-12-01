extends RetroGame
## Orbit Smash: bounce the energy ball off your paddle to break every brick.
## Five sectors; gold bricks take three hits; catch falling capsules for power-ups.

const COLS := 11
const BW := 52
const BH := 18
const TOP := 40
const PADDLE_Y := 336.0
const BALL_R := 5.0
const SECTORS := 5

var sector := 1
var bricks: Array = []  # {node, rect, hp, kind}
var balls: Array = []  # {node, pos, vel, stuck}
var powers: Array = []  # {node, kind}
var paddle: Sprite2D
var paddle_x := W / 2.0
var paddle_w := 64.0
var wide_time := 0.0
var speed := 260.0
var brick_tex := {}


func _setup() -> void:
	game_title = "ORBIT SMASH"
	tagline = "Break every brick in five sectors. Gold bricks take three hits."
	controls = [
		"PADDLE  MOUSE / A D / LEFT STICK",
		"LAUNCH  CLICK / SPACE / A",
		"PAUSE  ESC / START",
	]
	music_seed = 52
	music_bpm = 138.0


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50


func hud_text() -> String:
	return "SECTOR %d/%d" % [sector, SECTORS]


func _game_start() -> void:
	for k in ["red", "blue", "green", "gold"]:
		brick_tex[k] = load("res://assets/brick_%s.png" % k)
	sector = 1
	_start_sector()


func _start_sector() -> void:
	_clear_world()
	bricks.clear()
	balls.clear()
	powers.clear()
	wide_time = 0.0
	paddle_w = 64.0
	speed = 250.0 + sector * 15.0
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	var left := (W - COLS * BW) / 2
	for row in 7:
		for col in COLS:
			if not _pattern(sector, col, row):
				continue
			var kind: String = "gold" if _gold(sector, col, row) else ["red", "blue", "green"][row % 3]
			var r := Rect2(left + col * BW + 1, TOP + row * BH + 1, BW - 2, BH - 2)
			var s := Sprite2D.new()
			s.texture = brick_tex[kind]
			s.position = r.get_center()
			s.scale = r.size / s.texture.get_size()
			world.add_child(s)
			bricks.append({"node": s, "rect": r, "hp": 3 if kind == "gold" else 1, "kind": kind})
	paddle = Fx.sprite(world, "res://assets/paddle.png", Vector2(paddle_x, PADDLE_Y))
	_size_paddle()
	_new_ball(true)
	banner("SECTOR %d" % sector)


func _pattern(s: int, c: int, r: int) -> bool:
	match s:
		1: return r >= 1 and r <= 5
		2: return (c + r) % 2 == 0 or r == 0
		3: return absi(c - COLS / 2) <= r
		4: return r != 3 and (c % 3 != 1 or r % 2 == 0)
		_: return true


func _gold(s: int, c: int, r: int) -> bool:
	match s:
		1: return false
		2: return r == 0 and c % 2 == 1
		3: return r == 6 and c % 2 == 0
		4: return r == 2 and c % 3 == 0
		_: return (r == 1 or r == 5) and c % 2 == 0


func _size_paddle() -> void:
	var sz := paddle.texture.get_size()
	paddle.scale = Vector2(paddle_w / sz.x, 14.0 / sz.y)


func _new_ball(stuck: bool, at := Vector2.ZERO, vel := Vector2.ZERO) -> void:
	var s := Fx.sprite(world, "res://assets/ball.png", at)
	s.scale = Vector2.ONE * (BALL_R * 2.6 / s.texture.get_size().x)
	balls.append({"node": s, "pos": at, "vel": vel, "stuck": stuck})


func _game_update(delta: float) -> void:
	# paddle
	if Pad.using_mouse:
		paddle_x = get_global_mouse_position().x
	else:
		paddle_x += Pad.move().x * 440.0 * delta
	paddle_x = clampf(paddle_x, paddle_w / 2, W - paddle_w / 2)
	paddle.position.x = paddle_x
	if wide_time > 0.0:
		wide_time -= delta
		if wide_time <= 0.0:
			paddle_w = 64.0
			_size_paddle()
	var launch := Pad.pressed("a") or Pad.pressed("click")

	for b in balls.duplicate():
		if b["stuck"]:
			b["pos"] = Vector2(paddle_x, PADDLE_Y - 12)
			if launch:
				b["stuck"] = false
				b["vel"] = Vector2(randf_range(-0.4, 0.4), -1).normalized() * speed
				Sfx.play("select")
		else:
			_step_ball(b, delta)
		var n: Sprite2D = b["node"]
		n.position = b["pos"]
		if b["pos"].y > H + 10:
			n.queue_free()
			balls.erase(b)
	if balls.is_empty():
		if lose_life():
			paddle_w = 64.0
			wide_time = 0.0
			_size_paddle()
			_new_ball(true)

	for p in powers.duplicate():
		var n: Sprite2D = p["node"]
		n.position.y += 90.0 * delta
		if absf(n.position.y - PADDLE_Y) < 10 and absf(n.position.x - paddle_x) < paddle_w / 2 + 6:
			_power(p["kind"])
			n.queue_free()
			powers.erase(p)
		elif n.position.y > H + 10:
			n.queue_free()
			powers.erase(p)


func _step_ball(b: Dictionary, delta: float) -> void:
	var steps := 3
	for i in steps:
		var p: Vector2 = b["pos"] + b["vel"] * delta / steps
		var v: Vector2 = b["vel"]
		if p.x < BALL_R or p.x > W - BALL_R:
			v.x = -v.x
			p.x = clampf(p.x, BALL_R, W - BALL_R)
			Sfx.play("blip", 0.7)
		if p.y < 24 + BALL_R:
			v.y = absf(v.y)
			Sfx.play("blip", 0.7)
		# paddle
		if v.y > 0 and p.y > PADDLE_Y - 9 and p.y < PADDLE_Y + 6 and absf(p.x - paddle_x) < paddle_w / 2 + BALL_R:
			var off := (p.x - paddle_x) / (paddle_w / 2)
			v = Vector2(off * 0.9, -1).normalized() * v.length()
			p.y = PADDLE_Y - 9
			Sfx.play("blip", 1.2)
			paddle.scale.y *= 0.8
			var t := paddle.create_tween()
			t.tween_callback(_size_paddle).set_delay(0.06)
		# bricks
		for br in bricks:
			var r: Rect2 = br["rect"]
			var grown := r.grow(BALL_R)
			if grown.has_point(p):
				var from: Vector2 = b["pos"]
				if from.x < grown.position.x or from.x > grown.end.x:
					v.x = -v.x
				else:
					v.y = -v.y
				_hit_brick(br)
				p = from
				break
		b["pos"] = p
		b["vel"] = v.normalized() * minf(v.length() + 0.4, speed * 1.6)


func _hit_brick(br: Dictionary) -> void:
	br["hp"] -= 1
	var n: Sprite2D = br["node"]
	if br["hp"] > 0:
		Fx.flash(n)
		Sfx.play("thud", 1.5)
		n.modulate = Color(1, 1, 1, 0.55 + 0.15 * br["hp"])
		return
	var colors := {"red": Color(1, 0.3, 0.3), "blue": Color(0.4, 0.6, 1), "green": Color(0.4, 1, 0.4), "gold": Color(1, 0.85, 0.3)}
	Fx.burst(world, n.position, colors[br["kind"]], 10, 100.0, 0.4)
	add_score(100 if br["kind"] == "gold" else 50)
	Sfx.play("hit", 1.3)
	shake(1.5)
	n.queue_free()
	bricks.erase(br)
	if randf() < 0.13:
		var kind: String = ["wide", "multi", "life"][randi() % 3 if randf() > 0.15 else 2]
		var s := Fx.sprite(world, "res://assets/pow_%s.png" % kind, n.position)
		s.scale = Vector2.ONE * (16.0 / s.texture.get_size().x)
		powers.append({"node": s, "kind": kind})
	if bricks.is_empty():
		_clear_sector()


func _power(kind: String) -> void:
	Sfx.play("power")
	match kind:
		"wide":
			paddle_w = 104.0
			wide_time = 12.0
			_size_paddle()
		"multi":
			for b in balls.duplicate():
				if b["stuck"]:
					continue
				for a in [-0.4, 0.4]:
					_new_ball(false, b["pos"], b["vel"].rotated(a))
				break
		"life":
			lives += 1
			Fx.popup(world, Vector2(paddle_x, PADDLE_Y - 20), "1UP", Color(1, 0.4, 0.5))


func _clear_sector() -> void:
	add_score(1000 + lives * 200)
	if sector >= SECTORS:
		end_game(true, "All five sectors cleared!")
		return
	banner("SECTOR CLEAR!")
	Sfx.play("win")
	for b in balls:
		b["vel"] = Vector2.ZERO
	var r := run
	await get_tree().create_timer(1.6, false).timeout
	if r != run:
		return
	sector += 1
	_start_sector()
