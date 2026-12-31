shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A spark, drawn out along the way it flies (its own Y), turned to the eye: white-hot in front, thinning out behind.
uniform vec3 tint : source_color = vec3(1.0, 0.5, 0.12);
uniform float strength = 3.0;
varying float left;

void vertex() {
	vec3 way = MODEL_MATRIX[1].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - at);
	vec3 side = normalize(cross(way, eye) + vec3(1e-5)) * length(MODEL_MATRIX[0].xyz);
	left = 1.0 - INSTANCE_CUSTOM.y;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(way, 0.0), vec4(eye, 0.0), vec4(at, 1.0));
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = 1.0 - UV.y;                 // 1 at the head
	float body = pow(across, 2.0) * pow(along, 1.8) * smoothstep(1.0, 0.9, along);
	float core = smoothstep(0.62, 1.0, across) * pow(along, 4.0) * smoothstep(1.0, 0.92, along);
	ALBEDO = (tint * COLOR.rgb * body + (tint * 0.4 + 0.6) * core) * strength * left;
}
