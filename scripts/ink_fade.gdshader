shader_type canvas_item;
// Scene changes spread like ink through paper; COLOR.a is how far it has soaked.
uniform sampler2D noise : repeat_enable, filter_linear;

void fragment() {
	float n = texture(noise, UV * vec2(1.78, 1.0)).r;
	float a = smoothstep(n - 0.1, n + 0.1, COLOR.a * 1.3 - 0.15);
	COLOR = vec4(COLOR.rgb, a);
}
