class_name Bullet
extends Area2D
## A straight-moving projectile. Player bullets hit enemies; enemy bullets hit the player.

const PLAYER_TEX := preload("res://assets/sprites/bullet_player.png")
const ENEMY_TEX := preload("res://assets/sprites/bullet_enemy.png")

const LAYER_PLAYER := 1
const LAYER_ENEMY := 2
const LAYER_PLAYER_BULLET := 4
const LAYER_ENEMY_BULLET := 8
const LAYER_PICKUP := 16

var velocity := Vector2.ZERO
var damage := 1.0
var from_player := true


static func create(pos: Vector2, vel: Vector2, dmg: float, is_player: bool) -> Bullet:
	var b := Bullet.new()
	b.position = pos
	b.velocity = vel
	b.damage = dmg
	b.from_player = is_player
	return b


func _ready() -> void:
	var spr := Sprite2D.new()
	var shape := CircleShape2D.new()
	if from_player:
		spr.texture = PLAYER_TEX
		spr.scale = Vector2(0.6, 0.6)
		shape.radius = 5.0
		collision_layer = LAYER_PLAYER_BULLET
		collision_mask = LAYER_ENEMY
		add_to_group("player_bullets")
	else:
		spr.texture = ENEMY_TEX
		spr.scale = Vector2(0.5, 0.5)
		shape.radius = 4.0
		collision_layer = LAYER_ENEMY_BULLET
		collision_mask = LAYER_PLAYER
		add_to_group("enemy_bullets")
	spr.rotation = velocity.angle()
	add_child(spr)
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	position += velocity * delta
	if position.x < -40 or position.x > 680 or position.y < -40 or position.y > 400:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area.has_method("take_hit"):
		if area.take_hit(damage):
			queue_free()
