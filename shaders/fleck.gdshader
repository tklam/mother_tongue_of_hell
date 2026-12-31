shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
#include "res://shaders/colours.gdshaderinc"
// Ash, snow, embers and dust: thin flakes, each of its own shape, that turn as they fall. Rain: drops drawn out along their way.
// One that drifts right past the eye would fill the screen for a frame or two, which looks like a flicker: so close to
// the camera they shrink to nothing.
uniform vec3 tint = vec3(1.0);
uniform int form = 0;                     // 0 torn flake, 1 snowflake, 2 ember, 3 soft speck, 4 rain, 5 drop of ink
varying float own;
varying float lit;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = length((VIEW_MATRIX * vec4(at, 1.0)).xyz);
	VERTEX *= smoothstep(1.4, 3.2, d);
	own = float(INSTANCE_ID % 97) / 97.0;
	lit = 1.0;
	float t = mod(TIME, 600.0) * (0.6 + own) * 2.0 + own * 40.0;
	if (form == 4) {
		vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - at);
		vec3 way = normalize(vec3(1.0, 16.0, 0.0));
		VERTEX = normalize(cross(way, eye)) * VERTEX.x + way * VERTEX.y;
	} else {
		if (form != 3 && form != 5) {
			// Thin things tumble: seen from the side they nearly vanish, and flash as they turn.
			float c = cos(t);
			float s = sin(t);
			VERTEX.xy = mat2(vec2(cos(t * 0.7), sin(t * 0.7)), vec2(-sin(t * 0.7), cos(t * 0.7))) * VERTEX.xy;
			VERTEX.y *= mix(1.0, abs(c), form == 1 ? 0.5 : 0.75);
			lit = 0.6 + 0.6 * abs(s);
		}
		VERTEX = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(at, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float soft = fwidth(r) + 0.05;
	float shape;
	vec3 c = tint * lit;
	if (form == 0) {
		float torn = 0.62 + 0.18 * sin(a * 3.0 + own * 50.0) + 0.12 * sin(a * 7.0 + own * 90.0);
		shape = smoothstep(torn + soft, torn - soft, r) * 0.9;
		c *= 0.6 + 0.6 * (p.x * 0.4 + 0.5);
	} else if (form == 1) {
		float arm = abs(mod(a, PI / 3.0) - PI / 6.0);
		float star = 0.34 + 0.6 * pow(arm / (PI / 6.0), 3.0);
		shape = smoothstep(star + soft * 2.0, star - soft, r);
	} else if (form == 2) {
		float torn = 0.5 + 0.2 * sin(a * 3.0 + own * 50.0);
		shape = smoothstep(torn + 0.45, torn - 0.3, r);
		c = c * (0.4 + 1.2 * smoothstep(0.7, 0.0, r)) + vec3(0.9, 0.6, 0.3) * smoothstep(0.35, 0.0, r);
	} else if (form == 3) {
		shape = pow(clamp(1.0 - r, 0.0, 1.0), 1.5);
	} else if (form == 5) {
		shape = smoothstep(0.75, 0.65, length(p * vec2(1.0, 0.8)));
		c *= 0.7 + 2.5 * smoothstep(0.3, 0.1, length(p - vec2(-0.2, -0.25)));
	} else {
		shape = (1.0 - abs(p.x)) * smoothstep(-1.0, 0.8, p.y) * smoothstep(1.0, 0.85, p.y) * 0.75;
	}
	ALBEDO = look_of(c);
	ALPHA = shape;
}
