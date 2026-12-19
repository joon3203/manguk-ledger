shader_type canvas_item;
// Same edge light as the cast, for the hero's frame-by-frame sprite.
uniform vec3 rim = vec3(0.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= 1.32;
	if (c.a > 0.5) {
		vec2 st = TEXTURE_PIXEL_SIZE;
		float up = 1.0 - texture(TEXTURE, UV - vec2(0.0, st.y)).a;
		float l = 1.0 - texture(TEXTURE, UV - vec2(st.x, 0.0)).a;
		float r = 1.0 - texture(TEXTURE, UV + vec2(st.x, 0.0)).a;
		c.rgb += rim * clamp(up * 0.75 + (l + r) * 0.3, 0.0, 1.0);
	}
	COLOR = c * COLOR;
}
