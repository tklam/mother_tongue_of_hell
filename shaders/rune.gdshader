shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A circle burnt into the ground by magic, on a flat square: rings, marks and a star, flickering like embers.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.15, 0.05);
uniform float inner = 0.6;                // the ring inside, as part of the outer one
uniform float points = 7.0;
uniform float strength = 1.6;
uniform float turning = 0.05;

float line(float d, float wide, float px) {
	return smoothstep(wide + px, wide - px * 0.5, abs(d)) + exp(-abs(d) / (wide * 3.5)) * 0.3;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.08;
	float r = length(p);
	float px = fwidth(r) + 0.0005;
	float t = mod(TIME, 600.0);
	float a = atan(p.y, p.x);
	float k = line(r - 0.97, 0.008, px) + line(r - 0.9, 0.004, px) * 0.8 + line(r - inner, 0.007, px) + line(r - inner + 0.05, 0.003, px) * 0.6;
	// Marks between the two outer rings, going round.
	float step_at = fract((a / TAU + t * turning * 0.1) * 72.0);
	k += smoothstep(0.2, 0.1, abs(step_at - 0.5)) * smoothstep(0.012, 0.0, abs(r - 0.935) - 0.018) * 0.7;
	// A star of straight lines, touching the inner ring.
	float turn = a - t * turning;
	float part = TAU / points;
	for (int i = 0; i < 2; i++) {
		float n = abs(mod(turn + part * 0.5 * float(i), part) - part * 0.5);
		float reach = r * cos(n - part * 0.5) - (inner - 0.05) * cos(part * (i == 0 ? 1.0 : 0.5));
		k += line(reach, 0.004, px) * step(r, inner - 0.04) * 0.7;
	}
	vec3 w = texture(wisps, p * 0.7 + vec2(t * 0.02, -t * 0.03)).rgb;
	vec3 v = texture(wisps, p * 0.35 - vec2(t * 0.03)).rgb;
	float ember = 0.35 + 1.1 * w.r + 0.9 * w.g;
	float haze = (w.g * 0.10 + v.r * 0.07) * smoothstep(1.0, 0.75, r);
	ALBEDO = (tint * (k * ember + haze) + vec3(1.0, 0.8, 0.6) * pow(min(k, 1.0), 3.0) * w.r * 0.3) * strength * smoothstep(1.08, 1.0, r) * COLOR.a;
}
