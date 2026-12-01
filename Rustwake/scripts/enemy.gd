class_name Enemy
extends Area2D
## A basic enemy. `kind` picks its sprite, health, movement and whether it shoots.

signal killed(enemy: Enemy)

const TYPES := {
	"drone": {"tex": preload("res://assets/sprites/enemy_drone.png"), "hp": 1.0, "speed": 120.0, "score": 100, "drop": 0.08, "size": 1.0, "radius": 12.0},
	"kamikaze": {"tex": preload("res://assets/sprites/enemy_kamikaze.png"), "hp": 2.0, "speed": 230.0, "score": 150, "drop": 0.10, "size": 1.0, "radius": 11.0},
	"gunship": {"tex": preload("res://assets/sprites/enemy_gunship.png"), "hp": 5.0, "speed": 110.0, "score": 300, "drop": 0.2, "size": 1.4, "radius": 14.0},
	"heavy": {"tex": preload("res://assets/sprites/enemy_heavy.png"), "hp": 14.0, "speed": 45.0, "score": 600, "drop": 0.45, "size": 2.0, "radius": 22.0},
}

var kind := "drone"
var hp := 1.0
var max_hp := 1.0
var speed := 100.0
var score_value := 100
var drop_chance := 0.1
var explosion_size := 1.0
var contact_damage := 1.0
var dead := false

var _t := 0.0
var _base_y := 0.0
var _shoot_timer := 0.0
var _sprite: Sprite2D
var _flash := 0.0


static func create(type_name: String, pos: Vector2, level_num: int) -> Enemy:
	var e := Enemy.new()
	e.kind = type_name
	e.position = pos
	var d: Dictionary = TYPES[type_name]
	e.max_hp = d["hp"] * (1.0 + 0.35 * (level_num - 1))
	e.hp = e.max_hp
	e.speed = d["speed"] * (1.0 + 0.08 * (level_num - 1))
	e.score_value = d["score"]
	e.drop_chance = d["drop"]
	e.explosion_size = d["size"]
	return e


func _ready() -> void:
	collision_layer = Bullet.LAYER_ENEMY
	collision_mask = 0
	add_to_group("enemies")
	_base_y = position.y
	_t = randf() * TAU
	_shoot_timer = randf_range(0.8, 1.8)
	_setup_visuals()


func _setup_visuals() -> void:
	var d: Dictionary = TYPES[kind]
	_sprite = Sprite2D.new()
	_sprite.texture = d["tex"]
	if kind == "kamikaze":
		_sprite.rotation = PI / 4  # the sprite is drawn diving down-left; point it straight left
	add_child(_sprite)
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = d["radius"]
	col.shape = shape
	add_child(col)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	_move(delta)
	_shoot(delta)
	if _flash > 0.0:
		_flash -= delta
		_sprite.modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
	if position.x < -80:
		queue_free()


func _move(delta: float) -> void:
	match kind:
		"drone":
			position.x -= speed * delta
			position.y = _base_y + sin(_t * 3.0) * 40.0
		"kamikaze":
			position.x -= speed * delta
			var p := _player()
			if p and p.position.x < position.x:
				position.y = move_toward(position.y, p.position.y, 90.0 * delta)
		"gunship":
			# Fly in, hold position while shooting, then leave.
			if _t < 3.0 and position.x > 520:
				position.x -= speed * delta
			elif _t > 7.0:
				position.x -= speed * 1.5 * delta
			position.y = _base_y + sin(_t * 1.5) * 25.0
		"heavy":
			position.x -= speed * delta
			position.y = _base_y + sin(_t * 0.8) * 15.0


func _shoot(delta: float) -> void:
	if kind != "gunship" and kind != "heavy":
		return
	if position.x > 630:
		return
	_shoot_timer -= delta
	if _shoot_timer > 0.0:
		return
	var p := _player()
	if p == null:
		_shoot_timer = 1.0
		return
	var aim := (p.position - position).angle()
	if kind == "gunship":
		_shoot_timer = randf_range(1.2, 1.8)
		_fire(aim, 170.0)
	else:
		_shoot_timer = randf_range(1.6, 2.2)
		for off in [-0.3, 0.0, 0.3]:
			_fire(aim + off, 150.0)


func _fire(angle: float, spd: float) -> void:
	get_parent().add_child(Bullet.create(position + Vector2(-16, 0), Vector2.RIGHT.rotated(angle) * spd, 1.0, false))


func _player() -> Player:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p and p.alive:
		return p
	return null


## Returns true if the hit landed.
func take_hit(amount: float) -> bool:
	if dead:
		return false
	hp -= amount
	_flash = 0.06
	if hp <= 0.0:
		die()
	return true


func die() -> void:
	if dead:
		return
	dead = true
	Fx.explode(get_parent(), position, explosion_size)
	killed.emit(self)
	queue_free()
