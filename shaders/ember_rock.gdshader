shader_type spatial;
#include "res://shaders/colours.gdshaderinc"
// Burnt rock with fire in its cracks: the ring of a gate, and what a blast throws about (`cooling`).
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.25, 0.1);
uniform float often = 0.35;
uniform float glowing = 2.5;
uniform bool cooling = false;
varying vec3 at;
varying vec3 facing;
varying float left;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	if (cooling) {                       // one that flies right past the eye would cover everything
		VERTEX *= smoothstep(1.5, 5.0, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz));
	}
	left = cooling ? pow(1.0 - INSTANCE_CUSTOM.y, 2.0) : 1.0;
}

void fragment() {
	vec3 n = abs(facing);
	vec2 p = n.y > n.x && n.y > n.z ? at.xz : (n.x > n.z ? at.zy : at.xy);
	vec3 w = texture(wisps, p * often).rgb;
	vec3 v = texture(wisps, p * often * 2.7 + 0.3).rgb;
	float crack = smoothstep(0.25, 0.95, w.b) + smoothstep(0.5, 1.0, v.b) * 0.35;
	float pulse = 0.65 + 0.35 * sin(mod(TIME, 628.0) * 1.7 + w.r * 9.0);
	ALBEDO = look_of(vec3(0.075, 0.06, 0.06) * (0.35 + 0.9 * w.r + 0.5 * v.r) * (1.0 - 0.6 * v.b));
	ROUGHNESS = 0.85 - 0.3 * v.r;
	SPECULAR = 0.4;
	vec3 c = light_of(tint);
	EMISSION = look_of((c * crack * glowing + vec3(1.0, 0.7, 0.4) * pow(crack, 4.0) * 0.4) * pulse * left);
}
