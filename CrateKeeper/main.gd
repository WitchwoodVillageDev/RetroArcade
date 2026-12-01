extends RetroGame
## Crate Keeper: push every crate onto a target. You can push but never pull.
## Ten warehouses, each checked solvable.

const T := 32
const LEVELS := [
"""
  ####
###  #
#@$ .#
###  #
  ####
""", """
######
#    #
#@$$ #
#  ..#
######
""", """
 #####
 #   #
##$# ##
#@ $ .#
#  .  #
#######
""", """
#######
#. . .#
# $$$ #
#  @  #
#######
""", """
#######
#.  @ #
#.$$$ #
#.    #
#######
""", """
########
#  .   #
# $$ # #
#. @ $.#
########
""", """
#######
#.@ # #
#$* $ #
#   $ #
# ..  #
#  *  #
#######
""", """
########
#   #  #
# $   $#
#. #@ .#
#  $   #
## # . #
########
""", """
 #######
 #  .  #
## $#$ #
#. @   #
# $# ###
#  .  #
#######
""", """
#########
#.  #  .#
# $   $ #
#  #@#  #
# $   $ #
#.  #  .#
#########
""",
]

var level := 0
var walls := {}
var goals := {}
var boxes := {}  # Vector2i -> Sprite2D
var player := Vector2i.ZERO
var player_node: Sprite2D
var origin := Vector2.ZERO
var history: Array = []
var moves := 0
var walk_path: Array[Vector2i] = []
var walk_t := 0.0
var solved := false
var tex_box: Texture2D
var tex_done: Texture2D


func _setup() -> void:
	game_title = "CRATE KEEPER"
	tagline = "Push every crate onto a red X. You can't pull, so think ahead!"
	controls = [
		"MOVE  WASD / ARROWS / D-PAD",
		"MOUSE  CLICK TO WALK OR PUSH",
		"UNDO  X / B / RIGHT CLICK",
		"RESTART  R / Y    SKIP LEVEL  Q E / LB RB",
	]
	music_seed = 166
	music_bpm = 104.0
	show_lives = false


func _title_backdrop() -> void:
	Fx.tile(world, "res://assets/floor.png", Rect2(0, 0, W, H), -20)
	for i in 3:
		Fx.sprite(world, "res://assets/crate.png", Vector2(260 + i * 40, 310))


func hud_text() -> String:
	return "LEVEL %d/%d   MOVES %d" % [level + 1, LEVELS.size(), moves]


func _game_start() -> void:
	tex_box = load("res://assets/crate.png")
	tex_done = load("res://assets/crate_done.png")
	level = 0
	_load_level()


func _load_level() -> void:
	_clear_world()
	walls.clear()
	goals.clear()
	boxes.clear()
	history.clear()
	walk_path.clear()
	moves = 0
	solved = false
	var rows: Array = []
	for r in LEVELS[level].split("\n"):
		if r.strip_edges() != "":
			rows.append(r)
	var w := 0
	for r in rows:
		w = maxi(w, r.length())
	origin = Vector2((W - w * T) / 2, 24 + (H - 24 - rows.size() * T) / 2).floor()
	Fx.rect(world, Rect2(0, 0, W, H), Color(0.08, 0.07, 0.07), -30)
	var box_cells: Array[Vector2i] = []
	for y in rows.size():
		var r: String = rows[y]
		var inside := false
		for x in r.length():
			var c := Vector2i(x, y)
			var ch := r[x]
			if ch == "#":
				walls[c] = true
				_tile("res://assets/wall.png", c, -10)
				inside = true
				continue
			if not inside:
				continue
			_tile("res://assets/floor.png", c, -20)
			if ch in ".*+":
				goals[c] = true
				_tile("res://assets/goal.png", c, -15)
			if ch in "$*":
				box_cells.append(c)
			if ch in "@+":
				player = c
	for c in box_cells:
		var s := Sprite2D.new()
		s.texture = tex_box
		s.z_index = 5
		world.add_child(s)
		boxes[c] = s
	player_node = Fx.sprite(world, "res://assets/worker.png")
	player_node.z_index = 10
	_place_all(false)
	banner("LEVEL %d" % (level + 1), 1.0)


func _tile(path: String, c: Vector2i, z: int) -> void:
	var s := Fx.sprite(world, path, _pos(c))
	s.z_index = z
	s.scale = Vector2(T, T) / s.texture.get_size()


func _pos(c: Vector2i) -> Vector2:
	return origin + Vector2(c) * T + Vector2(T, T) / 2


func _place_all(animate: bool) -> void:
	for c in boxes:
		var s: Sprite2D = boxes[c]
		s.texture = tex_done if goals.has(c) else tex_box
		s.scale = Vector2(T - 2, T - 2) / s.texture.get_size()
		if animate:
			s.create_tween().tween_property(s, "position", _pos(c), 0.08)
		else:
			s.position = _pos(c)
	if animate:
		player_node.create_tween().tween_property(player_node, "position", _pos(player), 0.08)
	else:
		player_node.position = _pos(player)


func _game_update(delta: float) -> void:
	if solved:
		return
	if Pad.pressed("lb"):
		level = posmod(level - 1, LEVELS.size())
		_load_level()
		return
	if Pad.pressed("rb"):
		level = (level + 1) % LEVELS.size()
		_load_level()
		return
	if Pad.pressed("y") or _r_edge():
		_load_level()
		Sfx.play("back")
		return
	if Pad.pressed("x") or Pad.pressed("b") or Pad.pressed("rclick"):
		_undo()
		return
	var d := Pad.step()
	if d != Vector2i.ZERO:
		walk_path.clear()
		_try_move(d)
		return
	if Pad.pressed("click"):
		var c := Vector2i(((get_global_mouse_position() - origin) / T).floor())
		var diff := c - player
		if boxes.has(c) and absi(diff.x) + absi(diff.y) == 1:
			_try_move(diff)
		elif not walls.has(c) and not boxes.has(c):
			walk_path = _find_path(player, c)
			walk_t = 0.0
	if not walk_path.is_empty():
		walk_t -= delta
		if walk_t <= 0.0:
			walk_t = 0.07
			_try_move(walk_path.pop_front() - player)


var _r_was := false


func _r_edge() -> bool:
	var d := Input.is_physical_key_pressed(KEY_R)
	var e := d and not _r_was
	_r_was = d
	return e


func _try_move(d: Vector2i) -> void:
	var to := player + d
	if walls.has(to) or not _known(to):
		Sfx.play("thud", 1.8)
		return
	var pushed := false
	if boxes.has(to):
		var beyond := to + d
		if walls.has(beyond) or boxes.has(beyond) or not _known(beyond):
			Sfx.play("thud", 1.8)
			walk_path.clear()
			return
		history.append([player, boxes.duplicate()])
		var s: Sprite2D = boxes[to]
		boxes.erase(to)
		boxes[beyond] = s
		pushed = true
		if goals.has(beyond):
			Sfx.play("coin")
			Fx.burst(world, _pos(beyond), Color(0.4, 1, 0.4), 10, 60.0)
		else:
			Sfx.play("thud", 1.2)
	else:
		history.append([player, boxes.duplicate()])
		Sfx.play("step", 1.2)
	player = to
	moves += 1
	player_node.flip_h = d.x < 0 if d.x != 0 else player_node.flip_h
	_place_all(true)
	if pushed:
		_check_solved()


## A cell inside the warehouse (floor, goal or wall on the map).
func _known(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0


func _undo() -> void:
	if history.is_empty():
		return
	var h: Array = history.pop_back()
	player = h[0]
	boxes = h[1]
	moves = maxi(0, moves - 1)
	walk_path.clear()
	_place_all(true)
	Sfx.play("back", 1.3)


func _find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var prev := {from: from}
	var q: Array[Vector2i] = [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == to:
			break
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if prev.has(n) or walls.has(n) or boxes.has(n) or n.x < 0 or n.y < 0 or n.x > 30 or n.y > 20:
				continue
			prev[n] = c
			q.append(n)
	var out: Array[Vector2i] = []
	if not prev.has(to):
		return out
	var c := to
	while c != from:
		out.push_front(c)
		c = prev[c]
	return out


func _check_solved() -> void:
	for c in boxes:
		if not goals.has(c):
			return
	solved = true
	var bonus := maxi(100, 1000 - moves * 10)
	add_score(bonus)
	Sfx.play("win")
	var r := run
	if level >= LEVELS.size() - 1:
		await get_tree().create_timer(1.0, false).timeout
		if r == run:
			end_game(true, "Every warehouse is in order!")
		return
	banner("SOLVED!  +%d" % bonus)
	await get_tree().create_timer(1.5, false).timeout
	if r != run:
		return
	level += 1
	_load_level()
