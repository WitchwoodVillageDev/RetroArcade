extends RetroGame
## Rock Drift: blast drifting space rocks into smaller pieces. The screen wraps; mind
## your momentum and watch out for saucers.

const TURN := 4.2
const THRUST := 260.0
const MAX_V := 300.0
const SIZES := {"big": 26.0, "mid": 14.0, "small": 7.0}

var ship: Sprite2D
var flame: Polygon2D
var pos := Vector2(W / 2, H / 2)
var vel := Vector2.ZERO
var angle := -PI / 2
var invuln := 0.0
var dead_time := 0.0
var cooldown := 0.0
var hyper_cd := 0.0
var rocks: Array = []  # {node, pos, vel, size, spin}
var bullets: Array = []  # {node, pos, vel, life, enemy}
var saucer: Dictionary = {}
var saucer_timer := 12.0
var wave := 0


func _setup() -> void:
	game_title = "ROCK DRIFT"
	tagline = "Shatter every rock. The screen wraps around."
	controls = [
		"KEYS  A D TURN, W THRUST, SPACE FIRE",
		"PAD  STICK STEERS AND THRUSTS, A FIRE",
		"MOUSE  POINT, LEFT FIRE, RIGHT THRUST",
		"HYPERSPACE  SHIFT / B   PAUSE  ESC",
	]
	music_seed = 99
	music_bpm = 116.0
	music_minor = true


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	for i in 5:
		var r := Fx.sprite(world, "res://assets/rock_%s.png" % ["big", "mid", "small"][i % 3], Vector2(randf_range(40, 600), randf_range(40, 320)))
		r.rotation = randf() * TAU


func hud_text() -> String:
	return "WAVE %d" % wave


func _game_start() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	rocks.clear()
	bullets.clear()
	saucer = {}
	wave = 0
	ship = Fx.sprite(world, "res://assets/ship.png")
	ship.z_index = 10
	_fit(ship, 22.0)
	flame = Polygon2D.new()
	flame.polygon = PackedVector2Array([Vector2(-4, 10), Vector2(4, 10), Vector2(0, 20)])
	flame.color = Color(1, 0.6, 0.2)
	ship.add_child(flame)
	flame.scale = Vector2.ONE / ship.scale
	_respawn()
	_next_wave()


func _fit(s: Sprite2D, size: float) -> void:
	var sz := s.texture.get_size()
	s.scale = Vector2.ONE * (size / maxf(sz.x, sz.y))


func _respawn() -> void:
	pos = Vector2(W / 2, H / 2)
	vel = Vector2.ZERO
	angle = -PI / 2
	invuln = 2.5
	dead_time = 0.0
	ship.show()


func _next_wave() -> void:
	wave += 1
	for i in 3 + wave:
		var p := Vector2(randf_range(0, W), randf_range(0, H))
		while p.distance_to(pos) < 150.0:
			p = Vector2(randf_range(0, W), randf_range(0, H))
		_add_rock("big", p)
	banner("WAVE %d" % wave)


func _add_rock(size: String, p: Vector2) -> void:
	var s := Fx.sprite(world, "res://assets/rock_%s.png" % size, p)
	_fit(s, SIZES[size] * 2.2)
	var speed: float = {"big": 40.0, "mid": 70.0, "small": 110.0}[size] * (1.0 + wave * 0.06)
	rocks.append({"node": s, "pos": p, "vel": Vector2.from_angle(randf() * TAU) * randf_range(0.6, 1.0) * speed, "size": size, "spin": randf_range(-2, 2)})


func _wrap(p: Vector2) -> Vector2:
	return Vector2(wrapf(p.x, -16, W + 16), wrapf(p.y, -16, H + 16))


func _game_update(delta: float) -> void:
	cooldown -= delta
	hyper_cd -= delta
	if dead_time > 0.0:
		dead_time -= delta
		if dead_time <= 0.0:
			_respawn()
	else:
		_fly(delta)
	for r in rocks:
		r["pos"] = _wrap(r["pos"] + r["vel"] * delta)
		r["node"].position = r["pos"]
		r["node"].rotation += r["spin"] * delta
		if dead_time <= 0.0 and invuln <= 0.0 and r["pos"].distance_to(pos) < SIZES[r["size"]] + 8.0:
			_crash()
	_update_bullets(delta)
	_update_saucer(delta)
	if rocks.is_empty():
		add_score(1000)
		_next_wave()


func _fly(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	var thrust := 0.0
	var stick := Pad.move()
	if Pad.using_pad and stick.length() > 0.3:
		angle = lerp_angle(angle, stick.angle(), minf(1.0, delta * 10.0))
		thrust = clampf((stick.length() - 0.3) / 0.6, 0.0, 1.0)
	elif Pad.using_mouse:
		var to := get_global_mouse_position() - pos
		if to.length() > 8.0:
			angle = lerp_angle(angle, to.angle(), minf(1.0, delta * 9.0))
		if Input.is_action_pressed("rclick"):
			thrust = 1.0
	else:
		angle += stick.x * TURN * delta
		if stick.y < -0.4:
			thrust = 1.0
	vel += Vector2.from_angle(angle) * THRUST * thrust * delta
	vel = vel.limit_length(MAX_V)
	vel = vel.move_toward(Vector2.ZERO, 25.0 * delta)
	pos = _wrap(pos + vel * delta)
	ship.position = pos
	ship.rotation = angle + PI / 2
	flame.visible = thrust > 0.0 and int(Time.get_ticks_msec() / 50) % 2 == 0
	ship.visible = invuln <= 0.0 or int(invuln * 14) % 2 == 0
	if (Pad.held("a") or Input.is_action_pressed("click")) and cooldown <= 0.0:
		cooldown = 0.18
		var dir := Vector2.from_angle(angle)
		_bullet(pos + dir * 12.0, dir * 420.0 + vel, false)
		Sfx.play("laser", 1.2)
	if Pad.pressed("b") and hyper_cd <= 0.0:
		hyper_cd = 1.5
		Fx.burst(world, pos, Color(0.6, 0.8, 1), 12, 80.0)
		pos = Vector2(randf_range(30, W - 30), randf_range(30, H - 30))
		vel = Vector2.ZERO
		invuln = maxf(invuln, 0.4)
		Sfx.play("power", 1.5)


func _bullet(p: Vector2, v: Vector2, enemy: bool) -> void:
	var r := ColorRect.new()
	r.size = Vector2(3, 3)
	r.color = Color(1, 1, 0.7) if not enemy else Color(1, 0.4, 0.4)
	world.add_child(r)
	bullets.append({"node": r, "pos": p, "vel": v, "life": 0.9 if not enemy else 1.6, "enemy": enemy})


func _update_bullets(delta: float) -> void:
	for b in bullets.duplicate():
		b["pos"] = _wrap(b["pos"] + b["vel"] * delta)
		b["life"] -= delta
		b["node"].position = b["pos"] - Vector2(1.5, 1.5)
		var dead: bool = b["life"] <= 0.0
		if not dead and b["enemy"]:
			if dead_time <= 0.0 and invuln <= 0.0 and b["pos"].distance_to(pos) < 10.0:
				dead = true
				_crash()
		elif not dead:
			for r in rocks:
				if r["pos"].distance_to(b["pos"]) < SIZES[r["size"]] + 2.0:
					_split(r)
					dead = true
					break
			if not dead and not saucer.is_empty() and saucer["node"].position.distance_to(b["pos"]) < 14.0:
				add_score(500, saucer["node"].position)
				Fx.burst(world, saucer["node"].position, Color(0.5, 1, 0.5), 20, 140.0)
				Sfx.play("boom")
				saucer["node"].queue_free()
				saucer = {}
				dead = true
		if dead:
			b["node"].queue_free()
			bullets.erase(b)


func _split(r: Dictionary) -> void:
	rocks.erase(r)
	r["node"].queue_free()
	var pts: int = {"big": 20, "mid": 50, "small": 100}[r["size"]]
	add_score(pts, r["pos"])
	Fx.burst(world, r["pos"], Color(0.75, 0.7, 0.65), 10 if r["size"] != "small" else 6, 90.0, 0.5)
	Sfx.play("hit" if r["size"] == "small" else "boom", 1.4 if r["size"] != "big" else 1.0)
	shake(1.0 if r["size"] == "small" else 3.0)
	var next := {"big": "mid", "mid": "small"}
	if next.has(r["size"]):
		for i in 2:
			_add_rock(next[r["size"]], r["pos"])


func _crash() -> void:
	Fx.burst(world, pos, Color(1, 0.7, 0.3), 30, 160.0, 0.8)
	Sfx.play("boom")
	ship.hide()
	flame.hide()
	if lose_life():
		dead_time = 1.5


func _update_saucer(delta: float) -> void:
	if saucer.is_empty():
		saucer_timer -= delta
		if saucer_timer <= 0.0:
			saucer_timer = randf_range(14, 24)
			var left := randf() < 0.5
			var s := Fx.sprite(world, "res://assets/saucer.png", Vector2(-20 if left else W + 20, randf_range(40, H - 40)))
			_fit(s, 26.0)
			saucer = {"node": s, "vel": Vector2(80 if left else -80, 0), "cd": 1.2, "t": 0.0}
			Sfx.play("power", 0.6)
		return
	var n: Sprite2D = saucer["node"]
	saucer["t"] += delta
	n.position += (saucer["vel"] + Vector2(0, sin(saucer["t"] * 2.0) * 60.0)) * delta
	saucer["cd"] -= delta
	if saucer["cd"] <= 0.0 and dead_time <= 0.0:
		saucer["cd"] = maxf(0.6, 1.4 - wave * 0.08)
		var aim := (pos - n.position).normalized().rotated(randf_range(-0.25, 0.25))
		_bullet(n.position, aim * 200.0, true)
		Sfx.play("shoot", 0.6)
	if n.position.x < -40 or n.position.x > W + 40:
		n.queue_free()
		saucer = {}
