shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Grey, speckled and streaked: someone who has stood here a long time.
varying vec3 at;

float grain(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float g = grain(at * 90.0) * .5 + grain(at * 31.0) * .3 + grain(vec3(at.x * 40.0, at.y * 5.0, at.z * 40.0)) * .2;
	ALBEDO = mix(vec3(.25, .25, .28), vec3(.56, .56, .58), g);
}
