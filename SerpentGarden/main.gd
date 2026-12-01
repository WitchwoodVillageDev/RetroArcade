extends RetroGame
## Serpent Garden: steer the snake to eat apples and grow. Don't bite yourself, the
## hedge or the rocks that appear as you grow. Golden apples are worth five.

const C := 16
const GW := 40
const GH := 20
const OY := 24

var body: Array[Vector2i] = []
var dir := Vector2i.RIGHT
var queued: Array[Vector2i] = []
var grow := 0
var tick := 0.0
var interval := 0.13
var apple := Vector2i.ZERO
var golden := Vector2i(-1, -1)
var golden_time := 0.0
var rocks := {}
var eaten := 0
var segs: Array[Sprite2D] = []
var head: Sprite2D
var apple_node: Sprite2D
var golden_node: Sprite2D
var body_tex: Texture2D


func _setup() -> void:
	game_title = "SERPENT GARDEN"
	tagline = "Eat apples, grow long, and don't bite your own tail."
	controls = [
		"STEER  WASD / ARROWS / LEFT STICK",
		"MOUSE  TURNS TOWARD THE POINTER",
		"PAUSE  ESC / START",
	]
	music_seed = 88
	music_bpm = 128.0
	start_lives = 1
	show_lives = false


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/grass.png", Rect2(0, 0, W, H), -20)


func hud_text() -> String:
	return "LENGTH %d" % body.size()


func _game_start() -> void:
	body_tex = load("res://assets/body.png")
	Fx.tile(world, "res://assets/grass.png", Rect2(0, OY, W, GH * C), -20)
	# hedge border
	for x in GW:
		for y in GH:
			if x == 0 or y == 0 or x == GW - 1 or y == GH - 1:
				var r := Fx.rect(world, Rect2(x * C, OY + y * C, C, C), Color(0.12, 0.35, 0.15), -10)
				r.color = Color(0.12, 0.35, 0.15) if (x + y) % 2 == 0 else Color(0.1, 0.3, 0.13)
	body.clear()
	segs.clear()
	rocks.clear()
	for i in 4:
		body.append(Vector2i(8 - i, GH / 2))
	dir = Vector2i.RIGHT
	queued.clear()
	grow = 0
	eaten = 0
	interval = 0.13
	golden = Vector2i(-1, -1)
	head = _sprite("res://assets/head.png")
	head.z_index = 5
	apple_node = _sprite("res://assets/apple.png")
	golden_node = _sprite("res://assets/golden.png")
	golden_node.hide()
	_place_apple()
	_refresh()


func _sprite(path: String) -> Sprite2D:
	var s := Fx.sprite(world, path)
	var sz := s.texture.get_size()
	s.scale = Vector2.ONE * (C / maxf(sz.x, sz.y))
	return s


func _pos(c: Vector2i) -> Vector2:
	return Vector2(c.x * C + C / 2, OY + c.y * C + C / 2)


func _free_cell() -> Vector2i:
	while true:
		var c := Vector2i(randi_range(1, GW - 2), randi_range(1, GH - 2))
		if not body.has(c) and not rocks.has(c) and c != apple and c != golden and c.distance_to(body[0]) > 3:
			return c
	return Vector2i(1, 1)


func _place_apple() -> void:
	apple = _free_cell()
	apple_node.position = _pos(apple)


func _game_update(delta: float) -> void:
	var last: Vector2i = queued.back() if not queued.is_empty() else dir
	var want := Pad.step_once()
	if want == Vector2i.ZERO:
		var mv := Pad.move()
		if mv.length() > 0.6:
			want = Vector2i(int(signf(mv.x)), 0) if absf(mv.x) > absf(mv.y) else Vector2i(0, int(signf(mv.y)))
	if want == Vector2i.ZERO and Pad.using_mouse:
		var to := get_global_mouse_position() - _pos(body[0])
		if to.length() > C:
			if last.x != 0 and absf(to.y) > C * 0.6:
				want = Vector2i(0, int(signf(to.y)))
			elif last.y != 0 and absf(to.x) > C * 0.6:
				want = Vector2i(int(signf(to.x)), 0)
	if want != Vector2i.ZERO and want != last and want != -last and queued.size() < 2:
		queued.append(want)

	if golden.x >= 0:
		golden_time -= delta
		golden_node.modulate.a = 1.0 if golden_time > 2.0 or int(golden_time * 8) % 2 == 0 else 0.3
		if golden_time <= 0.0:
			golden = Vector2i(-1, -1)
			golden_node.hide()

	tick -= delta
	if tick > 0.0:
		return
	tick = interval
	if not queued.is_empty():
		dir = queued.pop_front()
	var next := body[0] + dir
	var hit_self := body.slice(0, body.size() - (0 if grow > 0 else 1)).has(next)
	if next.x <= 0 or next.y <= 0 or next.x >= GW - 1 or next.y >= GH - 1 or rocks.has(next) or hit_self:
		Fx.burst(world, _pos(body[0]), Color(0.4, 1, 0.4), 24, 140.0)
		shake(6)
		end_game(false, "Your serpent grew to %d." % body.size())
		return
	body.push_front(next)
	if grow > 0:
		grow -= 1
	else:
		body.pop_back()
	if next == apple:
		eaten += 1
		grow += 1
		add_score(10, _pos(next))
		Sfx.play("coin")
		Fx.burst(world, _pos(next), Color(1, 0.3, 0.3), 8, 60.0)
		interval = maxf(0.06, interval - 0.002)
		_place_apple()
		if eaten % 5 == 0:
			var r := _free_cell()
			rocks[r] = true
			var rs := _sprite("res://assets/rock.png")
			rs.position = _pos(r)
		if randf() < 0.25 and golden.x < 0:
			golden = _free_cell()
			golden_time = 6.0
			golden_node.position = _pos(golden)
			golden_node.show()
	elif next == golden:
		grow += 3
		add_score(50, _pos(next))
		Sfx.play("power")
		Fx.burst(world, _pos(next), Color(1, 0.85, 0.2), 14, 90.0)
		golden = Vector2i(-1, -1)
		golden_node.hide()
	else:
		Sfx.play("step", 1.5)
	_refresh()


func _refresh() -> void:
	while segs.size() < body.size() - 1:
		var s := _sprite("res://assets/body.png")
		segs.append(s)
	while segs.size() > body.size() - 1:
		segs.pop_back().queue_free()
	head.position = _pos(body[0])
	head.rotation = Vector2(dir).angle()
	for i in segs.size():
		segs[i].position = _pos(body[i + 1])
		var shade := 1.0 - 0.4 * float(i) / maxf(1.0, segs.size())
		segs[i].modulate = Color(shade, shade, shade)
	apple_node.scale = Vector2.ONE * (C / maxf(apple_node.texture.get_width(), apple_node.texture.get_height())) * (1.0 + sin(Time.get_ticks_msec() / 150.0) * 0.08)
