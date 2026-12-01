extends RetroGame
## Beat Lanes: hit the arrows as they reach the targets, in time with the music.
## Three songs, each faster than the last. Misses drain your groove meter.

const LANES := 4
const LANE_X := [232.0, 288.0, 344.0, 400.0]
const LANE_ROT := [-PI / 2, PI, 0.0, PI / 2]
const LANE_COLORS := [Color(1, 0.4, 0.8), Color(0.3, 0.8, 1), Color(0.4, 1, 0.4), Color(1, 0.6, 0.2)]
const TARGET_Y := 64.0
const SCROLL := 260.0
const WINDOWS := [[0.05, "PERFECT", 300], [0.1, "GREAT", 200], [0.15, "GOOD", 100]]
const SONGS := [
	{"name": "NEON STEP", "seed": 301, "bpm": 110.0, "bars": 16, "density": 0.45},
	{"name": "LASER HEART", "seed": 302, "bpm": 128.0, "bars": 20, "density": 0.6},
	{"name": "MIDNIGHT DRIVE", "seed": 303, "bpm": 144.0, "bars": 24, "density": 0.75},
]

var song := 0
var t := 0.0
var length := 0.0
var notes: Array = []  # {time, lane, node, done}
var receptors: Array[Sprite2D] = []
var combo := 0
var best_combo := 0
var groove := 1.0
var judge_label: Label
var combo_label: Label
var dancer: Sprite2D
var tex_a: Texture2D
var tex_b: Texture2D
var last_beat := -1
var groove_bar: ColorRect
var counts := {"PERFECT": 0, "GREAT": 0, "GOOD": 0, "MISS": 0}
var finishing := false
## The frame after a song is composed is long; don't let it jump the clock.
var skip_frame := false


func _setup() -> void:
	game_title = "BEAT LANES"
	tagline = "Hit each arrow as it reaches its target, on the beat."
	controls = [
		"KEYS  ARROWS OR A S W D",
		"PAD  D-PAD OR X A Y B",
		"MOUSE  CLICK IN THE ARROW'S LANE",
		"PAUSE  ESC / START",
	]
	music_seed = 300
	music_bpm = 120.0
	show_lives = false


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	var d := Fx.sprite(world, "res://assets/dancer.png", Vector2(560, 290))
	d.scale = Vector2(1.5, 1.5)


func hud_text() -> String:
	return "%s   COMBO %d" % [SONGS[song]["name"], combo]


func _game_start() -> void:
	tex_a = load("res://assets/dancer.png")
	tex_b = load("res://assets/dancer_b.png")
	song = 0
	_start_song()


func _start_song() -> void:
	_clear_world()
	finishing = false
	combo = 0
	groove = 1.0
	last_beat = -1
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	bg.modulate = Color(0.55, 0.55, 0.65)
	Fx.rect(world, Rect2(LANE_X[0] - 28, 0, LANE_X[3] - LANE_X[0] + 56, H), Color(0, 0, 0, 0.7), -40)
	receptors.clear()
	var rtex: Texture2D = load("res://assets/receptor.png")
	for i in LANES:
		var r := Sprite2D.new()
		r.texture = rtex
		r.position = Vector2(LANE_X[i], TARGET_Y)
		r.rotation = LANE_ROT[i]
		r.scale = Vector2.ONE * (40.0 / maxf(rtex.get_width(), rtex.get_height()))
		r.modulate = LANE_COLORS[i].lerp(Color.WHITE, 0.5)
		world.add_child(r)
		receptors.append(r)
		# a bright outline of the arrow shape so the target reads on any background
		var ring := Line2D.new()
		ring.points = PackedVector2Array([Vector2(0, -16), Vector2(15, 0), Vector2(6, 0), Vector2(6, 14), Vector2(-6, 14), Vector2(-6, 0), Vector2(-15, 0)])
		ring.closed = true
		ring.width = 2.0
		ring.default_color = LANE_COLORS[i]
		ring.scale = Vector2.ONE / r.scale
		r.add_child(ring)
	for i in LANES:
		Fx.rect(world, Rect2(LANE_X[i] - 1, 0, 2, H), Color(1, 1, 1, 0.08), -39)
	dancer = Fx.sprite(world, "res://assets/dancer.png", Vector2(540, 250))
	dancer.scale = Vector2(2, 2)
	dancer.modulate = Color(1, 0.8, 1)
	judge_label = Fx.label(world, "", Vector2(LANE_X[0] - 20, 150), 32)
	judge_label.z_index = 30
	combo_label = Fx.label(world, "", Vector2(LANE_X[0] + 40, 190), 16, Color(1, 0.85, 0.3))
	combo_label.z_index = 30
	Fx.rect(world, Rect2(20, 60, 14, 260), Color(0, 0, 0, 0.6), 20)
	groove_bar = Fx.rect(world, Rect2(22, 62, 10, 256), Color(0.4, 1, 0.6), 21)
	Fx.label(world, "GROOVE", Vector2(6, 324), 16).z_index = 21
	_chart()
	Sfx.stop_music()
	var s: Dictionary = SONGS[song]
	Sfx.music(s["seed"], s["bpm"], false, 8)
	t = -0.05
	skip_frame = true
	banner(s["name"], 1.6, Color(1, 0.5, 0.9))


func _chart() -> void:
	notes.clear()
	var s: Dictionary = SONGS[song]
	var rng := RandomNumberGenerator.new()
	rng.seed = s["seed"] * 7
	var beat: float = 60.0 / s["bpm"]
	var bars: int = s["bars"]
	length = bars * 4 * beat
	var lane := 0
	for b in range(4, bars * 4):  # one bar of lead-in
		for half in 2:
			var when: float = b * beat + half * beat / 2.0
			var chance: float = s["density"] if half == 0 else s["density"] * 0.45
			if b % 16 >= 14:
				chance *= 0.3
			if rng.randf() < chance:
				var step := rng.randi_range(-1, 2)
				lane = posmod(lane + (step if step != 0 else 2), LANES)
				_add_note(when, lane)
				if half == 0 and b % 8 == 0 and song > 0 and rng.randf() < 0.5:
					_add_note(when, posmod(lane + 2, LANES))


func _add_note(when: float, lane: int) -> void:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2(0, -16), Vector2(15, 0), Vector2(6, 0), Vector2(6, 14), Vector2(-6, 14), Vector2(-6, 0), Vector2(-15, 0)])
	p.color = LANE_COLORS[lane]
	p.rotation = LANE_ROT[lane]
	p.position = Vector2(LANE_X[lane], H + 40)
	var outline := Line2D.new()
	outline.points = p.polygon
	outline.closed = true
	outline.width = 2.0
	outline.default_color = Color(1, 1, 1, 0.9)
	p.add_child(outline)
	world.add_child(p)
	notes.append({"time": when, "lane": lane, "node": p, "done": false})


func _game_update(delta: float) -> void:
	if finishing:
		return
	if skip_frame:
		skip_frame = false
		return
	t += delta
	var s: Dictionary = SONGS[song]
	var beat: float = 60.0 / s["bpm"]
	var b := floori(t / beat)
	if b != last_beat and t >= 0.0:
		last_beat = b
		dancer.texture = tex_a if b % 2 == 0 else tex_b
		dancer.scale = Vector2(2.15, 1.9)
		dancer.create_tween().tween_property(dancer, "scale", Vector2(2, 2), beat * 0.5)
		for r in receptors:
			r.scale = Vector2.ONE * (40.0 / maxf(r.texture.get_width(), r.texture.get_height())) * 1.08
	for r in receptors:
		var base := 40.0 / maxf(r.texture.get_width(), r.texture.get_height())
		r.scale = r.scale.move_toward(Vector2.ONE * base, delta * 0.6)

	# input
	var hits: Array[int] = []
	if Pad.pressed("left") or Pad.pressed("x"): hits.append(0)
	if Pad.pressed("down") or Pad.pressed("a"): hits.append(1)
	if Pad.pressed("up") or Pad.pressed("y"): hits.append(2)
	if Pad.pressed("right") or Pad.pressed("b"): hits.append(3)
	if Pad.pressed("click"):
		var mx := get_global_mouse_position().x
		var best := 0
		for i in LANES:
			if absf(mx - LANE_X[i]) < absf(mx - LANE_X[best]):
				best = i
		if absf(mx - LANE_X[best]) < 40.0:
			hits.append(best)
	for lane in hits:
		_press(lane)

	# move notes, catch misses
	for n in notes:
		if n["done"]:
			continue
		var node: Polygon2D = n["node"]
		node.position.y = TARGET_Y + (n["time"] - t) * SCROLL
		if t - n["time"] > WINDOWS[2][0]:
			n["done"] = true
			_judge("MISS", n["lane"])
			node.queue_free()
	groove_bar.size.y = 256.0 * groove
	groove_bar.position.y = 62 + 256.0 * (1.0 - groove)
	groove_bar.color = Color(0.4, 1, 0.6) if groove > 0.3 else Color(1, 0.3, 0.3)
	if groove <= 0.0:
		end_game(false, "Lost the groove in %s." % s["name"])
		return
	if t > length + 1.0:
		_song_done()


func _press(lane: int) -> void:
	var r := receptors[lane]
	r.modulate = Color.WHITE
	r.create_tween().tween_property(r, "modulate", LANE_COLORS[lane].lerp(Color.WHITE, 0.5), 0.15)
	var best: Dictionary = {}
	for n in notes:
		if n["done"] or n["lane"] != lane:
			continue
		var off: float = absf(n["time"] - t)
		if off <= WINDOWS[2][0] and (best.is_empty() or off < absf(best["time"] - t)):
			best = n
	if best.is_empty():
		return
	var off: float = absf(best["time"] - t)
	best["done"] = true
	best["node"].queue_free()
	for w in WINDOWS:
		if off <= w[0]:
			_judge(w[1], lane, w[2])
			return


func _judge(name: String, lane: int, pts := 0) -> void:
	counts[name] = counts.get(name, 0) + 1
	judge_label.text = name
	judge_label.position.x = (LANE_X[0] + LANE_X[3]) / 2 - name.length() * 12
	var colors := {"PERFECT": Color(1, 0.9, 0.3), "GREAT": Color(0.4, 1, 0.5), "GOOD": Color(0.4, 0.8, 1), "MISS": Color(1, 0.3, 0.3)}
	judge_label.add_theme_color_override("font_color", colors[name])
	judge_label.scale = Vector2(1.2, 1.2)
	judge_label.create_tween().tween_property(judge_label, "scale", Vector2.ONE, 0.1)
	if name == "MISS":
		combo = 0
		groove = maxf(0.0, groove - 0.08)
		Sfx.play("back", 0.7)
	else:
		combo += 1
		best_combo = maxi(best_combo, combo)
		groove = minf(1.0, groove + 0.02)
		add_score(pts * (1 + combo / 10))
		Fx.burst(world, Vector2(LANE_X[lane], TARGET_Y), LANE_COLORS[lane], 10, 120.0, 0.35)
	combo_label.text = "%d COMBO" % combo if combo >= 5 else ""


func _song_done() -> void:
	finishing = true
	add_score(int(groove * 2000))
	var r := run
	Sfx.stop_music()
	if song >= SONGS.size() - 1:
		end_game(true, "Best combo %d.  Perfect %d  Great %d  Good %d  Miss %d" % [best_combo, counts["PERFECT"], counts["GREAT"], counts["GOOD"], counts["MISS"]])
		return
	banner("SONG CLEAR!", 1.8)
	Sfx.play("win")
	await get_tree().create_timer(2.2, false).timeout
	if r != run:
		return
	song += 1
	_start_song()
