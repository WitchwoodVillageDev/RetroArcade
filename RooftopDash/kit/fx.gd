class_name Fx
## Small visual helpers shared by every game: particle bursts, floating text, flashes,
## sprites and tiled textures.


## A one-shot spray of square particles that frees itself.
static func burst(parent: Node, pos: Vector2, color: Color, amount := 14, speed := 120.0, life := 0.5, size := 3.0) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, speed * 1.2)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.color = color
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	parent.add_child(p)
	p.emitting = true
	p.get_tree().create_timer(life + 0.2, false).timeout.connect(p.queue_free)


## Text that rises and fades, e.g. "+100".
static func popup(parent: Node, pos: Vector2, text: String, color := Color.WHITE, size := 16) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.position = pos - Vector2(text.length() * size * 0.3, size)
	l.z_index = 50
	parent.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 24.0, 0.7)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.3)
	t.tween_callback(l.queue_free)


## Flash a node bright and back.
static func flash(node: CanvasItem, color := Color(2.5, 2.5, 2.5), time := 0.12) -> void:
	node.modulate = color
	var t := node.create_tween()
	t.tween_property(node, "modulate", Color.WHITE, time)


## A Sprite2D from a texture path.
static func sprite(parent: Node, path: String, pos := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.position = pos
	parent.add_child(s)
	return s


## A texture repeated over `rect` (top-left, size).
static func tile(parent: Node, path: String, rect: Rect2, z := -10) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(Vector2.ZERO, rect.size)
	s.position = rect.position
	s.z_index = z
	parent.add_child(s)
	return s


## A filled rectangle (ColorRect) in world space.
static func rect(parent: Node, r: Rect2, color: Color, z := 0) -> ColorRect:
	var c := ColorRect.new()
	c.position = r.position
	c.size = r.size
	c.color = color
	c.z_index = z
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


## A label in world space.
static func label(parent: Node, text: String, pos: Vector2, size := 16, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Give a sprite a one-pixel outline (needs a transparent margin round the art).
static func outline(node: CanvasItem, color := Color(1, 1, 1, 0.8)) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://kit/outline.gdshader")
	m.set_shader_parameter("outline_color", color)
	node.material = m
