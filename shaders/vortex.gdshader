shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/colours.gdshaderinc"
// A hole into somewhere else, on a flat square: arms of fire wind down into the dark, and its edge burns.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.25, 0.1);
uniform float dark = 0.94;                // how much the hole hides
uniform float glowing = 1.0;
uniform float edge = 0.78;                // where the hole ends, 1 being the side of the square

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) / edge;
	float a = atan(p.y, p.x) / TAU;
	float t = mod(TIME, 400.0);
	float wind = log(max(r, 0.02));
	vec2 one = vec2(a * 2.0 + wind * 0.55 + t * 0.03, wind * 0.6 + t * 0.10);
	vec2 two = vec2(a * 3.0 + wind * 0.9 + t * 0.05, wind * 0.9 + t * 0.19);
	vec2 gx = dFdx(p) * 0.6 / max(r, 0.08);
	vec2 gy = dFdy(p) * 0.6 / max(r, 0.08);
	vec3 w = textureGrad(wisps, one, gx, gy).rgb;
	vec3 v = textureGrad(wisps, two, gx * 1.5, gy * 1.5).rgb;
	float inside = smoothstep(1.0, 0.94, r + (w.r - 0.5) * 0.1);
	float arms = pow(w.r, 2.0) * 0.9 + w.g * 0.8 * v.r + v.g * 0.35;
	float depth = smoothstep(0.05, 1.0, r);
	vec3 c = light_of(tint);
	vec3 seen = c * arms * mix(0.06, 0.9, depth * depth) * inside;
	// The burning edge, with tongues that reach out over the ground.
	float out_there = r - 0.97 - (w.r - 0.35) * 0.16;
	float rim = exp(-abs(out_there) * 26.0) * (0.6 + 1.4 * v.g) + exp(-max(out_there, 0.0) * 9.0) * step(0.0, out_there) * v.r * 0.45;
	rim *= smoothstep(1.0 / edge, 1.05, r);
	seen += (c * 2.0 + vec3(0.25, 0.18, 0.1)) * rim;
	ALPHA = inside * dark;
	ALBEDO = look_of(seen * glowing);
}
