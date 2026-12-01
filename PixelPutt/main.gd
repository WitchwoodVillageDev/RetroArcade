extends RetroGame
## Pixel Putt: nine holes of mini golf. Aim, set your power and sink the ball in as few
## strokes as you can. Sand slows the ball; water costs a stroke.

const T := 32
const OY := 24
const HOLES := [
	[2, [
		"####################",
		"####################",
		"####################",
		"##................##",
		"##.B............H.##",
		"##................##",
		"####################",
	]],
	[3, [
		"####################",
		"##.......###########",
		"##.B.....###########",
		"##.......###########",
		"##.......ss.......##",
		"##................##",
		"##########.......H.#",
		"##########.........#",
		"####################",
	]],
	[3, [
		"####################",
		"#..................#",
		"#.B......#.........#",
		"#........#.........#",
		"#....wwwww.....H...#",
		"#........#.........#",
		"#........#.........#",
		"#..................#",
		"####################",
	]],
	[3, [
		"####################",
		"#.....#.....#......#",
		"#.B...#..#..#..#...#",
		"#.....#..#..#..#...#",
		"#........#.....#.H.#",
		"#........#.....#...#",
		"####################",
	]],
	[3, [
		"####################",
		"#.........sss......#",
		"#.B......sssss.....#",
		"#.........sss......#",
		"#ww....#......#..H.#",
		"#ww....#......#....#",
		"#......wwwwwwww....#",
		"#..................#",
		"####################",
	]],
	[4, [
		"####################",
		"#.B.#..............#",
		"#...#..#######.....#",
		"#...#..#.....#..#..#",
		"#...#..#..H..#..#..#",
		"#......#.....#..#..#",
		"#......###.###..#..#",
		"#...............#..#",
		"####################",
	]],
	[3, [
		"####################",
		"#..................#",
		"#.B..#....#....#...#",
		"#......#....#......#",
		"#..#....#....#..H..#",
		"#......#....#......#",
		"#....#....#....#...#",
		"#..................#",
		"####################",
	]],
	[4, [
		"####################",
		"#wwwwwwwwwwwwwwwwww#",
		"#w.B..............w#",
		"#w.......ss.......w#",
		"#wwwwww......wwwwww#",
		"#w.......ss.......w#",
		"#w..............H.w#",
		"#wwwwwwwwwwwwwwwwww#",
		"####################",
	]],
	[5, [
		"####################",
		"#.B.....#.........##",
		"#.......#..ssss...##",
		"####....#..ssss...##",
		"#.......#.....#...##",
		"#..######.....#...##",
		"#.............#.H.##",
		"#........ww...#...##",
		"####################",
	]],
]

var hole := 0
var strokes := 0
var cells := {}  # Vector2i -> char
var ball := Vector2.ZERO
var vel := Vector2.ZERO
var last_rest := Vector2.ZERO
var cup := Vector2.ZERO
var aim := 0.0
var power := 0.0
var charging := false
var charge_dir := 1.0
var ball_node: Sprite2D
var aim_line: Line2D
var power_bar: ColorRect
var power_back: ColorRect
var card: Array = []
var sinking := false
var origin := Vector2.ZERO


func _setup() -> void:
	game_title = "PIXEL PUTT"
	tagline = "Nine holes. Fewest strokes wins. Sand slows you; water costs a stroke."
	controls = [
		"MOUSE  POINT TO AIM, FURTHER IS HARDER,",
		"CLICK TO PUTT",
		"KEYS / PAD  A D OR STICK TO AIM,",
		"HOLD SPACE / A TO CHARGE, RELEASE TO PUTT",
	]
	music_seed = 199
	music_bpm = 96.0
	show_lives = false
	lower_score_wins = true


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/rough.png", Rect2(0, 0, W, H), -20)
	Fx.tile(world, "res://assets/grass.png", Rect2(160, 230, 320, 96), -19)
	Fx.sprite(world, "res://assets/flag.png", Vector2(420, 270))
	Fx.sprite(world, "res://assets/ball.png", Vector2(220, 280))


func hud_text() -> String:
	var par: int = HOLES[hole][0]
	return "HOLE %d/9   PAR %d   SHOTS %d" % [hole + 1, par, strokes]


func _game_start() -> void:
	hole = 0
	card.clear()
	_load_hole()


func _load_hole() -> void:
	_clear_world()
	cells.clear()
	strokes = 0
	vel = Vector2.ZERO
	sinking = false
	charging = false
	var rows: Array = HOLES[hole][1]
	origin = Vector2(0, OY + (10 - rows.size()) * T / 2)
	Fx.tile(world, "res://assets/rough.png", Rect2(0, 0, W, H), -30)
	var tex := {".": "grass", "B": "grass", "H": "grass", "s": "sand", "w": "water", "#": "wall"}
	for y in rows.size():
		var r: String = rows[y]
		for x in 20:
			var ch := r[x] if x < r.length() else "#"
			if x == 0 or x == 19 or y == 0 or y == rows.size() - 1:
				if ch != "#":
					ch = "#"
			var c := Vector2i(x, y)
			cells[c] = ch
			var outside := ch == "#" and _all_walls_around(rows, x, y)
			if not outside:
				var s := Sprite2D.new()
				s.texture = load("res://assets/%s.png" % tex[ch])
				s.centered = false
				s.position = origin + Vector2(c) * T
				s.z_index = -20
				world.add_child(s)
			if ch == "B":
				ball = origin + Vector2(c) * T + Vector2(T, T) / 2
			if ch == "H":
				cup = origin + Vector2(c) * T + Vector2(T, T) / 2
	var hole_dot := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(Vector2.from_angle(TAU * i / 12) * 6.0)
	hole_dot.polygon = pts
	hole_dot.color = Color(0.05, 0.08, 0.05)
	hole_dot.position = cup
	hole_dot.z_index = -10
	world.add_child(hole_dot)
	var flag := Fx.sprite(world, "res://assets/flag.png", cup + Vector2(4, -14))
	flag.z_index = 15
	flag.modulate.a = 0.85
	ball_node = Fx.sprite(world, "res://assets/ball.png", ball)
	ball_node.scale = Vector2.ONE * (9.0 / ball_node.texture.get_width())
	ball_node.z_index = 10
	last_rest = ball
	aim = (cup - ball).angle()
	aim_line = Line2D.new()
	aim_line.width = 2.0
	aim_line.default_color = Color(1, 1, 1, 0.8)
	aim_line.z_index = 12
	world.add_child(aim_line)
	power_back = Fx.rect(world, Rect2(W - 120, H - 20, 104, 10), Color(0, 0, 0, 0.6), 30)
	power_bar = Fx.rect(world, Rect2(W - 118, H - 18, 0, 6), Color(1, 0.8, 0.2), 31)
	banner("HOLE %d  PAR %d" % [hole + 1, HOLES[hole][0]], 1.2)


func _all_walls_around(rows: Array, x: int, y: int) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var yy := y + dy
			var xx := x + dx
			if yy < 0 or yy >= rows.size() or xx < 0 or xx >= 20:
				continue
			var r: String = rows[yy]
			var ch := r[xx] if xx < r.length() else "#"
			if ch != "#":
				return false
	return true


func _cell_at(p: Vector2) -> String:
	var c := Vector2i(((p - origin) / T).floor())
	return cells.get(c, "#")


func _game_update(delta: float) -> void:
	if sinking:
		return
	if vel.length() > 0.0:
		_roll(delta)
		aim_line.hide()
		return
	aim_line.show()
	var max_pow := 520.0
	if Pad.using_mouse:
		var to := get_global_mouse_position() - ball
		aim = to.angle()
		power = clampf(to.length() / 160.0, 0.05, 1.0)
		if Pad.pressed("click"):
			_putt(power * max_pow)
	else:
		var stick := Pad.aim_stick()
		if stick.length() > 0.5:
			aim = stick.angle()
		else:
			aim += Pad.move().x * 1.8 * delta * (0.35 if Pad.held("b") else 1.0)
		if Pad.held("a"):
			if not charging:
				charging = true
				power = 0.0
				charge_dir = 1.0
			power += charge_dir * delta * 0.9
			if power >= 1.0:
				power = 1.0
				charge_dir = -1.0
			elif power <= 0.0:
				power = 0.0
				charge_dir = 1.0
		elif charging:
			charging = false
			_putt(maxf(power, 0.05) * max_pow)
	var dir := Vector2.from_angle(aim)
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(ball + dir * (12.0 + i * 8.0 * (0.4 + power)))
	aim_line.points = pts
	power_bar.size.x = 100.0 * power
	power_bar.color = Color(1, 0.8, 0.2).lerp(Color(1, 0.2, 0.2), power)


func _putt(speed: float) -> void:
	if speed < 5.0:
		return
	strokes += 1
	score += 1
	last_rest = ball
	vel = Vector2.from_angle(aim) * speed
	power = 0.0
	Sfx.play("thud", 1.6)


func _roll(delta: float) -> void:
	var steps := 4
	for i in steps:
		var dt := delta / steps
		var ground := _cell_at(ball)
		var friction := 1.4 if ground == "s" else 0.55
		vel = vel * maxf(0.0, 1.0 - friction * dt) - vel.normalized() * 18.0 * dt
		var nx := ball + Vector2(vel.x * dt, 0)
		if _cell_at(nx + Vector2(signf(vel.x) * 4.0, 0)) == "#":
			vel.x = -vel.x * 0.8
			Sfx.play("blip", 0.6)
		else:
			ball = nx
		var ny := ball + Vector2(0, vel.y * dt)
		if _cell_at(ny + Vector2(0, signf(vel.y) * 4.0)) == "#":
			vel.y = -vel.y * 0.8
			Sfx.play("blip", 0.6)
		else:
			ball = ny
		if ball.distance_to(cup) < 7.0 and vel.length() < 260.0:
			_sink()
			return
		if ball.distance_to(cup) < 12.0:
			vel += (cup - ball).normalized() * 160.0 * dt
		if _cell_at(ball) == "w":
			Fx.burst(world, ball, Color(0.4, 0.6, 1), 14, 80.0)
			Sfx.play("hit", 0.5)
			Fx.popup(world, ball, "+1 WATER", Color(0.6, 0.8, 1))
			strokes += 1
			score += 1
			ball = last_rest
			vel = Vector2.ZERO
			break
	if vel.length() < 6.0:
		vel = Vector2.ZERO
	ball_node.position = ball


func _sink() -> void:
	sinking = true
	vel = Vector2.ZERO
	ball_node.position = cup
	var t := ball_node.create_tween()
	t.tween_property(ball_node, "scale", Vector2.ZERO, 0.25)
	Sfx.play("coin")
	var par: int = HOLES[hole][0]
	var names := {-3: "ALBATROSS!", -2: "EAGLE!", -1: "BIRDIE!", 0: "PAR", 1: "BOGEY", 2: "DOUBLE BOGEY"}
	var diff := strokes - par
	var text: String = "HOLE IN ONE!" if strokes == 1 else names.get(diff, "+%d" % diff)
	banner(text, 1.4, Color(0.5, 1, 0.5) if diff <= 0 else Color(1, 0.8, 0.4))
	if diff < 0:
		Fx.burst(world, cup, Color(1, 0.9, 0.3), 30, 160.0)
	card.append(strokes)
	var r := run
	await get_tree().create_timer(1.8, false).timeout
	if r != run:
		return
	hole += 1
	if hole >= HOLES.size():
		var total_par := 0
		for h in HOLES:
			total_par += h[0]
		var d := score - total_par
		end_game(true, "%d strokes, %s par." % [score, ("%d under" % -d) if d < 0 else (("%d over" % d) if d > 0 else "even with")])
		return
	_load_hole()
