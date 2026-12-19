shader_type canvas_item;
// The whole picture's finish: glow around bright pixels, split-tone grade, vignette and fine grain.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec3 shadow_tint = vec3(0.92, 0.96, 1.08);
uniform vec3 light_tint = vec3(1.06, 1.0, 0.92);
uniform float saturation = 1.08;
uniform float contrast = 1.1;
uniform float bloom = 0.55;
uniform float vignette = 0.42;
uniform float grain = 0.022;

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236;
		float r = (i % 2 == 0) ? 7.0 : 15.0;
		vec3 s = texture(screen, SCREEN_UV + vec2(cos(a), sin(a)) * r * px).rgb;
		glow += max(s - vec3(0.74), vec3(0.0));
	}
	c += glow / 12.0 * bloom * 3.0;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	c *= mix(shadow_tint, light_tint, smoothstep(0.1, 0.75, l));
	vec2 d = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * smoothstep(0.32, 0.86, length(d * vec2(1.0, 0.82)));
	c += (rand(SCREEN_UV * 917.0 + vec2(TIME, -TIME) * 13.0) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
