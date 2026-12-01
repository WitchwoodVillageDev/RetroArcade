extends RetroGame
## Bastion Path: build towers beside the road to stop fifteen waves of raiders before
## they reach the castle.

const T := 32
const GW := 20
const GH := 10
const OY := 8
const WAVES := 15
const PATH := [Vector2i(-1, 2), Vector2i(4, 2), Vector2i(4, 7), Vector2i(9, 7), Vector2i(9, 2), Vector2i(14, 2), Vector2i(14, 7), Vector2i(18, 7)]
const TOWERS := {
	"arrow": {"cost": 50, "range": 96.0, "rate": 0.55, "dmg": 2.0, "splash": 0.0, "slow": 0.0, "color": Color(1, 0.95, 0.6)},
	"cannon": {"cost": 90, "range": 84.0, "rate": 1.4, "dmg": 5.0, "splash": 42.0, "slow": 0.0, "color": Color(0.3, 0.3, 0.3)},
	"frost": {"cost": 70, "range": 76.0, "rate": 1.0, "dmg": 1.0, "splash": 30.0, "slow": 1.6, "color": Color(0.5, 0.85, 1)},
}
const ORDER := ["arrow", "cannon", "frost"]
const FOES := {
	"goblin": {"hp": 6.0, "speed": 48.0, "gold": 6},
	"wolf": {"hp": 4.0, "speed": 80.0, "gold": 5},
	"orc": {"hp": 22.0, "speed": 30.0, "gold": 14},
}

var path_pts: PackedVector2Array = []
var path_len := 0.0
var road := {}  # Vector2i -> true
var towers := {}  # Vector2i -> {kind, level, node, cd}
var foes: Array = []  # {node, kind, hp, max, dist, slow, bar}
var bullets: Array = []  # {node, target, pos, tower}
var gold := 0
var wave := 0
var spawn_queue: Array = []
var spawn_timer := 0.0
var break_timer := 0.0
var choice := 0
var cursor := Vector2i(6, 4)
var cursor_box: Line2D
var range_ring: Line2D
var bar_icons: Array = []
var info: Label


func _setup() -> void:
	game_title = "BASTION PATH"
	tagline = "Build towers along the road. Survive fifteen waves."
	controls = [
		"CURSOR  MOUSE / WASD / LEFT STICK",
		"TOWER TYPE  Q E / LB RB / CLICK THE BAR",
		"BUILD, UPGRADE  CLICK / SPACE / A",
		"SELL  RIGHT CLICK / X / B",
		"NEXT WAVE NOW  N / Y      PAUSE  ESC",
	]
	music_seed = 77
	music_bpm = 120.0
	start_lives = 20


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/grass.png", Rect2(0, 0, W, H), -20)
	var c := Fx.sprite(world, "res://assets/castle.png", Vector2(560, 290))
	c.scale = Vector2(1.5, 1.5)


func hud_text() -> String:
	return "GOLD %d   WAVE %d/%d" % [gold, wave, WAVES]


func _game_start() -> void:
	gold = 160
	wave = 0
	choice = 0
	towers.clear()
	foes.clear()
	bullets.clear()
	road.clear()
	spawn_queue.clear()
	break_timer = 10.0
	Fx.tile(world, "res://assets/grass.png", Rect2(0, OY, GW * T, GH * T), -20)
	path_pts = PackedVector2Array()
	for i in PATH.size():
		path_pts.append(_center(PATH[i]))
		if i > 0:
			var a: Vector2i = PATH[i - 1]
			var b: Vector2i = PATH[i]
			var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
			var c := a
			while true:
				if c.x >= 0:
					road[c] = true
				if c == b:
					break
				c += step
	path_len = 0.0
	for i in range(1, path_pts.size()):
		path_len += path_pts[i - 1].distance_to(path_pts[i])
	var path_tex: Texture2D = load("res://assets/path.png")
	for c in road:
		var s := Sprite2D.new()
		s.texture = path_tex
		s.centered = false
		s.position = Vector2(c.x * T, OY + c.y * T)
		s.z_index = -15
		world.add_child(s)
	var castle := Fx.sprite(world, "res://assets/castle.png", _center(Vector2i(19, 7)) + Vector2(-4, -12))
	castle.z_index = 5
	# tower bar
	Fx.rect(world, Rect2(0, OY + GH * T, W, H - OY - GH * T), Color(0.1, 0.08, 0.06, 0.9), 30)
	bar_icons.clear()
	for i in ORDER.size():
		var k: String = ORDER[i]
		var x := 20 + i * 110
		var icon := Fx.sprite(world, "res://assets/tower_%s.png" % k, Vector2(x + 10, OY + GH * T + 15))
		icon.scale = Vector2.ONE * 0.7
		icon.z_index = 31
		var l := Fx.label(world, "%d" % TOWERS[k]["cost"], Vector2(x + 26, OY + GH * T + 4), 16, Color(1, 0.85, 0.3))
		l.z_index = 31
		bar_icons.append([icon, l, Rect2(x - 4, OY + GH * T, 104, 30)])
	info = Fx.label(world, "", Vector2(350, OY + GH * T + 4), 16)
	info.z_index = 31
	cursor_box = Line2D.new()
	for p in [Vector2(0, 0), Vector2(T, 0), Vector2(T, T), Vector2(0, T)]:
		cursor_box.add_point(p)
	cursor_box.closed = true
	cursor_box.width = 2.0
	cursor_box.z_index = 25
	world.add_child(cursor_box)
	range_ring = Line2D.new()
	for i in 33:
		range_ring.add_point(Vector2.from_angle(TAU * i / 32))
	range_ring.width = 1.0
	range_ring.default_color = Color(1, 1, 1, 0.5)
	range_ring.z_index = 24
	world.add_child(range_ring)
	banner("GET READY")


func _center(c: Vector2i) -> Vector2:
	return Vector2(c.x * T + T / 2, OY + c.y * T + T / 2)


func _point_at(d: float) -> Vector2:
	for i in range(1, path_pts.size()):
		var seg := path_pts[i - 1].distance_to(path_pts[i])
		if d <= seg:
			return path_pts[i - 1].lerp(path_pts[i], d / seg)
		d -= seg
	return path_pts[path_pts.size() - 1]


# --- Waves -----------------------------------------------------------------------------

func _start_wave() -> void:
	wave += 1
	spawn_queue.clear()
	var count := 6 + wave * 2
	for i in count:
		var kind := "goblin"
		if wave >= 3 and i % 4 == 3:
			kind = "wolf"
		if wave >= 5 and i % 5 == 4:
			kind = "orc"
		spawn_queue.append(kind)
	if wave % 5 == 0:
		for i in wave / 5 * 2:
			spawn_queue.append("orc")
	spawn_timer = 0.0
	banner("WAVE %d" % wave, 1.0)
	Sfx.play("power", 0.7)


func _spawn(kind: String) -> void:
	var s := Fx.sprite(world, "res://assets/%s.png" % kind, path_pts[0])
	s.z_index = 10
	var hp: float = FOES[kind]["hp"] * (1.0 + (wave - 1) * 0.28)
	var bar := ColorRect.new()
	bar.size = Vector2(18, 2)
	bar.position = Vector2(-9, -16)
	bar.color = Color(0.3, 1, 0.3)
	s.add_child(bar)
	foes.append({"node": s, "kind": kind, "hp": hp, "max": hp, "dist": 0.0, "slow": 0.0, "bar": bar})


# --- Play ------------------------------------------------------------------------------

func _game_update(delta: float) -> void:
	_input_cursor()
	# waves
	if spawn_queue.is_empty() and foes.is_empty():
		if wave >= WAVES:
			add_score(lives * 100 + gold)
			end_game(true, "The castle stands! %d lives left." % lives)
			return
		break_timer -= delta
		if Pad.pressed("y") or _n_pressed():
			break_timer = 0.0
		if break_timer <= 0.0:
			_start_wave()
			break_timer = 8.0
	elif not spawn_queue.is_empty():
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = maxf(0.35, 0.9 - wave * 0.03)
			_spawn(spawn_queue.pop_front())
	# foes
	for f in foes.duplicate():
		var n: Sprite2D = f["node"]
		var sp: float = FOES[f["kind"]]["speed"] * (0.45 if f["slow"] > 0.0 else 1.0)
		f["slow"] = maxf(0.0, f["slow"] - delta)
		f["dist"] += sp * delta
		var p := _point_at(f["dist"])
		n.flip_h = p.x < n.position.x
		n.position = p
		n.modulate = Color(0.6, 0.85, 1.3) if f["slow"] > 0.0 else Color.WHITE
		if f["dist"] >= path_len:
			foes.erase(f)
			n.queue_free()
			shake(4)
			Sfx.play("hurt")
			lives -= 1
			if lives <= 0:
				end_game(false, "The castle fell on wave %d." % wave)
				return
	# towers
	for c in towers:
		var t: Dictionary = towers[c]
		t["cd"] -= delta
		if t["cd"] > 0.0:
			continue
		var spec: Dictionary = TOWERS[t["kind"]]
		var rng: float = spec["range"] * (1.0 + 0.15 * (t["level"] - 1))
		var best: Dictionary = {}
		for f in foes:
			if f["node"].position.distance_to(_center(c)) <= rng and (best.is_empty() or f["dist"] > best["dist"]):
				best = f
		if not best.is_empty():
			t["cd"] = spec["rate"] / (1.0 + 0.25 * (t["level"] - 1))
			_fire(c, t, best)
	_update_bullets(delta)


var _n_was := false


## N on the keyboard, on the frame it goes down.
func _n_pressed() -> bool:
	var down := Input.is_physical_key_pressed(KEY_N)
	var edge := down and not _n_was
	_n_was = down
	return edge


func _input_cursor() -> void:
	var m := get_global_mouse_position()
	if Pad.using_mouse:
		var c := Vector2i(floori(m.x / T), floori((m.y - OY) / T))
		if c.x >= 0 and c.x < GW and c.y >= 0 and c.y < GH:
			cursor = c
	var d := Pad.step()
	if d != Vector2i.ZERO:
		cursor = Vector2i(clampi(cursor.x + d.x, 0, GW - 1), clampi(cursor.y + d.y, 0, GH - 1))
	if Pad.pressed("lb"):
		choice = posmod(choice - 1, ORDER.size())
		Sfx.play("blip")
	if Pad.pressed("rb"):
		choice = posmod(choice + 1, ORDER.size())
		Sfx.play("blip")
	var on_bar := false
	for i in bar_icons.size():
		var r: Rect2 = bar_icons[i][2]
		if r.has_point(m):
			on_bar = true
			if Pad.pressed("click"):
				choice = i
				Sfx.play("select")
		bar_icons[i][0].modulate = Color.WHITE if i == choice else Color(0.5, 0.5, 0.5)
		bar_icons[i][1].modulate = Color.WHITE if gold >= TOWERS[ORDER[i]]["cost"] else Color(1, 0.4, 0.4)
	var clicked := Pad.pressed("click") and not on_bar and Pad.using_mouse
	if Pad.pressed("a") or clicked:
		_build_or_upgrade()
	if Pad.pressed("b") or Pad.pressed("x") or (Pad.pressed("rclick") and not on_bar):
		_sell()
	cursor_box.position = Vector2(cursor.x * T, OY + cursor.y * T)
	var ok := _buildable(cursor) or towers.has(cursor)
	cursor_box.default_color = Color(1, 1, 1) if ok else Color(1, 0.3, 0.3)
	var k: String = ORDER[choice]
	var shown_range: float = TOWERS[k]["range"]
	if towers.has(cursor):
		var t: Dictionary = towers[cursor]
		shown_range = TOWERS[t["kind"]]["range"] * (1.0 + 0.15 * (t["level"] - 1))
		info.text = "%s LV%d  %s" % [t["kind"].to_upper(), t["level"], ("UPGRADE %d" % _upgrade_cost(t)) if t["level"] < 3 else "MAX"]
	else:
		info.text = "%s  RANGE %d" % [k.to_upper(), int(shown_range)]
	range_ring.position = _center(cursor)
	range_ring.scale = Vector2.ONE * shown_range
	range_ring.width = 1.0 / shown_range


func _buildable(c: Vector2i) -> bool:
	return not road.has(c) and not towers.has(c) and not (c.x >= 18 and c.y >= 6)


func _upgrade_cost(t: Dictionary) -> int:
	return int(TOWERS[t["kind"]]["cost"] * 0.8 * t["level"])


func _build_or_upgrade() -> void:
	if towers.has(cursor):
		var t: Dictionary = towers[cursor]
		var cost := _upgrade_cost(t)
		if t["level"] < 3 and gold >= cost:
			gold -= cost
			t["level"] += 1
			t["node"].scale = Vector2.ONE * (1.0 + 0.1 * (t["level"] - 1))
			Fx.burst(world, _center(cursor), Color(1, 0.9, 0.4), 12)
			Fx.popup(world, _center(cursor), "LV%d" % t["level"], Color(1, 0.9, 0.4))
			Sfx.play("power")
		else:
			Sfx.play("back")
		return
	var k: String = ORDER[choice]
	var cost: int = TOWERS[k]["cost"]
	if not _buildable(cursor) or gold < cost:
		Sfx.play("back")
		return
	gold -= cost
	var s := Fx.sprite(world, "res://assets/tower_%s.png" % k, _center(cursor) + Vector2(0, -4))
	s.z_index = 8
	towers[cursor] = {"kind": k, "level": 1, "node": s, "cd": 0.0, "spent": cost}
	Fx.burst(world, _center(cursor), Color(0.8, 0.7, 0.5), 10, 60.0)
	Sfx.play("thud")


func _sell() -> void:
	if not towers.has(cursor):
		return
	var t: Dictionary = towers[cursor]
	var refund := int(TOWERS[t["kind"]]["cost"] * 0.6 * t["level"])
	gold += refund
	Fx.popup(world, _center(cursor), "+%d" % refund, Color(1, 0.85, 0.3))
	t["node"].queue_free()
	towers.erase(cursor)
	Sfx.play("coin")


func _fire(c: Vector2i, t: Dictionary, target: Dictionary) -> void:
	var spec: Dictionary = TOWERS[t["kind"]]
	var b := ColorRect.new()
	b.size = Vector2(4, 4) if t["kind"] != "cannon" else Vector2(6, 6)
	b.color = spec["color"]
	b.z_index = 20
	world.add_child(b)
	var from := _center(c) + Vector2(0, -10)
	bullets.append({"node": b, "target": target, "pos": from, "kind": t["kind"], "level": t["level"], "aim": target["node"].position})
	Sfx.play("shoot" if t["kind"] == "arrow" else ("thud" if t["kind"] == "cannon" else "blip"), 1.4)


func _update_bullets(delta: float) -> void:
	for b in bullets.duplicate():
		var tgt: Dictionary = b["target"]
		if foes.has(tgt):
			b["aim"] = tgt["node"].position
		var to: Vector2 = b["aim"] - b["pos"]
		var step := 320.0 * delta
		if to.length() <= step:
			_impact(b)
			b["node"].queue_free()
			bullets.erase(b)
			continue
		b["pos"] += to.normalized() * step
		b["node"].position = b["pos"] - b["node"].size / 2


func _impact(b: Dictionary) -> void:
	var spec: Dictionary = TOWERS[b["kind"]]
	var dmg: float = spec["dmg"] * (1.0 + 0.6 * (b["level"] - 1))
	var hit: Array = []
	if spec["splash"] > 0.0:
		for f in foes:
			if f["node"].position.distance_to(b["aim"]) <= spec["splash"]:
				hit.append(f)
		Fx.burst(world, b["aim"], spec["color"], 8, 60.0, 0.3)
	elif foes.has(b["target"]):
		hit.append(b["target"])
	for f in hit:
		f["hp"] -= dmg
		if spec["slow"] > 0.0:
			f["slow"] = spec["slow"]
		f["bar"].size.x = 18.0 * maxf(0.0, f["hp"] / f["max"])
		if f["hp"] <= 0.0 and foes.has(f):
			var g: int = FOES[f["kind"]]["gold"]
			gold += g
			add_score(g * 10)
			Fx.burst(world, f["node"].position, Color(0.8, 0.2, 0.2), 8, 80.0)
			Fx.popup(world, f["node"].position, "+%d" % g, Color(1, 0.85, 0.3), 12)
			Sfx.play("coin", 1.4)
			f["node"].queue_free()
			foes.erase(f)
