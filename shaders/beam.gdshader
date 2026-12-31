shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A shaft of light: bright down the middle, nothing at the edges, with threads winding up it, fading towards the top.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.25, 0.1);
varying float up;
varying vec2 round_it;

void vertex() {
	up = UV.y * 2.0;              // the side of a cylinder uses the upper half of its texture
	round_it = vec2(UV.x, VERTEX.y);
}

void fragment() {
	float middle = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float t = mod(TIME, 200.0);
	vec3 a = texture(wisps, vec2(round_it.x + round_it.y * 0.03 + t * 0.05, round_it.y * 0.045 - t * 0.12)).rgb;
	vec3 b = texture(wisps, vec2(round_it.x * 2.0 - round_it.y * 0.05, round_it.y * 0.09 - t * 0.3)).rgb;
	float core = pow(middle, 3.0);
	ALBEDO = tint * (core * (0.45 + 0.7 * a.r) + middle * middle * (a.g * 0.9 + b.g * 0.5)) * mix(0.25, 1.1, clamp(up, 0.0, 1.0));
}
