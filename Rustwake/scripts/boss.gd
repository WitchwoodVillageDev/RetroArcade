class_name Boss
extends Enemy
## End-of-level boss with bullet-hell attack patterns. Gets faster and denser below half health.

signal health_changed(ratio: float)

const TEX := preload("res://assets/sprites/boss.png")
const ATTACKS := ["ring", "spiral", "aimed", "wall"]

var level_num := 1
var _entering := true
var _attack := ""
var _attack_index := 0
var _attack_time := 0.0
var _fire_timer := 0.0
var _spin := 0.0
var _rest := 1.5
var _dying := false


static func create_boss(pos: Vector2, lvl: int) -> Boss:
	var b := Boss.new()
	b.kind = "boss"
	b.level_num = lvl
	b.position = pos
	b.max_hp = 260.0 * (1.0 + 0.5 * (lvl - 1))
	b.hp = b.max_hp
	b.score_value = 5000 * lvl
	b.drop_chance = 0.0
	b.explosion_size = 4.0
	b.contact_damage = 2.0
	return b


func _setup_visuals() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.scale = Vector2(1.3, 1.3)
	add_child(_sprite)
	var col := CollisionShape2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = 50.0
	shape.height = 170.0
	col.shape = shape
	col.rotation = PI / 2
	add_child(col)
	_attack_index = randi() % ATTACKS.size()


func enraged() -> bool:
	return hp < max_hp * 0.5


func _move(delta: float) -> void:
	if _entering:
		position.x = move_toward(position.x, 520.0, 60.0 * delta)
		if position.x <= 520.0:
			_entering = false
		return
	position.y = 180.0 + sin(_t * 0.7) * 90.0
	position.x = 520.0 + sin(_t * 0.45) * 30.0


func _shoot(delta: float) -> void:
	if _entering or _dying:
		return
	if _attack == "":
		_rest -= delta
		if _rest <= 0.0:
			_attack = ATTACKS[_attack_index % ATTACKS.size()]
			_attack_index += 1
			_attack_time = 0.0
			_fire_timer = 0.0
		return
	_attack_time += delta
	_fire_timer -= delta
	var rage := 1.4 if enraged() else 1.0
	match _attack:
		"ring":
			if _fire_timer <= 0.0:
				_fire_timer = 0.7 / rage
				var n := int(18 * rage)
				_spin += 0.17
				for i in n:
					_fire(TAU * i / n + _spin, 120.0)
			_finish_after(3.5)
		"spiral":
			if _fire_timer <= 0.0:
				_fire_timer = 0.07 / rage
				_spin += 0.23
				for arm in 3:
					_fire(_spin + TAU * arm / 3.0, 140.0)
			_finish_after(4.0)
		"aimed":
			if _fire_timer <= 0.0:
				_fire_timer = 0.8 / rage
				var p := _player()
				var aim := PI if p == null else (p.position - position).angle()
				for i in range(-3, 4):
					_fire(aim + i * 0.13, 190.0 * rage)
			_finish_after(3.2)
		"wall":
			if _fire_timer <= 0.0:
				_fire_timer = 0.9 / rage
				var gap := randf_range(60.0, 300.0)
				var y := 10.0
				while y < 350.0:
					if absf(y - gap) > 42.0:
						get_parent().add_child(Bullet.create(Vector2(position.x - 60, y), Vector2(-150.0 * rage, 0), 1.0, false))
					y += 22.0
			_finish_after(4.0)


func _finish_after(duration: float) -> void:
	if _attack_time >= duration:
		_attack = ""
		_rest = 0.9 if enraged() else 1.5


func _fire(angle: float, spd: float) -> void:
	get_parent().add_child(Bullet.create(position + Vector2(-50, 0), Vector2.RIGHT.rotated(angle) * spd, 1.0, false))


func take_hit(amount: float) -> bool:
	if _entering or _dying:
		return _dying == false
	var landed := super.take_hit(amount)
	health_changed.emit(maxf(hp, 0.0) / max_hp)
	return landed


func die() -> void:
	if _dying:
		return
	_dying = true
	_attack = ""
	for b in get_tree().get_nodes_in_group("enemy_bullets"):
		b.queue_free()
	# A chain of explosions across the hull before the final blast.
	for i in 8:
		var off := Vector2(randf_range(-80, 80), randf_range(-60, 60))
		Fx.explode(get_parent(), position + off, 1.6)
		await get_tree().create_timer(0.18).timeout
	super.die()
