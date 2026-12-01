extends RetroGame
## Turbo Dust: a top-down racer. Three laps against three rivals; stay on the road,
## the grass slows you down.

const LAPS := 3
const SAMPLES := 360
const ROAD := 92.0
const MAX_SPEED := 260.0
const OFFROAD_MAX := 110.0

var track: PackedVector2Array = []
var cars: Array = []  # {node, pos, heading, speed, idx, prog, ai, skill, done, name}
var player: Dictionary
var countdown := 0.0
var race_time := 0.0
var finished := 0
var minimap_dots: Array = []
var minimap_scale := 0.08
var track_no := 0


func _setup() -> void:
	game_title = "TURBO DUST"
	tagline = "Three laps, three rivals. Finish first!"
	controls = [
		"STEER  A D / LEFT STICK",
		"GAS  W / SPACE / A / RT",
		"BRAKE  S / X / B / LT",
		"MOUSE  STEER TO POINTER, HOLD LEFT FOR GAS",
		"PAUSE  ESC / START",
	]
	music_seed = 44
	music_bpm = 150.0
	show_lives = false


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/grass.png", Rect2(0, 0, W, H), -20)
	for i in 4:
		var c := Fx.sprite(world, "res://assets/car_%s.png" % ["red", "blue", "green", "yellow"][i], Vector2(200 + i * 80, 320))
		c.scale = Vector2(1.5, 1.5)


func hud_text() -> String:
	if player.is_empty():
		return ""
	var place := _place_of(player)
	return "LAP %d/%d   %s   %.1fs" % [clampi(player["lap"] + 1, 1, LAPS), LAPS, ["1ST", "2ND", "3RD", "4TH"][place - 1], race_time]


func _game_start() -> void:
	track_no += 1
	_build_track()
	cars.clear()
	finished = 0
	race_time = 0.0
	var colors := ["red", "blue", "green", "yellow"]
	var start_dir := (track[2] - track[0]).normalized()
	var side := start_dir.orthogonal()
	for i in 4:
		var back := -start_dir * (40.0 + (i / 2) * 50.0)
		var p := track[0] + back + side * (22.0 if i % 2 == 0 else -22.0)
		var s := Fx.sprite(world, "res://assets/car_%s.png" % colors[i], p)
		s.z_index = 10
		var car := {"node": s, "pos": p, "heading": start_dir.angle(), "speed": 0.0, "idx": 0, "lap": 0, "prog": -0.5, "ai": i != 0,
			"skill": 0.84 + i * 0.04 + randf() * 0.04, "done": false, "name": colors[i], "wobble": randf() * 10.0}
		cars.append(car)
	player = cars[0]
	camera = Camera2D.new()
	world.add_child(camera)
	camera.position = player["pos"]
	camera.make_current()
	countdown = 3.0
	banner("3", 0.8)
	Sfx.tone(440, 0.2)


func _build_track() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + track_no
	var a1 := rng.randf_range(0.15, 0.3)
	var a2 := rng.randf_range(0.1, 0.2)
	var ph := rng.randf() * TAU
	track = PackedVector2Array()
	for i in SAMPLES:
		var t := TAU * i / SAMPLES
		var r := 1.0 + a1 * sin(2.0 * t + ph) + a2 * cos(3.0 * t)
		track.append(Vector2(cos(t) * 900.0, sin(t) * 560.0) * r)
	var bounds := Rect2(track[0], Vector2.ZERO)
	for p in track:
		bounds = bounds.expand(p)
	bounds = bounds.grow(400)
	Fx.tile(world, "res://assets/grass.png", bounds, -20)
	# kerb, then road
	for pass_i in 2:
		var line := Line2D.new()
		line.points = track
		line.closed = true
		line.width = ROAD + (14.0 if pass_i == 0 else 0.0)
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.z_index = -15 + pass_i
		if pass_i == 0:
			line.default_color = Color(0.9, 0.9, 0.9)
		else:
			line.texture = load("res://assets/road.png")
			line.texture_mode = Line2D.LINE_TEXTURE_TILE
			line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		world.add_child(line)
	# start line
	var dir := (track[1] - track[0]).normalized()
	var start := Line2D.new()
	start.points = [track[0] - dir.orthogonal() * ROAD / 2, track[0] + dir.orthogonal() * ROAD / 2]
	start.width = 8.0
	start.default_color = Color.WHITE
	start.z_index = -12
	world.add_child(start)
	# scenery
	for i in 90:
		var p := Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y))
		if _dist_to_track(p) < ROAD:
			continue
		var tree := Fx.sprite(world, "res://assets/tree.png", p)
		tree.z_index = 20
		tree.scale = Vector2.ONE * rng.randf_range(1.0, 1.6)
	for i in range(0, SAMPLES, 24):
		var n := (track[(i + 1) % SAMPLES] - track[i]).normalized().orthogonal()
		var out := n * (ROAD / 2 + 26.0) * (1.0 if i % 48 == 0 else -1.0)
		var tire := Fx.sprite(world, "res://assets/tires.png", track[i] + out)
		tire.z_index = 5
	# minimap
	var layer := CanvasLayer.new()
	layer.layer = 5
	world.add_child(layer)
	var mini_map := Node2D.new()
	mini_map.position = Vector2(W - 90, H - 60)
	layer.add_child(mini_map)
	var ml := Line2D.new()
	for p in track:
		ml.add_point(p * minimap_scale)
	ml.closed = true
	ml.width = 3.0
	ml.default_color = Color(1, 1, 1, 0.6)
	mini_map.add_child(ml)
	minimap_dots.clear()
	for c in [Color(1, 0.3, 0.3), Color(0.3, 0.6, 1), Color(0.3, 1, 0.4), Color(1, 0.9, 0.2)]:
		var d := ColorRect.new()
		d.size = Vector2(4, 4)
		d.color = c
		mini_map.add_child(d)
		minimap_dots.append(d)


func _dist_to_track(p: Vector2) -> float:
	var best := INF
	for i in range(0, SAMPLES, 3):
		best = minf(best, p.distance_squared_to(track[i]))
	return sqrt(best)


func _nearest_idx(p: Vector2, around: int) -> int:
	var best := around
	var bd := INF
	for o in range(-12, 13):
		var i := posmod(around + o, SAMPLES)
		var d := p.distance_squared_to(track[i])
		if d < bd:
			bd = d
			best = i
	return best


func _place_of(car: Dictionary) -> int:
	var place := 1
	for c in cars:
		if c != car and (c["prog"] > car["prog"] or (c["done"] and not car["done"])):
			place += 1
	return place


func _game_update(delta: float) -> void:
	if countdown > 0.0:
		var before := ceili(countdown)
		countdown -= delta
		if ceili(countdown) != before:
			if countdown <= 0.0:
				banner("GO!", 0.6, Color(0.4, 1, 0.4))
				Sfx.tone(880, 0.35)
			else:
				banner(str(ceili(countdown)), 0.8)
				Sfx.tone(440, 0.2)
		_draw_cars()
		return
	race_time += delta
	for car in cars:
		_drive(car, delta)
	# bump cars apart
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			var a: Dictionary = cars[i]
			var b: Dictionary = cars[j]
			var d: Vector2 = b["pos"] - a["pos"]
			if d.length() < 22.0 and d.length() > 0.01:
				var push := d.normalized() * (22.0 - d.length()) / 2
				a["pos"] -= push
				b["pos"] += push
				a["speed"] *= 0.97
				b["speed"] *= 0.97
				if a == player or b == player:
					Sfx.play("thud", 1.3)
	_draw_cars()
	camera.position = player["pos"] + Vector2.from_angle(player["heading"]) * player["speed"] * 0.25


func _drive(car: Dictionary, delta: float) -> void:
	var throttle := 0.0
	var steer := 0.0
	if car["done"] and not car["ai"]:
		throttle = 0.0
	elif car["ai"] or car["done"]:
		var look: Vector2 = track[(car["idx"] + 10) % SAMPLES]
		var want: Vector2 = look - car["pos"]
		steer = clampf(wrapf(want.angle() - car["heading"], -PI, PI) * 2.5, -1.0, 1.0)
		var bend: float = absf(wrapf((track[(car["idx"] + 25) % SAMPLES] - look).angle() - want.angle(), -PI, PI))
		var target: float = MAX_SPEED * car["skill"] * (1.0 - clampf(bend, 0.0, 1.0) * 0.4)
		throttle = 1.0 if car["speed"] < target else -0.2
	else:
		var mv := Pad.move()
		steer = mv.x
		if Pad.held("a") or Pad.held("rb") or mv.y < -0.5:
			throttle = 1.0
		if Pad.held("b") or Pad.held("x") or Pad.held("lb") or mv.y > 0.5:
			throttle = -1.0
		if Pad.using_mouse:
			var to: Vector2 = get_global_mouse_position() - car["pos"]
			if to.length() > 20.0:
				steer = clampf(wrapf(to.angle() - car["heading"], -PI, PI) * 2.0, -1.0, 1.0)
			if Input.is_action_pressed("click"):
				throttle = 1.0
			elif Input.is_action_pressed("rclick"):
				throttle = -1.0
	var off: bool = car["pos"].distance_to(track[car["idx"]]) > ROAD / 2 + 4.0
	var top := OFFROAD_MAX if off else MAX_SPEED * (1.0 if car["ai"] else 1.02)
	if throttle > 0.0:
		car["speed"] = minf(car["speed"] + 220.0 * throttle * delta, top) if car["speed"] < top else move_toward(car["speed"], top, 300.0 * delta)
	elif throttle < 0.0:
		car["speed"] = maxf(car["speed"] - 380.0 * delta, -90.0)
	else:
		car["speed"] = move_toward(car["speed"], 0.0, 90.0 * delta)
	if off:
		car["speed"] = move_toward(car["speed"], minf(car["speed"], OFFROAD_MAX), 240.0 * delta)
		if not car["ai"] and absf(car["speed"]) > 40.0 and randf() < 0.3:
			Fx.burst(world, car["pos"], Color(0.6, 0.45, 0.25), 1, 30.0, 0.4, 2.0)
	var grip := clampf(absf(car["speed"]) / 90.0, 0.0, 1.0) * signf(car["speed"])
	car["heading"] += steer * 2.8 * grip * delta
	car["pos"] += Vector2.from_angle(car["heading"]) * car["speed"] * delta
	# progress round the track
	var old_idx: int = car["idx"]
	var idx := _nearest_idx(car["pos"], old_idx)
	if old_idx > SAMPLES - 30 and idx < 30:
		car["lap"] += 1
		if car["lap"] >= LAPS and not car["done"]:
			_finish(car)
		elif car == player:
			banner("FINAL LAP" if car["lap"] == LAPS - 1 else "LAP %d" % (car["lap"] + 1), 1.0)
			Sfx.play("power")
	elif idx > SAMPLES - 30 and old_idx < 30:
		car["lap"] -= 1
	car["idx"] = idx
	car["prog"] = car["lap"] * SAMPLES + idx


func _finish(car: Dictionary) -> void:
	car["done"] = true
	finished += 1
	car["prog"] = 100000 - finished
	if car == player:
		var place := finished
		add_score([5000, 3000, 1500, 500][place - 1] + maxi(0, 3000 - int(race_time * 20)))
		var r := run
		banner(["1ST PLACE!", "2ND PLACE", "3RD PLACE", "4TH PLACE"][place - 1], 2.0)
		await get_tree().create_timer(2.0, false).timeout
		if r == run:
			end_game(place == 1, "Finished %s in %.1f seconds." % [["1st", "2nd", "3rd", "4th"][place - 1], race_time])


func _draw_cars() -> void:
	for i in cars.size():
		var car: Dictionary = cars[i]
		var n: Sprite2D = car["node"]
		n.position = car["pos"]
		n.rotation = car["heading"] + PI / 2
		minimap_dots[i].position = car["pos"] * minimap_scale - Vector2(2, 2)
