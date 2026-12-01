extends RetroGame
## Neon Pit: a twin-stick arena shooter. Survive endless waves of cyber-bugs; chain kills
## for a score multiplier.

const SPEED := 150.0
const MAX_HP := 5
const ARENA := Rect2(16, 28, W - 32, H - 44)

var player: Sprite2D
var pos := Vector2(W / 2, H / 2)
var aim := Vector2.RIGHT
var hp := MAX_HP
var invuln := 0.0
var cooldown := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var foes: Array = []  # {node, kind, pos, hp, cd, knock}
var shots: Array = []  # {node, pos, vel, enemy}
var meds: Array = []
var wave := 0
var to_spawn := 0
var spawn_timer := 0.0
var lull := 0.0
var multi := 1
var chain_time := 0.0


func _setup() -> void:
	game_title = "NEON PIT"
	tagline = "Survive the swarm. Quick kills raise your multiplier."
	controls = [
		"MOVE  WASD / LEFT STICK",
		"AIM  MOUSE / RIGHT STICK (AUTO-FIRE)",
		"FIRE  CLICK / SPACE / A",
		"DASH  RIGHT CLICK / SHIFT / B",
		"PAUSE  ESC / START",
	]
	music_seed = 101
	music_bpm = 146.0
	music_minor = true
	show_lives = false


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/floor.png", Rect2(0, 0, W, H), -20)


func hud_text() -> String:
	return "HP %d/%d   WAVE %d   x%d" % [hp, MAX_HP, wave, multi]


func _game_start() -> void:
	Fx.tile(world, "res://assets/floor.png", Rect2(0, 0, W, H), -20)
	var border := Line2D.new()
	for p in [ARENA.position, Vector2(ARENA.end.x, ARENA.position.y), ARENA.end, Vector2(ARENA.position.x, ARENA.end.y)]:
		border.add_point(p)
	border.closed = true
	border.width = 3.0
	border.default_color = Color(0.2, 1, 1, 0.8)
	world.add_child(border)
	player = Fx.sprite(world, "res://assets/player.png")
	player.z_index = 10
	pos = ARENA.get_center()
	hp = MAX_HP
	invuln = 1.0
	foes.clear()
	shots.clear()
	meds.clear()
	wave = 0
	multi = 1
	_next_wave()


func _next_wave() -> void:
	wave += 1
	to_spawn = 6 + wave * 4
	spawn_timer = 1.0
	banner("WAVE %d" % wave, 1.0, Color(0.3, 1, 1))


func _game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	cooldown -= delta
	dash_cd -= delta
	chain_time -= delta
	if chain_time <= 0.0 and multi > 1:
		multi = 1
	var mv := Pad.move()
	aim = Pad.aim(player, pos, aim if mv.length() < 0.2 else (aim if Pad.using_mouse else mv.normalized()))
	var stick_aim := Pad.aim_stick().length() > 0.3
	if (Pad.pressed("b") or Pad.pressed("rclick")) and dash_cd <= 0.0:
		dash_t = 0.15
		dash_cd = 0.7
		dash_dir = mv.normalized() if mv.length() > 0.2 else aim
		invuln = maxf(invuln, 0.2)
		Sfx.play("step", 0.5)
	if dash_t > 0.0:
		dash_t -= delta
		pos += dash_dir * 480.0 * delta
		Fx.burst(world, pos, Color(0.3, 1, 1, 0.6), 2, 20.0, 0.2, 2.0)
	else:
		pos += mv * SPEED * delta
	pos = pos.clamp(ARENA.position + Vector2(10, 10), ARENA.end - Vector2(10, 10))
	if (Pad.held("a") or Input.is_action_pressed("click") or stick_aim) and cooldown <= 0.0:
		cooldown = 0.11
		var spread := aim.rotated(randf_range(-0.05, 0.05))
		_shot(pos + aim * 12.0, spread * 460.0, false)
		Sfx.play("shoot", 1.3)
	player.position = pos
	player.rotation = aim.angle()
	player.visible = invuln <= 0.0 or int(invuln * 16) % 2 == 0

	# spawning
	if to_spawn > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = maxf(0.18, 0.8 - wave * 0.05)
			to_spawn -= 1
			_spawn()
	elif foes.is_empty():
		lull += delta
		if lull > 1.5:
			lull = 0.0
			add_score(250 * wave)
			_next_wave()
	_update_foes(delta)
	_update_shots(delta)
	for m in meds.duplicate():
		if m.position.distance_to(pos) < 16.0:
			hp = mini(MAX_HP, hp + 1)
			Sfx.play("power")
			Fx.popup(world, m.position, "+1 HP", Color(1, 0.5, 0.5))
			m.queue_free()
			meds.erase(m)


func _spawn() -> void:
	var roll := randf()
	var kind := "crawler"
	if wave >= 2 and roll < 0.25:
		kind = "spitter"
	elif wave >= 3 and roll < 0.4:
		kind = "brute"
	var side := randi() % 4
	var p := Vector2.ZERO
	match side:
		0: p = Vector2(randf_range(ARENA.position.x, ARENA.end.x), ARENA.position.y + 6)
		1: p = Vector2(randf_range(ARENA.position.x, ARENA.end.x), ARENA.end.y - 6)
		2: p = Vector2(ARENA.position.x + 6, randf_range(ARENA.position.y, ARENA.end.y))
		_: p = Vector2(ARENA.end.x - 6, randf_range(ARENA.position.y, ARENA.end.y))
	var s := Fx.sprite(world, "res://assets/%s.png" % kind, p)
	s.z_index = 5
	var hpv: int = {"crawler": 1, "spitter": 2, "brute": 7}[kind] + wave / 4
	foes.append({"node": s, "kind": kind, "pos": p, "hp": hpv, "cd": randf_range(1.0, 2.0), "knock": Vector2.ZERO})
	Fx.burst(world, p, Color(1, 0.3, 0.6), 8, 60.0, 0.3)


func _update_foes(delta: float) -> void:
	for f in foes:
		var to: Vector2 = pos - f["pos"]
		var v := Vector2.ZERO
		match f["kind"]:
			"crawler":
				v = to.normalized() * (95.0 + wave * 3.0)
			"brute":
				v = to.normalized() * 45.0
			"spitter":
				var want := 170.0
				v = to.normalized() * (60.0 if to.length() > want else -50.0)
				v += to.orthogonal().normalized() * 40.0
				f["cd"] -= delta
				if f["cd"] <= 0.0:
					f["cd"] = 2.0
					_shot(f["pos"], to.normalized() * 150.0, true)
		# keep apart
		for o in foes:
			if o != f:
				var d: Vector2 = f["pos"] - o["pos"]
				if d.length() < 16.0 and d.length() > 0.01:
					v += d.normalized() * 60.0
		f["pos"] += (v + f["knock"]) * delta
		f["knock"] = f["knock"].move_toward(Vector2.ZERO, 900.0 * delta)
		f["pos"] = f["pos"].clamp(ARENA.position + Vector2(8, 8), ARENA.end - Vector2(8, 8))
		f["node"].position = f["pos"]
		f["node"].rotation = to.angle() if f["kind"] != "brute" else 0.0
		if f["kind"] == "brute":
			f["node"].flip_h = to.x < 0
		var reach := 18.0 if f["kind"] == "brute" else 12.0
		if to.length() < reach:
			_hurt()


func _shot(p: Vector2, v: Vector2, enemy: bool) -> void:
	var r := ColorRect.new()
	r.size = Vector2(4, 4) if not enemy else Vector2(6, 6)
	r.color = Color(0.5, 1, 1) if not enemy else Color(0.6, 1, 0.3)
	r.z_index = 8
	world.add_child(r)
	shots.append({"node": r, "pos": p, "vel": v, "enemy": enemy})


func _update_shots(delta: float) -> void:
	for s in shots.duplicate():
		s["pos"] += s["vel"] * delta
		s["node"].position = s["pos"] - s["node"].size / 2
		var dead: bool = not ARENA.has_point(s["pos"])
		if not dead and s["enemy"]:
			if s["pos"].distance_to(pos) < 9.0:
				dead = true
				_hurt()
		elif not dead:
			for f in foes:
				if f["pos"].distance_to(s["pos"]) < (16.0 if f["kind"] == "brute" else 11.0):
					f["hp"] -= 1
					f["knock"] = s["vel"].normalized() * 140.0
					Fx.flash(f["node"])
					dead = true
					if f["hp"] <= 0:
						_kill(f)
					else:
						Sfx.play("thud", 1.6)
					break
		if dead:
			s["node"].queue_free()
			shots.erase(s)


func _kill(f: Dictionary) -> void:
	foes.erase(f)
	var pts: int = {"crawler": 10, "spitter": 25, "brute": 60}[f["kind"]] * multi
	add_score(pts, f["pos"])
	chain_time = 1.2
	multi = mini(multi + 1, 8)
	Fx.burst(world, f["pos"], {"crawler": Color(1, 0.3, 0.3), "spitter": Color(0.5, 1, 0.3), "brute": Color(0.7, 0.4, 1)}[f["kind"]], 14, 120.0)
	Sfx.play("hit", 1.2)
	shake(2.0 if f["kind"] != "brute" else 5.0)
	f["node"].queue_free()
	if randf() < 0.05:
		meds.append(Fx.sprite(world, "res://assets/medkit.png", f["pos"]))


func _hurt() -> void:
	if invuln > 0.0:
		return
	hp -= 1
	invuln = 1.2
	multi = 1
	shake(6.0)
	Pad.rumble(0.7, 0.5, 0.25)
	Sfx.play("hurt")
	Fx.flash(player, Color(3, 0.5, 0.5))
	if hp <= 0:
		Fx.burst(world, pos, Color(0.3, 1, 1), 40, 200.0, 0.9)
		end_game(false, "You lasted until wave %d." % wave)
