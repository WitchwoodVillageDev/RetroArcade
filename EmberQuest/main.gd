extends RetroGame
## Ember Quest: turn-based battles. Lead a warrior, a mage and a cleric through five
## fights to the red dragon.

signal chose(value: int)

const HEROES := [
	{"name": "BRAM", "tex": "warrior", "hp": 95, "mp": 20, "atk": 15,
		"skills": [["CLEAVE", 6, "hit_all", 0.8], ["SMASH", 5, "hit", 2.1]]},
	{"name": "IRIS", "tex": "mage", "hp": 58, "mp": 44, "atk": 6,
		"skills": [["FIRE", 8, "magic_all", 15], ["BOLT", 6, "magic", 28]]},
	{"name": "TOMAS", "tex": "cleric", "hp": 72, "mp": 36, "atk": 9,
		"skills": [["HEAL", 5, "heal", 38], ["BLESS", 11, "heal_all", 22]]},
]
const FOES := {
	"slime": {"name": "SLIME", "hp": 32, "atk": 8},
	"goblin": {"name": "GOBLIN", "hp": 42, "atk": 11},
	"wraith": {"name": "WRAITH", "hp": 58, "atk": 13},
	"golem": {"name": "GOLEM", "hp": 130, "atk": 16},
	"dragon": {"name": "DRAGON", "hp": 360, "atk": 19},
}
const BATTLES := [["slime", "slime"], ["goblin", "slime", "goblin"], ["wraith", "goblin", "wraith"], ["golem", "wraith"], ["dragon"]]

var party: Array = []
var foes: Array = []
var battle := 0
var potions := 3
var mode := ""  # "", menu, target
var items: Array = []
var index := 0
var targets: Array = []
var menu_labels: Array = []
var menu_box: ColorRect
var status_labels: Array = []
var pointer: Polygon2D
var who_label: Label


func _setup() -> void:
	game_title = "EMBER QUEST"
	tagline = "Five battles stand between your party and the red dragon."
	controls = [
		"MOUSE  CLICK A COMMAND, THEN A TARGET",
		"KEYS / PAD  MOVE, SPACE / A CONFIRM",
		"BACK  X / B / RIGHT CLICK",
		"PAUSE  ESC / START",
	]
	music_seed = 155
	music_bpm = 108.0
	music_minor = true
	show_lives = false


func _title_backdrop() -> void:
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	var d := Fx.sprite(world, "res://assets/dragon.png", Vector2(140, 250))
	d.scale = Vector2(1.5, 1.5)


func hud_text() -> String:
	return "BATTLE %d/%d   POTIONS %d" % [battle + 1, BATTLES.size(), potions]


func _game_start() -> void:
	battle = 0
	potions = 3
	party.clear()
	for h in HEROES:
		party.append({"def": h, "name": h["name"], "hp": h["hp"], "max": h["hp"], "mp": h["mp"], "maxmp": h["mp"], "guard": false, "node": null})
	_start_battle()


func _start_battle() -> void:
	_clear_world()
	mode = ""
	var bg := Fx.sprite(world, "res://assets/bg.png", Vector2(W / 2, H / 2))
	bg.z_index = -50
	for i in party.size():
		var h: Dictionary = party[i]
		var s := Fx.sprite(world, "res://assets/%s.png" % h["def"]["tex"], Vector2(500 + i * 34, 110 + i * 48))
		s.scale = Vector2(1.3, 1.3)
		s.z_index = 5 + i
		h["node"] = s
		h["home"] = s.position
		if h["hp"] <= 0:
			s.modulate = Color(0.4, 0.4, 0.4, 0.7)
			s.rotation = PI / 2
	foes.clear()
	var list: Array = BATTLES[battle]
	for i in list.size():
		var k: String = list[i]
		var d: Dictionary = FOES[k]
		var p := Vector2(150, 160) if list.size() == 1 else Vector2(110 + (i % 2) * 70, 90 + i * 60)
		var s := Fx.sprite(world, "res://assets/%s.png" % k, p)
		s.scale = Vector2(1.3, 1.3) if k != "dragon" else Vector2(1.8, 1.8)
		s.z_index = 5 + i
		foes.append({"kind": k, "name": d["name"], "hp": d["hp"], "max": d["hp"], "atk": d["atk"], "node": s, "home": p, "turns": 0})
	# panels
	menu_box = Fx.rect(world, Rect2(8, 244, 196, 110), Color(0.05, 0.05, 0.15, 0.88), 30)
	var frame := Fx.rect(world, Rect2(212, 244, 420, 110), Color(0.05, 0.05, 0.15, 0.88), 30)
	frame.z_index = 30
	who_label = Fx.label(world, "", Vector2(16, 248), 16, Color(1, 0.85, 0.3))
	who_label.z_index = 31
	menu_labels.clear()
	for i in 4:
		var l := Fx.label(world, "", Vector2(28, 270 + i * 20), 16)
		l.z_index = 31
		menu_labels.append(l)
	status_labels.clear()
	for i in party.size():
		var l := Fx.label(world, "", Vector2(222, 254 + i * 32), 16)
		l.z_index = 31
		status_labels.append(l)
	pointer = Polygon2D.new()
	pointer.polygon = PackedVector2Array([Vector2(-6, -6), Vector2(6, 0), Vector2(-6, 6)])
	pointer.color = Color(1, 0.85, 0.3)
	pointer.z_index = 40
	world.add_child(pointer)
	_update_status()
	banner("BATTLE %d" % (battle + 1) if battle < BATTLES.size() - 1 else "THE DRAGON!")
	_battle_loop()


# --- Battle flow -----------------------------------------------------------------------

func _battle_loop() -> void:
	var r := run
	await get_tree().create_timer(1.2, false).timeout
	if r != run:
		return
	while true:
		for h in party:
			if h["hp"] <= 0:
				continue
			h["guard"] = false
			var done := false
			while not done:
				who_label.text = h["name"]
				var c := await _ask(["ATTACK", "SKILL", "GUARD", "POTION x%d" % potions])
				if r != run:
					return
				if c == 0:
					var t := await _ask_target(_alive(foes))
					if r != run:
						return
					if not t.is_empty():
						await _hero_attack(h, t, 1.0)
						done = true
				elif c == 1:
					var names: Array = []
					for s in h["def"]["skills"]:
						names.append("%s %dMP" % [s[0], s[1]])
					var sc := await _ask(names)
					if r != run:
						return
					if sc < 0:
						continue
					var sk: Array = h["def"]["skills"][sc]
					if h["mp"] < sk[1]:
						Sfx.play("back")
						Fx.popup(world, h["node"].position, "NO MP", Color(0.6, 0.6, 1))
						continue
					var kind: String = sk[2]
					var t: Dictionary = {}
					if kind == "hit" or kind == "magic":
						t = await _ask_target(_alive(foes))
					elif kind == "heal":
						t = await _ask_target(_alive(party))
					else:
						t = {"all": true}
					if r != run:
						return
					if t.is_empty():
						continue
					h["mp"] -= sk[1]
					await _skill(h, sk, t)
					done = true
				elif c == 2:
					h["guard"] = true
					Fx.popup(world, h["node"].position, "GUARD", Color(0.6, 0.8, 1))
					Sfx.play("thud", 1.3)
					done = true
				elif c == 3:
					if potions <= 0:
						Sfx.play("back")
						continue
					var t := await _ask_target(party)
					if r != run:
						return
					if not t.is_empty():
						potions -= 1
						_heal(t, 45, true)
						done = true
			if r != run:
				return
			_update_status()
			if _alive(foes).is_empty():
				break
		if _alive(foes).is_empty():
			await _victory()
			return
		who_label.text = "ENEMY TURN"
		_show_menu([])
		for f in _alive(foes):
			await _foe_act(f)
			if r != run:
				return
			if _alive(party).is_empty():
				end_game(false, "The party fell in battle %d." % (battle + 1))
				return


func _alive(list: Array) -> Array:
	return list.filter(func(x): return x["hp"] > 0)


func _ask(options: Array) -> int:
	_show_menu(options)
	mode = "menu"
	index = 0
	var v: int = await chose
	mode = ""
	return v


func _ask_target(list: Array) -> Dictionary:
	if list.is_empty():
		return {}
	targets = list
	index = 0
	mode = "target"
	var v: int = await chose
	mode = ""
	return targets[v] if v >= 0 and v < targets.size() else {}


func _show_menu(options: Array) -> void:
	items = options
	for i in menu_labels.size():
		menu_labels[i].text = options[i] if i < options.size() else ""


# --- Actions ---------------------------------------------------------------------------

func _lunge(node: Sprite2D, toward: Vector2) -> void:
	var home := node.position
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	t.tween_property(node, "position", home + (toward - home).normalized() * 40.0, 0.12)
	t.tween_property(node, "position", home, 0.15)
	await t.finished


func _hero_attack(h: Dictionary, t: Dictionary, mult: float) -> void:
	await _lunge(h["node"], t["node"].position)
	_hurt_foe(t, int(h["def"]["atk"] * mult * randf_range(0.85, 1.15)))
	await _wait(0.3)


func _skill(h: Dictionary, sk: Array, t: Dictionary) -> void:
	var kind: String = sk[2]
	Fx.popup(world, h["node"].position + Vector2(0, -30), sk[0], Color(1, 0.85, 0.3))
	match kind:
		"hit":
			await _hero_attack(h, t, sk[3])
		"hit_all":
			await _lunge(h["node"], Vector2(150, 180))
			for f in _alive(foes):
				_hurt_foe(f, int(h["def"]["atk"] * sk[3] * randf_range(0.85, 1.15)))
		"magic", "magic_all":
			Sfx.play("power", 1.3)
			Fx.flash(h["node"], Color(1.5, 1.5, 3))
			await _wait(0.25)
			var list: Array = [t] if kind == "magic" else _alive(foes)
			for f in list:
				Fx.burst(world, f["node"].position, Color(1, 0.5, 0.2) if sk[0] == "FIRE" else Color(0.6, 0.8, 1), 20, 120.0)
				_hurt_foe(f, int(sk[3] * randf_range(0.9, 1.1)))
		"heal":
			_heal(t, sk[3], false)
		"heal_all":
			for p in _alive(party):
				_heal(p, sk[3], false)
	await _wait(0.4)


func _hurt_foe(f: Dictionary, dmg: int) -> void:
	f["hp"] = maxi(0, f["hp"] - dmg)
	add_score(dmg)
	var n: Sprite2D = f["node"]
	Fx.popup(world, n.position + Vector2(0, -20), str(dmg), Color.WHITE, 16)
	Fx.flash(n)
	Sfx.play("hit")
	shake(2.0)
	if f["hp"] <= 0:
		Fx.burst(world, n.position, Color(0.9, 0.9, 1), 24, 120.0, 0.6)
		var t := n.create_tween()
		t.tween_property(n, "modulate:a", 0.0, 0.4)
		Sfx.play("boom", 1.4)


func _heal(p: Dictionary, amount: int, potion: bool) -> void:
	if p["hp"] <= 0 and not potion:
		return
	if p["hp"] <= 0:
		p["node"].rotation = 0.0
		p["node"].modulate = Color.WHITE
	p["hp"] = mini(p["max"], p["hp"] + amount)
	Fx.popup(world, p["node"].position + Vector2(0, -20), "+%d" % amount, Color(0.4, 1, 0.5))
	Fx.burst(world, p["node"].position, Color(0.4, 1, 0.5), 12, 60.0)
	Sfx.play("power", 1.2)
	_update_status()


func _foe_act(f: Dictionary) -> void:
	f["turns"] += 1
	var living := _alive(party)
	if living.is_empty():
		return
	if f["kind"] == "dragon" and f["turns"] % 3 == 0:
		Fx.popup(world, f["node"].position + Vector2(0, -50), "FIRE BREATH", Color(1, 0.5, 0.2))
		Sfx.play("boom", 0.7)
		shake(8)
		await _wait(0.4)
		for p in living:
			Fx.burst(world, p["node"].position, Color(1, 0.5, 0.2), 18, 120.0)
			_hurt_hero(p, int(14 * randf_range(0.9, 1.1)))
		await _wait(0.5)
		return
	living.sort_custom(func(a, b): return a["hp"] < b["hp"])
	var t: Dictionary = living[0] if randf() < 0.4 else living.pick_random()
	await _lunge(f["node"], t["node"].position)
	_hurt_hero(t, int(f["atk"] * randf_range(0.85, 1.15)))
	await _wait(0.35)


func _hurt_hero(p: Dictionary, dmg: int) -> void:
	if p["guard"]:
		dmg = maxi(1, dmg / 2)
	p["hp"] = maxi(0, p["hp"] - dmg)
	var n: Sprite2D = p["node"]
	Fx.popup(world, n.position + Vector2(0, -20), str(dmg), Color(1, 0.4, 0.4))
	Fx.flash(n, Color(3, 0.6, 0.6))
	Sfx.play("hurt", 1.2)
	Pad.rumble(0.4, 0.3, 0.12)
	if p["hp"] <= 0:
		n.rotation = PI / 2
		n.modulate = Color(0.4, 0.4, 0.4, 0.7)
	_update_status()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func _victory() -> void:
	var r := run
	add_score(500 * (battle + 1))
	Sfx.play("win")
	banner("VICTORY!")
	await _wait(1.6)
	if r != run:
		return
	battle += 1
	if battle >= BATTLES.size():
		end_game(true, "The red dragon is defeated!")
		return
	for p in party:
		if p["hp"] > 0:
			p["hp"] = mini(p["max"], p["hp"] + p["max"] * 3 / 10)
		p["mp"] = mini(p["maxmp"], p["mp"] + p["maxmp"] / 2)
	if battle % 2 == 0:
		potions += 1
	_start_battle()


func _update_status() -> void:
	for i in party.size():
		var p: Dictionary = party[i]
		status_labels[i].text = "%-6s HP %3d/%3d   MP %2d/%2d%s" % [p["name"], p["hp"], p["max"], p["mp"], p["maxmp"], "  KO" if p["hp"] <= 0 else ""]
		status_labels[i].modulate = Color(1, 0.5, 0.5) if p["hp"] <= 0 else (Color(1, 1, 0.6) if p["hp"] < p["max"] / 3 else Color.WHITE)


# --- Input -----------------------------------------------------------------------------

func _game_update(_delta: float) -> void:
	var m := get_global_mouse_position()
	pointer.visible = mode != ""
	if mode == "menu":
		for i in items.size():
			var rect := Rect2(menu_labels[i].position - Vector2(10, 0), Vector2(180, 20))
			if Pad.using_mouse and rect.has_point(m):
				if index != i:
					Sfx.play("blip", 1.4)
				index = i
		var d := Pad.step()
		if d.y != 0:
			index = posmod(index + d.y, items.size())
			Sfx.play("blip", 1.4)
		for i in menu_labels.size():
			menu_labels[i].modulate = Color(1, 0.85, 0.3) if i == index else Color.WHITE
		pointer.position = menu_labels[index].position + Vector2(-8, 10)
		pointer.rotation = 0.0
		if Pad.pressed("a") or (Pad.pressed("click") and Rect2(8, 244, 196, 110).has_point(m)):
			Sfx.play("select")
			chose.emit(index)
		elif Pad.pressed("b") or Pad.pressed("x") or Pad.pressed("rclick"):
			Sfx.play("back")
			chose.emit(-1)
	elif mode == "target":
		for i in targets.size():
			var n: Sprite2D = targets[i]["node"]
			if Pad.using_mouse and n.position.distance_to(m) < 30.0:
				index = i
				if Pad.pressed("click"):
					Sfx.play("select")
					chose.emit(i)
					return
		var d := Pad.step()
		if d != Vector2i.ZERO:
			index = posmod(index + d.x + d.y, targets.size())
			Sfx.play("blip", 1.4)
		var tn: Sprite2D = targets[index]["node"]
		var on_right := tn.position.x > W / 2
		pointer.position = tn.position + Vector2(-44 if not on_right else -40, 0)
		pointer.rotation = 0.0
		if Pad.pressed("a"):
			Sfx.play("select")
			chose.emit(index)
		elif Pad.pressed("b") or Pad.pressed("x") or Pad.pressed("rclick"):
			Sfx.play("back")
			chose.emit(-1)
