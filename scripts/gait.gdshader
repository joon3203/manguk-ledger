shader_type canvas_item;
// Legs that actually scissor: everything below leg_top splits at centre and swings in opposite
// directions, and the lifted foot rises. The quad is widened so feet aren't clipped mid-stride.
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float phase = 0.0;
uniform float amount = 0.0;
uniform float leg_top = 0.72;
uniform float pad = 0.2;
uniform vec3 rim = vec3(0.0);
uniform float bend = 0.0;
uniform float head = 0.0;
uniform float front = 1.0;

varying vec2 local;

void vertex() {
	VERTEX.x *= 1.0 + 2.0 * pad;
	vec2 p = (UV - region.xy) / region.zw;
	local = vec2((p.x - 0.5) * (1.0 + 2.0 * pad) + 0.5, p.y);
}

vec4 take(sampler2D tex, vec2 q) {
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) {
		return vec4(0.0);
	}
	return texture(tex, region.xy + q * region.zw);
}

void fragment() {
	vec2 p = local;
	// Above the hips the body leans; the head nods on top of that. Feet stay planted.
	if (p.y < leg_top) {
		p.x -= front * bend * (leg_top - p.y);
		if (p.y < 0.26) {
			p.x -= front * head * (1.0 - p.y / 0.26);
			p.y -= abs(head) * 0.35 * (1.0 - p.y / 0.26);
		}
	}
	if (amount <= 0.0005 || p.y < leg_top) {
		COLOR = take(TEXTURE, p) * COLOR;
	} else {
		// Two full copies of the lower body stride past each other, the far one darker:
		// slicing the legs in half is what made feet look paper thin.
		float k = (p.y - leg_top) / (1.0 - leg_top);
		float d = amount * sin(phase) * k;
		float lift_near = max(0.0, cos(phase)) * 0.028 * k;
		float lift_far = max(0.0, -cos(phase)) * 0.028 * k;
		vec4 near = take(TEXTURE, vec2(p.x + d, p.y + lift_near));
		vec4 far = take(TEXTURE, vec2(p.x - d, p.y + lift_far));
		far.rgb *= 0.62;
		COLOR = (near.a > 0.5 ? near : far) * COLOR;
	}
	// Light catches the top and sides of the silhouette, which keeps people readable in dark scenes.
	// Character art is dark against the painted scenery; lift it so people stand out.
	COLOR.rgb *= 1.32;
	if (COLOR.a > 0.5) {
		vec2 st = TEXTURE_PIXEL_SIZE;
		float up = 1.0 - take(TEXTURE, p - vec2(0.0, st.y)).a;
		float l = 1.0 - take(TEXTURE, p - vec2(st.x, 0.0)).a;
		float r = 1.0 - take(TEXTURE, p + vec2(st.x, 0.0)).a;
		COLOR.rgb += rim * clamp(up * 0.75 + (l + r) * 0.3, 0.0, 1.0);
	}
}
