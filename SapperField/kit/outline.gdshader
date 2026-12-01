shader_type canvas_item;
// A one-pixel outline round a sprite, so dark sprites read on dark backgrounds.
// Fx.outline(sprite, color) applies it.

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float a = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		a = max(a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
		c = a > 0.5 ? outline_color : vec4(0.0);
	}
	COLOR = c * COLOR;
}
