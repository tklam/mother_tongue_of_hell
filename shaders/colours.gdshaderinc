// Vulkan hands colours to a shader as amounts of light and wants them back so; OpenGL (phones) hands and wants them as
// they look on the screen. With `light_of` around every colour that comes in and `look_of` around what goes out,
// a shader does its sums with light in both, and looks the same.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 light_of(vec3 c) {
	return mix(c / 12.92, pow((max(c, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
vec3 look_of(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
#else
vec3 light_of(vec3 c) {
	return c;
}
vec3 look_of(vec3 c) {
	return c;
}
#endif
