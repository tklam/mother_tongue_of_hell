shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/colours.gdshaderinc"
// Fire that turns to smoke: sixteen moments of a simulated explosion (tools/make_effects.py), played over a particle's life.
// Fire adds light, smoke hides what is behind it.
uniform sampler2D blast : filter_linear_mipmap;
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.4, 0.08);
uniform float smoke = 0.55;
uniform float hot = 1.15;
uniform float from = 0.0;                 // where in the sixteen moments it starts, 0 to 1
varying float moment;
varying vec2 off;
varying float near_by;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	float turn = INSTANCE_CUSTOM.x + float(INSTANCE_ID % 7) * 0.9;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xy = spin * VERTEX.xy;
	moment = mix(from, 1.0, clamp(INSTANCE_CUSTOM.y, 0.0, 0.999)) * 14.99;
	off = vec2(float(INSTANCE_ID % 5) * 0.37, float(INSTANCE_ID % 3) * 0.61);
	near_by = smoothstep(1.0, 5.5, length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

vec3 frame(float n, vec2 uv) {
	return textureLod(blast, (vec2(mod(n, 4.0), floor(n / 4.0)) + clamp(uv, 0.01, 0.99)) / 4.0, 0.0).rgb;
}

void fragment() {
	float n = floor(moment);
	vec3 a = mix(frame(n, UV), frame(n + 1.0, UV), moment - n);
	// The curls inside.
	float curl = texture(wisps, UV * 0.55 + off + vec2(0.0, moment * 0.012)).r;
	float heat = a.r * (0.35 + 1.1 * curl);
	float thick = a.g * smoothstep(moment * 0.045 - 0.25, moment * 0.045 + 0.3, curl);
	vec3 t = light_of(tint);
	vec3 fire = t * smoothstep(0.03, 0.55, heat) + (t * 0.5 + vec3(0.5, 0.42, 0.28)) * smoothstep(0.45, 1.0, heat) * 1.6;
	vec3 grey = (vec3(0.05, 0.043, 0.045) + t * 0.05) * (0.4 + 1.3 * a.b) * (0.6 + 0.8 * curl);
	float cover = thick * smoke * COLOR.a * near_by;
	ALBEDO = look_of(fire * hot * COLOR.a * near_by * COLOR.rgb) + look_of(grey) * cover;
	ALPHA = cover;
}
