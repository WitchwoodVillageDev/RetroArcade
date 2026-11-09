extends Node2D
## One level: parallax background, intro fly-in and countdown, enemy waves, then the boss.

const SKY := preload("res://assets/sprites/bg_sky.png")
const CITY := preload("res://assets/sprites/bg_city.png")
const RUINS := preload("res://assets/sprites/bg_ruins.png")

## Background tint per level, so each level looks a little different.
const LEVEL_TINTS := [Color(1, 1, 1), Color(1.0, 0.8, 0.7), Color(0.75, 0.8, 1.0)]

var player: Player
var hud: Hud
var boss: Boss

var _spawning := false
var _wave_time := 0.0
var _wave_length := 55.0
var _spawn_timer := 1.0
var _boss_started := false
var _flash: ColorRect


func _ready() -> void:
	randomize()
	_wave_length = 50.0 + Game.level * 10.0
	_build_background()

	player = Player.new()
	player.position = Vector2(-60, 180)
	player.died.connect(_on_player_died)
	player.bomb_used.connect(_on_bomb)
	add_child(player)

	hud = Hud.new()
	hud.player = player
	add_child(hud)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.95, 0.85, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_flash)

	_intro()


func _build_background() -> void:
	var tint: Color = LEVEL_TINTS[(Game.level - 1) % LEVEL_TINTS.size()]
	# Further layers scroll slower, giving a sense of depth.
	_add_layer(SKY, -8.0, 1.62, 0.0, -10, tint)
	_add_layer(CITY, -30.0, 1.6, 360.0 - 160.0, -9, tint * Color(0.8, 0.8, 0.9))
	_add_layer(RUINS, -85.0, 1.3, 360.0 - 130.0, -8, tint)


func _add_layer(tex: Texture2D, speed: float, scl: float, y: float, z: int, tint: Color) -> void:
	var p := Parallax2D.new()
	p.autoscroll = Vector2(speed, 0)
	p.repeat_size = Vector2(tex.get_width() * scl, 0)
	p.repeat_times = 3
	p.z_index = z
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.scale = Vector2(scl, scl)
	s.position = Vector2(0, y)
	s.modulate = tint
	p.add_child(s)
	add_child(p)


func _intro() -> void:
	hud.announce("LEVEL %d" % Game.level, 1.0)
	var tw := create_tween()
	tw.tween_property(player, "position", Vector2(120, 180), 1.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tw.finished
	for n in ["3", "2", "1"]:
		hud.announce(n, 0.55)
		await get_tree().create_timer(0.8).timeout
	hud.announce("START!", 0.6, Color(0.5, 1, 0.6))
	player.controllable = true
	_spawning = true


func _process(delta: float) -> void:
	if not _spawning:
		return
	_wave_time += delta
	if _wave_time >= _wave_length:
		_spawning = false
		_start_boss()
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_group()
		# Waves get denser as the level goes on and on later levels.
		var pace := 1.0 + _wave_time / _wave_length * 0.6 + (Game.level - 1) * 0.25
		_spawn_timer = randf_range(1.6, 2.6) / pace


func _spawn_group() -> void:
	var roll := randf()
	var heavy_chance := 0.08 + 0.05 * Game.level
	if _wave_time < 8.0:
		roll = minf(roll, 0.5)  # gentle start: drones and kamikazes only
	if roll < 0.35:
		var y := randf_range(60, 300)
		for i in 5:
			_spawn("drone", Vector2(680 + i * 34, y))
	elif roll < 0.55:
		var y2 := randf_range(80, 280)
		for i in 3:
			_spawn("kamikaze", Vector2(680 + i * 60, y2 + (i - 1) * 50))
	elif roll < 1.0 - heavy_chance:
		_spawn("gunship", Vector2(690, randf_range(60, 300)))
		if randf() < 0.4:
			_spawn("gunship", Vector2(720, randf_range(60, 300)))
	else:
		_spawn("heavy", Vector2(720, randf_range(90, 270)))


func _spawn(kind: String, pos: Vector2) -> void:
	var e := Enemy.create(kind, pos, Game.level)
	e.killed.connect(_on_enemy_killed)
	add_child(e)


func _on_enemy_killed(e: Enemy) -> void:
	Game.score += e.score_value
	if randf() < e.drop_chance:
		call_deferred("add_child", Pickup.create(e.position, Pickup.random_kind()))


func _start_boss() -> void:
	if _boss_started:
		return
	_boss_started = true
	# Give the player a moment to clear the remaining enemies.
	var wait := 0.0
	while get_tree().get_nodes_in_group("enemies").size() > 0 and wait < 6.0:
		await get_tree().create_timer(0.5).timeout
		wait += 0.5
	hud.announce("WARNING", 2.0, Color(1, 0.25, 0.2))
	await get_tree().create_timer(2.4).timeout
	boss = Boss.create_boss(Vector2(780, 180), Game.level)
	boss.killed.connect(_on_boss_killed)
	boss.health_changed.connect(hud.set_boss_health)
	add_child(boss)
	hud.show_boss_bar(true)


func _on_boss_killed(b: Enemy) -> void:
	Game.score += b.score_value
	hud.show_boss_bar(false)
	player.controllable = false
	player.invuln_time = 99.0
	hud.announce("LEVEL CLEAR", 0.0, Color(0.5, 1, 0.6))
	await get_tree().create_timer(1.5).timeout
	var tw := create_tween()
	tw.tween_property(player, "position:x", 760.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(2.0).timeout
	if Game.level >= Game.LEVEL_COUNT:
		hud.announce("RUSTWAKE IS FREE", 0.0, Color(1, 0.85, 0.4))
		await get_tree().create_timer(4.0).timeout
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/shop.tscn")


func _on_bomb() -> void:
	_flash.color.a = 0.9
	create_tween().tween_property(_flash, "color:a", 0.0, 0.6)
	for b in get_tree().get_nodes_in_group("enemy_bullets"):
		b.queue_free()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.position.x < 660:
			e.take_hit(15.0 if e is Boss else 20.0)


func _on_player_died() -> void:
	Game.lives -= 1
	if Game.lives <= 0:
		_spawning = false
		await get_tree().create_timer(1.5).timeout
		hud.announce("GAME OVER", 0.0, Color(1, 0.3, 0.25))
		await get_tree().create_timer(3.5).timeout
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		return
	await get_tree().create_timer(2.5).timeout
	player.respawn(Vector2(110, 180))
