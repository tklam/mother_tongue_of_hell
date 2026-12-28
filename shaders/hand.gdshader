shader_type spatial;
render_mode cull_back, fog_disabled;
// The player's hands: skin from a picture, plain cloth where the vertex alpha is 0. They never
// sink into complete darkness.
uniform sampler2D skin : source_color, filter_linear_mipmap;
void fragment() {
	vec3 c = mix(pow(COLOR.rgb, vec3(2.2)), texture(skin, UV).rgb, step(0.5, COLOR.a));
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 0.65;
	EMISSION = c * (0.16 - 0.12 * edge);
}
