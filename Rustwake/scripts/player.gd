class_name Player
extends Area2D
## The player's ship: movement, firing, bombs, shield, powerups, damage and respawning.

signal died
signal bomb_used
signal stats_changed

const TEX_LEVEL := preload("res://assets/sprites/ship_level.png")
const TEX_UP := preload("res://assets/sprites/ship_up.png")
const TEX_DOWN := preload("res://assets/sprites/ship_down.png")
const TEX_SHIELD := preload("res://assets/sprites/shield_bubble.png")

const FIRE_COOLDOWN := 0.22
const AUTO_FIRE_COOLDOWN := 0.08
const POWERUP_TIME := 12.0
const SHIELD_HITS := 3
const BOUNDS := Rect2(24, 20, 592, 324)

var health := 5
var shield := 0
var triple_time := 0.0
var auto_time := 0.0
var invuln_time := 0.0
var controllable := false
var alive := true

var _cooldown := 0.0
var _sprite: Sprite2D
var _shield_sprite: Sprite2D
var _thruster: CPUParticles2D
var _blink := 0.0


func _ready() -> void:
	collision_layer = Bullet.LAYER_PLAYER
	collision_mask = Bullet.LAYER_ENEMY | Bullet.LAYER_PICKUP
	add_to_group("player")

	_thruster = Fx.make_thruster()
	_thruster.position = Vector2(-30, 1)
	add_child(_thruster)

	_sprite = Sprite2D.new()
	_sprite.texture = TEX_LEVEL
	add_child(_sprite)

	_shield_sprite = Sprite2D.new()
	_shield_sprite.texture = TEX_SHIELD
	_shield_sprite.scale = Vector2(1.1, 0.8)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_shield_sprite.material = additive
	_shield_sprite.visible = false
	add_child(_shield_sprite)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30, 10)
	col.shape = shape
	add_child(col)

	area_entered.connect(_on_area_entered)
	health = Game.max_health()


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_cooldown -= delta
	invuln_time = maxf(invuln_time - delta, 0.0)
	triple_time = maxf(triple_time - delta, 0.0)
	auto_time = maxf(auto_time - delta, 0.0)

	var input := Vector2.ZERO
	if controllable:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		position += input * Game.move_speed() * delta
		position = position.clamp(BOUNDS.position, BOUNDS.end)
		_handle_fire()
		if Input.is_action_just_pressed("bomb"):
			_use_bomb()

	# Bank the ship: near wing up when climbing, down when diving.
	if input.y < -0.3:
		_sprite.texture = TEX_UP
	elif input.y > 0.3:
		_sprite.texture = TEX_DOWN
	else:
		_sprite.texture = TEX_LEVEL

	# Thruster flame grows when pushing right, shrinks when pulling left.
	var thrust := 1.0 + input.x * 0.75
	_thruster.scale_amount_min = 0.25 * thrust
	_thruster.scale_amount_max = 0.42 * thrust
	_thruster.initial_velocity_min = 70.0 * thrust
	_thruster.initial_velocity_max = 120.0 * thrust
	_thruster.lifetime = 0.12 + 0.13 * thrust

	_shield_sprite.visible = shield > 0
	if invuln_time > 0.0:
		_blink += delta
		_sprite.visible = fmod(_blink, 0.1) < 0.05
	else:
		_sprite.visible = true


func _handle_fire() -> void:
	var wants := Input.is_action_just_pressed("fire")
	if auto_time > 0.0:
		wants = Input.is_action_pressed("fire")
	if not wants or _cooldown > 0.0:
		return
	_cooldown = AUTO_FIRE_COOLDOWN if auto_time > 0.0 else FIRE_COOLDOWN
	var origin := position + Vector2(30, 2)
	var dmg := Game.gun_damage()
	var dirs := [0.0]
	if triple_time > 0.0:
		dirs = [-0.18, 0.0, 0.18]
	for a in dirs:
		get_parent().add_child(Bullet.create(origin, Vector2.RIGHT.rotated(a) * 560.0, dmg, true))


func _use_bomb() -> void:
	if Game.bombs <= 0:
		return
	Game.bombs -= 1
	bomb_used.emit()
	stats_changed.emit()


## Called by enemy bullets and enemy bodies. Returns true if the hit landed.
func take_hit(amount: float) -> bool:
	if not alive or invuln_time > 0.0:
		return false
	if shield > 0:
		shield -= 1
		invuln_time = 0.3
		stats_changed.emit()
		return true
	health -= int(ceil(amount))
	invuln_time = 0.6
	stats_changed.emit()
	if health <= 0:
		_die()
	return true


func _die() -> void:
	alive = false
	controllable = false
	Fx.explode(get_parent(), position, 2.2)
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	died.emit()


## Brings the ship back at `pos` with full health, flashing and immune for one second.
func respawn(pos: Vector2) -> void:
	position = pos
	health = Game.max_health()
	shield = 0
	triple_time = 0.0
	auto_time = 0.0
	alive = true
	visible = true
	controllable = true
	invuln_time = 1.0
	_blink = 0.0
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	stats_changed.emit()


func apply_pickup(kind: String) -> void:
	match kind:
		"bomb":
			Game.bombs += 1
		"shield":
			shield = SHIELD_HITS
		"triple":
			triple_time = POWERUP_TIME
		"auto":
			auto_time = POWERUP_TIME
	stats_changed.emit()


func _on_area_entered(area: Area2D) -> void:
	if area is Pickup:
		apply_pickup(area.kind)
		area.queue_free()
	elif area is Enemy and alive:
		if take_hit(area.contact_damage):
			area.take_hit(3.0)
