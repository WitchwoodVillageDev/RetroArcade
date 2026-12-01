class_name Pickup
extends Area2D
## An item dropped by a defeated enemy. Drifts left and bobs until collected.

const TEXTURES := {
	"bomb": preload("res://assets/sprites/pickup_bomb.png"),
	"shield": preload("res://assets/sprites/pickup_shield.png"),
	"triple": preload("res://assets/sprites/pickup_triple.png"),
	"auto": preload("res://assets/sprites/pickup_auto.png"),
}
const WEIGHTS := {"bomb": 2, "shield": 3, "triple": 3, "auto": 3}

var kind := "bomb"
var _t := 0.0
var _base_y := 0.0


static func random_kind() -> String:
	var total := 0
	for w in WEIGHTS.values():
		total += w
	var roll := randi() % total
	for k in WEIGHTS:
		roll -= WEIGHTS[k]
		if roll < 0:
			return k
	return "bomb"


static func create(pos: Vector2, item: String) -> Pickup:
	var p := Pickup.new()
	p.position = pos
	p.kind = item
	return p


func _ready() -> void:
	collision_layer = Bullet.LAYER_PICKUP
	collision_mask = 0
	_base_y = position.y
	var spr := Sprite2D.new()
	spr.texture = TEXTURES[kind]
	add_child(spr)
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	col.shape = shape
	add_child(col)


func _physics_process(delta: float) -> void:
	_t += delta
	position.x -= 50.0 * delta
	position.y = _base_y + sin(_t * 4.0) * 6.0
	modulate.a = 0.6 + 0.4 * absf(sin(_t * 5.0)) if _t > 8.0 else 1.0
	if position.x < -30 or _t > 11.0:
		queue_free()
