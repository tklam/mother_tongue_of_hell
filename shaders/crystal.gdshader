shader_type spatial;
#include "res://shaders/colours.gdshaderinc"
// A gem with light caught inside: sharp faces, veins at two depths, bright edges.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.1, 0.6, 1.0);
uniform float glowing = 1.0;
uniform bool flying = false;              // splinters: gone right before the eye
varying vec3 at;

void vertex() {
	at = VERTEX;
	if (flying) {
		VERTEX *= smoothstep(1.5, 5.0, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz));
	}
}

void fragment() {
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 in_model = normalize((vec4(look, 0.0) * MODEL_MATRIX).xyz);
	vec3 deep = at - in_model * 0.22;
	vec3 a = texture(wisps, (at.xy + at.zz * 0.7) * 0.9).rgb;
	vec3 b = texture(wisps, (deep.xy + deep.zz * 0.7) * 0.6 + vec2(0.0, mod(TIME, 100.0) * 0.02)).rgb;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = light_of(tint);
	ALBEDO = look_of(c * 0.35);
	ROUGHNESS = 0.08 + 0.2 * a.r;
	SPECULAR = 0.9;
	METALLIC = 0.1;
	EMISSION = look_of((c * (0.25 + 0.9 * b.r * b.r + 0.9 * b.g + 0.25 * a.b) + (c * 0.5 + 0.35) * edge * 0.8) * glowing);
}
