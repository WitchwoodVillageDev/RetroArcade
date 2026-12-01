extends RetroGame
## Iron Fists: a one-on-one fighting game. Win best-of-three rounds against three
## ever-tougher rivals.

const FLOOR := 318.0
const SCALE := 1.6
const GRAVITY := 1500.0
const MOVES := {
	"punch": {"start": 0.07, "active": 0.1, "recover": 0.18, "reach": 58.0, "dmg": 6, "stun": 0.25},
	"kick": {"start": 0.14, "active": 0.12, "recover": 0.28, "reach": 74.0, "dmg": 10, "stun": 0.35},
	"special": {"start": 0.18, "active": 0.05, "recover": 0.35, "reach": 0.0, "dmg": 14, "stun": 0.45},
}
const RIVALS := [
	{"name": "BRICK", "tint": Color(1, 1, 1), "skill": 0.35},
	{"name": "VOLT", "tint": Color(1, 0.85, 0.5), "skill": 0.6},
	{"name": "STORM", "tint": Color(0.75, 0.75, 1.15), "skill": 0.85},
]

var p1: Dictionary
var p2: Dictionary
var fireballs: Array = []  # {node, x, dir, owner}
var rival := 0
var round_no := 1
var wins := [0, 0]
var phase := "intro"  # intro, fight, over
var phase_t := 0.0
var round_time := 60.0
var ai_t := 0.0
var bars: Array = []
var texts: Array = []


func _setup() -> void:
	game_title = "IRON FISTS"
	tagline = "Defeat three rivals. Best of three rounds each."
	controls = [
		"MOVE  A D / STICK    JUMP  W",
		"BLOCK  HOLD S / Q / LB",
		"PUNCH  SPACE / CLICK / A",
		"KICK  K / RIGHT CLICK / B",
		"BLAST (FULL METER)  C / E / X / RB",
	]
	music_seed = 121
	music_bpm = 152.0
	music_minor = true
	show_lives = false


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	var a := Fx.sprite(world, "res://assets/a_idle.png", Vector2(110, 270))
	a.scale = Vector2(SCALE, SCALE)
	var b := Fx.sprite(world, "res://assets/b_idle.png", Vector2(530, 270))
	b.scale = Vector2(SCALE, SCALE)
	b.flip_h = true


func hud_text() -> String:
	return ""


func _game_start() -> void:
	rival = 0
	_start_match()


func _start_match() -> void:
	wins = [0, 0]
	round_no = 1
	_start_round()


func _start_round() -> void:
	_clear_world()
	fireballs.clear()
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	p1 = _fighter("a", 180.0, false)
	p2 = _fighter("b", 460.0, true)
	p2["node"].modulate = RIVALS[rival]["tint"]
	bars.clear()
	texts.clear()
	for i in 2:
		var x := 20 if i == 0 else W - 270
		Fx.rect(world, Rect2(x - 2, 22, 254, 14), Color(0, 0, 0, 0.7), 40)
		var bar := Fx.rect(world, Rect2(x, 24, 250, 10), Color(1, 0.85, 0.2), 41)
		Fx.rect(world, Rect2(x - 2, 40, 104, 6), Color(0, 0, 0, 0.7), 40)
		var meter := Fx.rect(world, Rect2(x, 41, 0, 4), Color(0.3, 1, 0.6), 41)
		bars.append([bar, meter, x])
		var name: String = "MEI" if i == 0 else RIVALS[rival]["name"]
		var l := Fx.label(world, name, Vector2(x if i == 0 else x + 250 - name.length() * 12, 46), 16)
		l.z_index = 41
	texts.append(Fx.label(world, "", Vector2(W / 2 - 20, 20), 16))
	texts[0].z_index = 41
	texts.append(Fx.label(world, "RIVAL %d/3   ROUND %d" % [rival + 1, round_no], Vector2(W / 2 - 80, 50), 16, Color(0.8, 0.8, 0.9)))
	texts[1].z_index = 41
	texts.append(Fx.label(world, "%s  WINS  %s" % ["*".repeat(wins[0]), "*".repeat(wins[1])], Vector2(W / 2 - 60, 68), 16, Color(1, 0.85, 0.3)))
	texts[2].z_index = 41
	round_time = 60.0
	phase = "intro"
	phase_t = 1.6
	banner("ROUND %d" % round_no, 1.0)


func _fighter(prefix: String, x: float, cpu: bool) -> Dictionary:
	var tex := {}
	for k in ["idle", "punch", "kick", "block", "hit", "special"]:
		tex[k] = load("res://assets/%s_%s.png" % [prefix, k])
	var s := Sprite2D.new()
	s.texture = tex["idle"]
	s.scale = Vector2(SCALE, SCALE)
	s.offset = Vector2(0, -32)
	s.z_index = 10
	world.add_child(s)
	return {"node": s, "tex": tex, "x": x, "y": FLOOR, "vy": 0.0, "vx": 0.0, "face": 1.0, "hp": 100, "state": "idle", "t": 0.0,
		"hit_done": false, "meter": 0.0, "cpu": cpu, "move": "", "fire_cd": 0.0}


# --- Frame -----------------------------------------------------------------------------

func _game_update(delta: float) -> void:
	phase_t -= delta
	if phase == "intro":
		if phase_t <= 0.0:
			phase = "fight"
			banner("FIGHT!", 0.6, Color(1, 0.3, 0.3))
			Sfx.play("power")
	elif phase == "fight":
		round_time -= delta
		_player_input(p1)
		_ai(p2, delta)
		if round_time <= 0.0:
			_end_round(0 if p1["hp"] >= p2["hp"] else 1, "TIME!")
	elif phase == "over" and phase_t <= 0.0:
		_after_round()
		return
	for f in [p1, p2]:
		_step(f, p2 if f == p1 else p1, delta)
	_update_fireballs(delta)
	# keep fighters apart
	var gap: float = p2["x"] - p1["x"]
	if absf(gap) < 40.0 and absf(p1["y"] - p2["y"]) < 60.0:
		var push := (40.0 - absf(gap)) / 2 * signf(gap if gap != 0.0 else 1.0)
		p1["x"] -= push
		p2["x"] += push
	for f in [p1, p2]:
		f["x"] = clampf(f["x"], 40.0, W - 40.0)
	_draw_fighters()


func _player_input(f: Dictionary) -> void:
	if f["state"] in ["punch", "kick", "special", "hit", "ko"]:
		return
	var mv := Pad.move()
	var blocking: bool = Pad.held("lb") or (mv.y > 0.6 and f["y"] >= FLOOR)
	if Pad.pressed("a") or Pad.pressed("click"):
		_attack(f, "punch")
	elif Pad.pressed("b") or Pad.pressed("rclick"):
		_attack(f, "kick")
	elif Pad.pressed("x") or Pad.pressed("y") or Pad.pressed("rb"):
		_attack(f, "special")
	elif blocking:
		f["state"] = "block"
		f["vx"] = 0.0
	else:
		f["state"] = "walk" if absf(mv.x) > 0.3 else "idle"
		f["vx"] = mv.x * 170.0
		if Pad.pressed("up") and f["y"] >= FLOOR:
			f["vy"] = -560.0
			Sfx.play("jump", 0.8)


func _ai(f: Dictionary, delta: float) -> void:
	if f["state"] in ["punch", "kick", "special", "hit", "ko"]:
		return
	ai_t -= delta
	var skill: float = RIVALS[rival]["skill"]
	var dist: float = absf(p1["x"] - f["x"])
	var threat: bool = p1["state"] in ["punch", "kick"] and dist < 90.0
	if threat and randf() < skill * 0.12:
		f["state"] = "block"
		f["vx"] = 0.0
		ai_t = 0.25
		return
	if ai_t > 0.0:
		return
	ai_t = lerpf(0.45, 0.15, skill) + randf() * 0.2
	var r := randf()
	if dist > 140.0:
		if f["meter"] >= 100.0 and r < 0.4:
			_attack(f, "special")
		else:
			f["state"] = "walk"
			f["vx"] = signf(p1["x"] - f["x"]) * 140.0
	elif dist > 70.0:
		if r < 0.35 + skill * 0.2:
			_attack(f, "kick")
		elif r < 0.7:
			f["state"] = "walk"
			f["vx"] = signf(p1["x"] - f["x"]) * 140.0
		else:
			f["state"] = "idle"
			f["vx"] = 0.0
	else:
		if r < 0.45 + skill * 0.2:
			_attack(f, "punch")
		elif r < 0.7:
			_attack(f, "kick")
		elif r < 0.85:
			f["state"] = "block"
			f["vx"] = 0.0
		else:
			f["state"] = "walk"
			f["vx"] = -signf(p1["x"] - f["x"]) * 120.0
			if randf() < 0.3 and f["y"] >= FLOOR:
				f["vy"] = -540.0


func _attack(f: Dictionary, move: String) -> void:
	if move == "special":
		if f["meter"] < 100.0:
			Sfx.play("back", 0.7)
			return
		f["meter"] = 0.0
	f["state"] = move
	f["move"] = move
	f["t"] = 0.0
	f["hit_done"] = false
	f["vx"] = 0.0
	Sfx.play("shoot", 0.6 if move == "kick" else 0.9)


func _step(f: Dictionary, other: Dictionary, delta: float) -> void:
	f["t"] += delta
	if f["state"] != "ko":
		f["face"] = signf(other["x"] - f["x"]) if other["x"] != f["x"] else f["face"]
	if f["state"] in ["punch", "kick", "special"]:
		var m: Dictionary = MOVES[f["state"]]
		if not f["hit_done"] and f["t"] >= m["start"]:
			f["hit_done"] = true
			if f["state"] == "special":
				_fireball(f)
			else:
				var dist: float = (other["x"] - f["x"]) * f["face"]
				if dist > 0.0 and dist < m["reach"] and absf(other["y"] - f["y"]) < 70.0:
					_land(f, other, m)
		if f["t"] >= m["start"] + m["active"] + m["recover"]:
			f["state"] = "idle"
	elif f["state"] == "hit":
		if f["t"] >= f["stun"]:
			f["state"] = "idle"
	elif f["state"] == "block" and f["cpu"] and f["t"] > 0.4:
		f["state"] = "idle"
	if f["state"] == "block" and not f["cpu"]:
		f["t"] = 0.0
	var vx: float = f["vx"] if f["state"] in ["walk", "idle"] or f["y"] < FLOOR else 0.0
	if f["state"] == "hit" or f["state"] == "ko":
		vx = f["vx"]
		f["vx"] = move_toward(f["vx"], 0.0, 600.0 * delta)
	f["x"] += vx * delta
	f["vy"] += GRAVITY * delta
	f["y"] = minf(f["y"] + f["vy"] * delta, FLOOR)
	if f["y"] >= FLOOR:
		f["vy"] = 0.0
	f["fire_cd"] -= delta


func _land(att: Dictionary, def: Dictionary, m: Dictionary) -> void:
	var blocked: bool = def["state"] == "block" and def["face"] == -att["face"]
	var dmg: int = m["dmg"]
	if blocked:
		dmg = maxi(1, dmg / 5)
		Sfx.play("thud", 1.5)
		def["vx"] = att["face"] * 120.0
		Fx.burst(world, Vector2(def["x"], def["y"] - 60), Color(0.6, 0.8, 1), 6, 80.0, 0.3)
	else:
		def["state"] = "hit"
		def["t"] = 0.0
		def["stun"] = m["stun"]
		def["vx"] = att["face"] * 220.0
		Sfx.play("hit")
		shake(3.0 + dmg * 0.3)
		Fx.burst(world, Vector2(def["x"] - att["face"] * 10, def["y"] - 60), Color(1, 0.9, 0.5), 10, 120.0, 0.3)
		if def == p1:
			Pad.rumble(0.5, 0.5, 0.15)
	def["hp"] = maxi(0, def["hp"] - dmg)
	att["meter"] = minf(100.0, att["meter"] + dmg * 2.0)
	def["meter"] = minf(100.0, def["meter"] + dmg * 1.0)
	if att == p1:
		add_score(dmg * 10)
	if def["hp"] <= 0 and phase == "fight":
		def["state"] = "ko"
		def["vx"] = att["face"] * 300.0
		def["vy"] = -300.0
		_end_round(0 if att == p1 else 1, "K.O.!")


func _fireball(f: Dictionary) -> void:
	var s := Fx.sprite(world, "res://assets/fireball.png", Vector2(f["x"] + f["face"] * 50, f["y"] - 55))
	s.flip_h = f["face"] < 0
	s.scale = Vector2(1.5, 1.5)
	s.modulate = Color(0.5, 1.4, 0.6) if f == p1 else Color(1, 1, 1)
	s.z_index = 15
	fireballs.append({"node": s, "x": s.position.x, "dir": f["face"], "owner": f})
	Sfx.play("power", 0.8)


func _update_fireballs(delta: float) -> void:
	for b in fireballs.duplicate():
		b["x"] += b["dir"] * 320.0 * delta
		var n: Sprite2D = b["node"]
		n.position.x = b["x"]
		var target: Dictionary = p2 if b["owner"] == p1 else p1
		var dead: bool = b["x"] < -40 or b["x"] > W + 40
		if not dead and absf(target["x"] - b["x"]) < 30.0 and target["y"] > FLOOR - 70 and target["state"] != "ko":
			_land(b["owner"], target, MOVES["special"])
			dead = true
		if dead:
			n.queue_free()
			fireballs.erase(b)


func _end_round(winner: int, text: String) -> void:
	phase = "over"
	phase_t = 2.2
	wins[winner] += 1
	banner(text, 1.4, Color(1, 0.3, 0.3))
	Sfx.play("boom")
	shake(8.0)
	if winner == 0:
		add_score(500 + p1["hp"] * 10 + int(round_time) * 10)


func _after_round() -> void:
	if wins[0] >= 2:
		rival += 1
		add_score(2000)
		if rival >= RIVALS.size():
			end_game(true, "Champion of the Iron Fists!")
			return
		banner("NEXT RIVAL!", 1.2)
		_start_match()
	elif wins[1] >= 2:
		end_game(false, "Defeated by %s." % RIVALS[rival]["name"])
	else:
		round_no += 1
		_start_round()


func _draw_fighters() -> void:
	for f in [p1, p2]:
		var s: Sprite2D = f["node"]
		var key := "idle"
		match f["state"]:
			"punch", "kick", "special":
				key = f["state"] if f["t"] >= MOVES[f["state"]]["start"] * 0.5 else "idle"
			"block": key = "block"
			"hit", "ko": key = "hit"
			_: key = "kick" if f["y"] < FLOOR - 30 else "idle"
		s.texture = f["tex"][key]
		s.flip_h = f["face"] < 0
		var bob := 0.0
		if f["state"] == "walk":
			bob = absf(sin(f["t"] * 12.0 + Time.get_ticks_msec() / 90.0)) * 3.0
		elif f["state"] == "idle":
			bob = sin(Time.get_ticks_msec() / 220.0) * 1.5
		s.position = Vector2(f["x"], f["y"] - bob)
		s.rotation = (PI / 2 * -f["face"] * minf(1.0, f["t"] * 3.0)) if f["state"] == "ko" else 0.0
	for i in 2:
		var f: Dictionary = p1 if i == 0 else p2
		var bar: ColorRect = bars[i][0]
		var w: float = 250.0 * f["hp"] / 100.0
		bar.size.x = w
		bar.position.x = bars[i][2] if i == 0 else bars[i][2] + 250.0 - w
		bar.color = Color(1, 0.85, 0.2) if f["hp"] > 30 else Color(1, 0.3, 0.2)
		var meter: ColorRect = bars[i][1]
		meter.size.x = f["meter"]
		meter.position.x = bars[i][2] if i == 0 else bars[i][2] + 150.0 + (100.0 - f["meter"])
		meter.color = Color(0.3, 1, 0.6) if f["meter"] < 100.0 else Color(1, 1, 1) if int(Time.get_ticks_msec() / 120) % 2 == 0 else Color(0.3, 1, 0.6)
	texts[0].text = str(ceili(maxf(round_time, 0.0)))
