shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A shaft of light: bright down the middle, nothing at the edges, fading towards the top.
uniform vec3 tint : source_color = vec3(1.0, 0.25, 0.1);
varying float up;

void vertex() {
	up = UV.y * 2.0;              // the side of a cylinder uses the upper half of its texture
}

void fragment() {
	float middle = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint * middle * middle * middle * mix(0.25, 1.1, clamp(up, 0.0, 1.0)) * (0.9 + 0.1 * sin(TIME * 3.0 + up * 40.0));
}
