extends RetroGame
## Starfield Siege: hold the line against waves of descending aliens. Bunkers crumble
## under fire; the red mothership is worth a fortune.

const COLS := 10
const ROWS := 5
const GAP := Vector2(40, 30)
const PLAYER_Y := 330.0
const BLOCK := 3

var aliens: Array = []  # {node, kind, col, row, alive}
var formation := Vector2.ZERO
var dir := 1.0
var step_timer := 0.0
var shots: Array = []  # {node, vel, enemy}
var blocks := {}  # Vector2i -> ColorRect
var player: Sprite2D
var px := W / 2.0
var invuln := 0.0
var cooldown := 0.0
var wave := 1
var mother: Sprite2D
var mother_dir := 1.0
var mother_timer := 15.0
var anim := 0.0
var textures := {}


func _setup() -> void:
	game_title = "STARFIELD SIEGE"
	tagline = "Stop the alien waves before they land. Shoot the mothership for a bonus."
	controls = [
		"MOVE  MOUSE / A D / LEFT STICK",
		"FIRE  CLICK / SPACE / A",
		"PAUSE  ESC / START",
	]
	music_seed = 66
	music_bpm = 124.0
	music_minor = true


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	for i in 3:
		var a := Fx.sprite(world, "res://assets/alien_%s.png" % ["a", "b", "c"][i], Vector2(80, 100 + i * 50))
		a.scale = Vector2(1.5, 1.5)


func hud_text() -> String:
	return "WAVE %d" % wave


func _game_start() -> void:
	for k in ["a", "b", "c"]:
		textures[k] = load("res://assets/alien_%s.png" % k)
	wave = 1
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	player = Fx.sprite(world, "res://assets/player.png", Vector2(px, PLAYER_Y))
	_fit(player, 28.0)
	_build_bunkers()
	_new_wave()


func _fit(s: Sprite2D, size: float) -> void:
	var sz := s.texture.get_size()
	s.scale = Vector2.ONE * (size / maxf(sz.x, sz.y))


func _build_bunkers() -> void:
	var img: Image = load("res://assets/bunker.png").get_image()
	img.decompress()
	var w := 54
	var h := int(w * float(img.get_height()) / img.get_width())
	for b in 4:
		var left := 70 + b * 150
		for y in range(0, h, BLOCK):
			for x in range(0, w, BLOCK):
				var c := img.get_pixel(int(x * img.get_width() / float(w)), int(y * img.get_height() / float(h)))
				if c.a < 0.5:
					continue
				var cell := Vector2i((left + x) / BLOCK, (280 - h + y) / BLOCK)
				blocks[cell] = Fx.rect(world, Rect2(Vector2(cell) * BLOCK, Vector2(BLOCK, BLOCK)), c, 2)


func _new_wave() -> void:
	for a in aliens:
		if is_instance_valid(a["node"]):
			a["node"].queue_free()
	aliens.clear()
	formation = Vector2(60, 50 + mini(wave - 1, 5) * 10)
	dir = 1.0
	for r in ROWS:
		for c in COLS:
			var kind: String = ["c", "b", "b", "a", "a"][r]
			var s := Sprite2D.new()
			s.texture = textures[kind]
			_fit(s, 24.0)
			world.add_child(s)
			aliens.append({"node": s, "kind": kind, "col": c, "row": r, "alive": true})
	_place_aliens()
	banner("WAVE %d" % wave)


func _place_aliens() -> void:
	for a in aliens:
		if a["alive"]:
			a["node"].position = formation + Vector2(a["col"] * GAP.x, a["row"] * GAP.y)


func _alive() -> Array:
	return aliens.filter(func(a): return a["alive"])


func _game_update(delta: float) -> void:
	# player
	if Pad.using_mouse:
		px = move_toward(px, get_global_mouse_position().x, 400.0 * delta)
	else:
		px += Pad.move().x * 220.0 * delta
	px = clampf(px, 20, W - 20)
	player.position.x = px
	invuln = maxf(0.0, invuln - delta)
	player.visible = invuln <= 0.0 or int(invuln * 16) % 2 == 0
	cooldown -= delta
	var mine := shots.filter(func(s): return not s["enemy"]).size()
	if (Pad.held("a") or Input.is_action_pressed("click")) and cooldown <= 0.0 and mine < 2:
		cooldown = 0.28
		_shoot(Vector2(px, PLAYER_Y - 14), Vector2(0, -420), false)
		Sfx.play("laser")

	# formation
	var alive := _alive()
	if alive.is_empty():
		wave += 1
		add_score(500)
		_new_wave()
		return
	var interval := lerpf(0.06, 0.7, float(alive.size()) / (ROWS * COLS)) / (1.0 + (wave - 1) * 0.15)
	step_timer -= delta
	if step_timer <= 0.0:
		step_timer = interval
		anim += 1
		var min_x := INF
		var max_x := -INF
		for a in alive:
			min_x = minf(min_x, a["node"].position.x)
			max_x = maxf(max_x, a["node"].position.x)
		if (dir > 0 and max_x > W - 24) or (dir < 0 and min_x < 24):
			dir = -dir
			formation.y += 12
		else:
			formation.x += dir * 8
		_place_aliens()
		for a in alive:
			a["node"].rotation = 0.12 if int(anim) % 2 == 0 else -0.12
		Sfx.tone([110.0, 98.0, 87.0, 82.0][int(anim) % 4], 0.06, 1, 0.35)
	# alien fire from the lowest of random columns
	if randf() < delta * (0.9 + wave * 0.25):
		var shooter: Dictionary = alive.pick_random()
		var lowest := shooter
		for a in alive:
			if a["col"] == shooter["col"] and a["row"] > lowest["row"]:
				lowest = a
		_shoot(lowest["node"].position + Vector2(0, 12), Vector2(0, 170 + wave * 12), true)
	for a in alive:
		if a["node"].position.y > PLAYER_Y - 20:
			end_game(false, "The aliens landed on wave %d." % wave)
			return
		var cell := Vector2i(a["node"].position / BLOCK)
		for dx in range(-3, 4):
			for dy in range(-3, 4):
				_break(cell + Vector2i(dx, dy))

	# mothership
	mother_timer -= delta
	if mother_timer <= 0.0 and not is_instance_valid(mother):
		mother_timer = randf_range(14, 22)
		mother_dir = 1.0 if randf() < 0.5 else -1.0
		mother = Fx.sprite(world, "res://assets/mothership.png", Vector2(-30 if mother_dir > 0 else W + 30, 36))
		_fit(mother, 40.0)
		Sfx.play("power", 0.5)
	if is_instance_valid(mother):
		mother.position.x += mother_dir * 90.0 * delta
		if mother.position.x < -40 or mother.position.x > W + 40:
			mother.queue_free()

	_update_shots(delta)


func _shoot(from: Vector2, vel: Vector2, enemy: bool) -> void:
	var r := ColorRect.new()
	r.size = Vector2(2, 8) if not enemy else Vector2(3, 7)
	r.position = from - r.size / 2
	r.color = Color(0.6, 1, 0.6) if not enemy else Color(1, 0.5, 0.9)
	world.add_child(r)
	shots.append({"node": r, "vel": vel, "enemy": enemy})


func _break(cell: Vector2i) -> bool:
	if blocks.has(cell):
		blocks[cell].queue_free()
		blocks.erase(cell)
		return true
	return false


func _update_shots(delta: float) -> void:
	for s in shots.duplicate():
		var n: ColorRect = s["node"]
		n.position += s["vel"] * delta
		var c: Vector2 = n.position + n.size / 2
		var dead := c.y < 20 or c.y > H
		var cell := Vector2i(c / BLOCK)
		if blocks.has(cell):
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					if randf() < 0.7:
						_break(cell + Vector2i(dx, dy))
			dead = true
		elif s["enemy"]:
			if absf(c.x - px) < 13 and absf(c.y - PLAYER_Y) < 12 and invuln <= 0.0:
				dead = true
				Fx.burst(world, player.position, Color(0.5, 1, 0.5), 20, 140.0)
				invuln = 2.0
				lose_life()
		else:
			for a in aliens:
				if a["alive"] and a["node"].position.distance_to(c) < 13:
					a["alive"] = false
					var pts: int = {"a": 10, "b": 20, "c": 30}[a["kind"]] * (1 + (wave - 1) / 2)
					add_score(pts, a["node"].position)
					Fx.burst(world, a["node"].position, Color(1, 0.8, 0.4), 10, 90.0)
					Sfx.play("hit", 1.2)
					a["node"].queue_free()
					dead = true
					break
			if not dead and is_instance_valid(mother) and mother.position.distance_to(c) < 20:
				add_score([100, 150, 300, 500].pick_random(), mother.position)
				Fx.burst(world, mother.position, Color(1, 0.3, 0.3), 24, 160.0)
				Sfx.play("boom")
				shake(5)
				mother.queue_free()
				dead = true
		if dead:
			n.queue_free()
			shots.erase(s)
