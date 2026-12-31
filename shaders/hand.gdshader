shader_type spatial;
render_mode cull_back, fog_disabled;
#include "res://shaders/colours.gdshaderinc"
// The player's hands: skin from a picture, plain cloth where the vertex alpha is 0. They never
// sink into complete darkness.
uniform sampler2D skin : source_color, filter_linear_mipmap;
void fragment() {
	vec3 c = mix(pow(COLOR.rgb, vec3(2.2)), light_of(texture(skin, UV).rgb), step(0.5, COLOR.a));
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = look_of(c);
	ROUGHNESS = 0.65;
	EMISSION = look_of(c * (0.16 - 0.12 * edge));
}
