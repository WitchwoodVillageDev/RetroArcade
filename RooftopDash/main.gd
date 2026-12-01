extends RetroGame
## Rooftop Dash: an endless runner across the city roofs at night. Jump the gaps and
## chimneys, slide under drones, grab coins. It keeps getting faster.

const PX := 130.0
const GRAVITY := 1500.0
const JUMP := 520.0
const PW := 16.0
const PH := 28.0
const SLIDE_H := 14.0

var speed := 210.0
var dist := 0.0
var roofs: Array = []  # {x, w, top, nodes}
var things: Array = []  # {node, kind, x, y, w, h}
var next_x := 0.0
var last_top := 280.0
var py := 0.0
var vy := 0.0
var on_ground := false
var jumps := 0
var slide_t := 0.0
var runner: Sprite2D
var tex_run: Texture2D
var tex_jump: Texture2D
var bg: Sprite2D
var coins := 0


func _setup() -> void:
	game_title = "ROOFTOP DASH"
	tagline = "Run the rooftops as far as you can."
	controls = [
		"JUMP  SPACE / W / CLICK / A",
		"(AGAIN IN THE AIR TO DOUBLE JUMP)",
		"SLIDE  S / RIGHT CLICK / B",
		"PAUSE  ESC / START",
	]
	music_seed = 133
	music_bpm = 160.0
	start_lives = 1
	show_lives = false


func _title_backdrop() -> void:
	var s := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	s.z_index = -50


func hud_text() -> String:
	return "%dm   COINS %d" % [int(dist / 20.0), coins]


func _game_start() -> void:
	tex_run = load("res://assets/runner.png")
	tex_jump = load("res://assets/runner_jump.png")
	var layer := CanvasLayer.new()
	layer.layer = -1
	world.add_child(layer)
	bg = Sprite2D.new()
	bg.texture = load("res://assets/bg.png")
	bg.centered = false
	bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	bg.region_enabled = true
	bg.region_rect = Rect2(0, 0, W, H)
	layer.add_child(bg)
	roofs.clear()
	things.clear()
	speed = 210.0
	dist = 0.0
	coins = 0
	next_x = -20.0
	last_top = 280.0
	_add_roof(700.0, 280.0, false)
	while next_x < W + 300:
		_generate()
	py = 280.0
	vy = 0.0
	runner = Sprite2D.new()
	runner.texture = tex_run
	runner.z_index = 10
	runner.offset = Vector2(0, -16)
	Fx.outline(runner, Color(0.85, 0.8, 1.0, 0.9))
	world.add_child(runner)


func _add_roof(w: float, top: float, decorate := true) -> void:
	var tile := Fx.tile(world, "res://assets/roof.png", Rect2(next_x, top, w, H - top + 32), -10)
	var shade := Fx.rect(world, Rect2(next_x, top + 16, w, H - top + 32), Color(0.05, 0.03, 0.1, 0.55), -9)
	var roof := {"x": next_x, "w": w, "top": top, "nodes": [tile, shade]}
	# a few lit windows
	for i in int(w / 60):
		var win := Fx.rect(world, Rect2(next_x + 20 + i * 60, top + 50 + (i % 2) * 40, 12, 16), Color(1, 0.85, 0.4, 0.8), -8)
		roof["nodes"].append(win)
	roofs.append(roof)
	if decorate:
		var lvl := dist / 2000.0
		var x := next_x + 120.0
		while x < next_x + w - 80.0:
			var r := randf()
			if r < 0.25 + minf(lvl * 0.05, 0.2):
				_add_thing(["chimney", "crate"].pick_random(), x, top)
				x += randf_range(160, 240)
			elif r < 0.35 + minf(lvl * 0.05, 0.15) and dist > 600:
				_add_thing("drone", x, top - 25)
				x += 200
			else:
				for c in 4:
					_add_thing("coin", x + c * 22, top - 30 - sin(c / 3.0 * PI) * 30)
				x += 160
	next_x += w


func _generate() -> void:
	var gap := randf_range(60, 90 + minf(speed - 210.0, 60.0))
	next_x += gap
	var top := clampf(last_top + randf_range(-60, 60), 200, 310)
	last_top = top
	_add_roof(randf_range(260, 520), top)


func _add_thing(kind: String, x: float, ground: float) -> void:
	var s := Fx.sprite(world, "res://assets/%s.png" % kind)
	var sz := s.texture.get_size()
	var h := sz.y
	if kind == "coin":
		s.scale = Vector2.ONE * (12.0 / sz.x)
		h = 12.0
	var y := ground - h / 2 if kind != "drone" and kind != "coin" else ground
	s.position = Vector2(x, y)
	s.z_index = 5
	var w := sz.x * s.scale.x * 0.8
	things.append({"node": s, "kind": kind, "x": x, "y": y, "w": w, "h": h * 0.85, "t": randf() * 5.0})


func _game_update(delta: float) -> void:
	speed = minf(speed + 4.0 * delta, 420.0)
	var dx := speed * delta
	dist += dx
	bg.region_rect.position.x += dx * 0.15
	next_x -= dx
	for r in roofs.duplicate():
		r["x"] -= dx
		for n in r["nodes"]:
			n.position.x -= dx
		if r["x"] + r["w"] < -50:
			for n in r["nodes"]:
				n.queue_free()
			roofs.erase(r)
	while next_x < W + 300:
		_generate()

	# runner physics
	var ground := _ground_under()
	var jump := Pad.pressed("a") or Pad.pressed("up") or Pad.pressed("click")
	if jump and (on_ground or jumps < 2):
		vy = -JUMP if on_ground else -JUMP * 0.85
		jumps = 1 if on_ground else 2
		on_ground = false
		slide_t = 0.0
		Sfx.play("jump", 1.0 if jumps == 1 else 1.3)
	var want_slide := Pad.held("down") or Pad.held("b") or Input.is_action_pressed("rclick")
	if want_slide and on_ground:
		if slide_t <= 0.0:
			Sfx.play("step", 0.6)
		slide_t = 0.2
	elif want_slide and not on_ground:
		vy += GRAVITY * delta  # fast fall
	slide_t -= delta
	var was_above := py <= ground + 1.0
	vy += GRAVITY * delta
	py += vy * delta
	on_ground = false
	if was_above and py >= ground and ground < H:
		py = ground
		vy = 0.0
		on_ground = true
		jumps = 0
	# hit the side of a taller roof
	for r in roofs:
		if PX + PW / 2 > r["x"] and PX - PW / 2 < r["x"] + 6 and py > r["top"] + 4:
			_die("Smacked into a wall at %dm." % int(dist / 20.0))
			return
	if py > H + 40:
		_die("Fell at %dm." % int(dist / 20.0))
		return

	var sliding := slide_t > 0.0 and on_ground
	var h := SLIDE_H if sliding else PH
	var me := Rect2(PX - PW / 2, py - h, PW, h)
	for t in things.duplicate():
		t["x"] -= dx
		t["t"] += delta
		var n: Sprite2D = t["node"]
		n.position.x = t["x"]
		if t["kind"] == "drone":
			n.position.y = t["y"] + sin(t["t"] * 4.0) * 4.0
		if t["x"] < -40:
			n.queue_free()
			things.erase(t)
			continue
		var box := Rect2(n.position.x - t["w"] / 2, n.position.y - t["h"] / 2, t["w"], t["h"])
		if me.intersects(box):
			if t["kind"] == "coin":
				coins += 1
				add_score(25)
				Sfx.play("coin")
				n.queue_free()
				things.erase(t)
			else:
				_die("Crashed into a %s at %dm." % [t["kind"], int(dist / 20.0)])
				return
	score = int(dist / 20.0) + coins * 25
	runner.position = Vector2(PX, py)
	runner.texture = tex_run if on_ground else tex_jump
	runner.scale = Vector2(1.2, 0.55) if sliding else Vector2.ONE
	runner.offset.y = -16 if not sliding else -14
	runner.rotation = 0.0 if on_ground else clampf(vy / 2000.0, -0.2, 0.3)
	if on_ground and not sliding:
		runner.offset.y = -16 - absf(sin(dist / 14.0)) * 2.0
		if int(dist) % 40 < 6:
			Fx.burst(world, Vector2(PX - 6, py), Color(0.5, 0.5, 0.6, 0.6), 1, 20.0, 0.3, 2.0)


func _ground_under() -> float:
	var best := INF
	for r in roofs:
		if PX + PW / 2 > r["x"] + 2 and PX - PW / 2 < r["x"] + r["w"] - 2:
			best = minf(best, r["top"])
	return best


func _die(msg: String) -> void:
	Fx.burst(world, Vector2(PX, py - 14), Color(0.8, 0.8, 1), 24, 160.0)
	shake(7)
	Pad.rumble(0.7, 0.7, 0.3)
	end_game(false, msg)
