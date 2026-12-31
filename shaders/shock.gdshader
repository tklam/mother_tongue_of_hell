shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The first moment of a blast: a flash with rays, and a wave of torn fire running outwards. Turned to the eye.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.5, 0.12);
uniform float age = 0.0;                  // 0 to 1
uniform float seed = 0.0;
uniform int form = 0;                     // the wave. 0 torn fire, 1 a star of ice, 2 a circle of runes, 3 lightning, 4 splashed ink, 5 a spiral of mist
varying float near_by;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	near_by = smoothstep(0.6, 2.4, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	vec3 w = textureGrad(wisps, vec2(a * 2.0 + seed, r * 0.35 - age * 0.3), dFdx(p) * 0.4, dFdy(p) * 0.4).rgb;
	// The wave, ragged on the inside and sharp in front.
	float front = 0.94 * (1.0 - pow(1.0 - age, 2.4)) - (w.r - 0.5) * 0.09;
	float behind = front - r;
	float wide = 0.05 + 0.2 * age;
	float wave = smoothstep(-0.012, 0.008, behind) * exp(-max(behind, 0.0) / wide) * (0.25 + 1.5 * w.g + 0.5 * w.r) * pow(1.0 - age, 1.3);
	if (form == 1) {
		float spikes = texture(wisps, vec2(a * 2.0 + seed, seed)).b + 0.5 * abs(fract(a * 11.0 + seed) - 0.5);
		float reach = (1.0 - pow(1.0 - age, 5.0)) * (0.42 + 0.5 * spikes);
		wave = smoothstep(reach, reach - 0.05, r) * (0.12 + 0.9 * smoothstep(0.12, 0.0, reach - r) + 0.9 * smoothstep(0.6, 1.0, textureGrad(wisps, p * 0.6 + seed, dFdx(p), dFdy(p)).b)) * pow(1.0 - age, 1.2);
	} else if (form == 2) {
		float size = 0.9 * (1.0 - pow(1.0 - age, 4.0)) + 0.02;
		float q = r / size;
		float turn = a + age * 0.25 + seed;
		float lines = smoothstep(0.022, 0.006, abs(q - 1.0)) + smoothstep(0.016, 0.004, abs(q - 0.86)) + smoothstep(0.018, 0.004, abs(q - 0.5)) * 0.8;
		float marks = step(0.88, q) * step(q, 0.98) * step(0.45, fract(turn * 36.0)) * step(0.3, texture(wisps, vec2(floor(turn * 36.0) * 0.173, 0.3)).r);
		float part = TAU / 6.0;
		float n = abs(mod(turn * TAU, part) - part * 0.5);
		float star = smoothstep(0.018, 0.004, abs(q * cos(n) - 0.43)) * step(q, 0.87);
		wave = (lines + marks * 0.7 + star * 0.8) * pow(1.0 - age, 0.8) * (0.7 + 0.6 * w.r);
	} else if (form == 3) {
		float jump = floor(age * 9.0) * 0.31 + seed;
		float arc = textureGrad(wisps, vec2(a * 2.0 + jump, r * 0.22 + jump), dFdx(p) * 0.3, dFdy(p) * 0.3).g;
		float arc2 = textureGrad(wisps, p * 0.42 + jump * 1.7, dFdx(p) * 0.42, dFdy(p) * 0.42).g;
		wave = (pow(arc, 3.0) * 1.3 + pow(arc2, 3.0) * 1.2) * smoothstep(1.0, 0.35, r) * smoothstep(0.0, 0.05, age) * pow(1.0 - age, 1.5) * 1.5;
	} else if (form == 4) {
		float blot = texture(wisps, vec2(a * 2.0 + seed, seed * 1.3)).r;
		float reach = (1.0 - pow(1.0 - age, 6.0)) * (0.25 + 0.75 * blot * blot);
		wave = smoothstep(0.05, 0.0, abs(r - reach)) * 0.8 * pow(1.0 - age, 1.2);
	} else if (form == 5) {
		vec3 m = textureGrad(wisps, vec2(a * 2.0 + r * 0.9 - age * 0.8 + seed, r * 0.5 - age * 0.5), dFdx(p) * 0.5, dFdy(p) * 0.5).rgb;
		wave = (m.g * 0.9 + m.r * m.r * 0.5) * smoothstep(0.95, 0.3, r) * smoothstep(0.0, 0.2, age) * pow(1.0 - age, 1.4) * 1.3;
	}
	// The flash is over in a third of the time.
	float early = clamp(1.0 - age * 3.0, 0.0, 1.0);
	float rays = textureLod(wisps, vec2(a * 3.0 + seed * 1.7, seed), 1.0).r;
	float flash = pow(clamp(1.0 - r / (0.35 + 0.75 * rays * rays), 0.0, 1.0), 2.0) * early * early;
	float heart = pow(clamp(1.0 - r * 2.6, 0.0, 1.0), 2.0) * early;
	ALBEDO = (tint * (wave * 1.5 + flash * 1.8) + (tint * 0.3 + 0.7) * (heart * 2.0 + wave * wave * 0.25)) * near_by * smoothstep(1.0, 0.93, r);
}
