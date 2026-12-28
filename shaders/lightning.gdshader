shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A bolt: UV.x runs across it. A white core in a violet glow. Bodies of cloud light use UV2.x = 1.
uniform vec3 tint : source_color = vec3(0.62, 0.66, 1.0);
uniform float power = 0.0;

void fragment() {
	float off = abs(UV.x * 2.0 - 1.0);
	float bolt = smoothstep(0.34, 0.12, off) * 1.6 + pow(1.0 - off, 3.0) * 0.45;
	float r = length(UV * 2.0 - 1.0);
	float cloud = pow(max(0.0, 1.0 - r), 2.0) * 0.55;
	float whole = mix(bolt * COLOR.a, cloud, UV2.x);
	ALBEDO = mix(tint, vec3(1.0), smoothstep(0.34, 0.1, off) * (1.0 - UV2.x)) * whole * power;
}
