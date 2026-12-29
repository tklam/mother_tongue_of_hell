shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A soft disc of light facing the camera: a glow that costs only the few pixels it covers.
uniform vec3 tint : source_color = vec3(1.0, 0.4, 0.08);
uniform float strength = 1.0;
uniform float beat = 0.0;

varying float near_by;                    // 0 right before the eye, where it would fill the screen for a moment

void vertex() {
	float size = min(1.0, length(MODEL_MATRIX[0].xyz));       // the light between the hands is small and close
	near_by = smoothstep(0.4 * size, 1.6 * size, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz));
	float s = length(MODEL_MATRIX[0].xyz) * (1.0 + beat * sin(TIME * 5.0 + MODEL_MATRIX[3].x));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	float d = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = tint * COLOR.rgb * strength * d * d * d * near_by;
	ALPHA = COLOR.a;
}
