class_name Fx
## Shared textures and particle effects (fire-and-smoke explosions, thruster flame).

const FIRE := preload("res://assets/sprites/fx_fire.png")
const SMOKE := preload("res://assets/sprites/fx_smoke.png")


## Spawns a fire + smoke explosion at `pos`. `size` 1.0 is a small enemy; bigger values scale it up.
static func explode(parent: Node, pos: Vector2, size: float = 1.0) -> void:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 5
	parent.add_child(root)

	var smoke := _burst(SMOKE, int(14 * size), 1.1, 60.0 * size, 0.35 * size, 1.0 * size)
	smoke.color_ramp = _ramp([Color(0.55, 0.5, 0.5, 0.9), Color(0.25, 0.23, 0.23, 0.0)])
	smoke.gravity = Vector2(-30, -40)
	root.add_child(smoke)

	var fire := _burst(FIRE, int(22 * size), 0.55, 140.0 * size, 0.3 * size, 0.9 * size)
	fire.color_ramp = _ramp([Color(1, 1, 0.8, 1), Color(1, 0.6, 0.15, 1), Color(0.8, 0.15, 0.05, 0.0)])
	fire.gravity = Vector2(-20, -20)
	root.add_child(fire)

	var t := root.get_tree().create_timer(1.4)
	t.timeout.connect(root.queue_free)


static func _burst(tex: Texture2D, amount: int, life: float, speed: float, smin: float, smax: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = maxi(amount, 4)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.9
	p.randomness = 0.5
	p.direction = Vector2.RIGHT
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.4
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	p.emitting = true
	return p


static func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / float(colors.size() - 1))
		cols.append(colors[i])
	g.offsets = offsets
	g.colors = cols
	return g


## Continuous flame for the ship's engine. Call `set_thrust` every frame to grow or shrink it.
static func make_thruster() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = FIRE
	p.amount = 24
	p.lifetime = 0.25
	p.local_coords = false
	p.direction = Vector2.LEFT
	p.spread = 12.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 130.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp([Color(1, 1, 0.85, 1), Color(1, 0.55, 0.1, 0.9), Color(0.7, 0.1, 0.05, 0.0)])
	p.emitting = true
	return p
