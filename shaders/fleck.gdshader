shader_type spatial;
render_mode unshaded, shadows_disabled;
// Rain, snow and embers. One that drifts right past the eye would fill the screen for a frame or
// two, which looks like a flicker: so close to the camera they shrink to nothing.
uniform vec3 tint = vec3(1.0);

void vertex() {
	float d = length((VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz);
	VERTEX *= smoothstep(1.4, 3.2, d);
}

void fragment() {
	ALBEDO = tint;
}
