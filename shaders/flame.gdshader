shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A ball of fire: a white-hot heart, licking flames from two layers of cheap noise, and a soft glow.
uniform vec3 tint : source_color = vec3(1.0, 0.4, 0.08);

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.3);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float t = mod(TIME, 60.0);
	float lick = noise(p * 4.0 + vec2(0.0, t * 5.0)) * 0.65 + noise(p * 9.0 + vec2(3.0, t * 9.0)) * 0.35;
	// Flames reach further up than down.
	float d = length(p * vec2(1.0, p.y < 0.0 ? 0.8 : 1.15));
	float fire = smoothstep(0.62, 0.12, d + (lick - 0.5) * 0.5);
	float heart = smoothstep(0.3, 0.0, d);
	float glow = pow(clamp(1.0 - length(p), 0.0, 1.0), 2.5);
	ALBEDO = tint * (fire * 1.6 + glow * 0.8) + vec3(1.0, 0.85, 0.55) * (heart * 1.4 + fire * fire * 0.35);
}
