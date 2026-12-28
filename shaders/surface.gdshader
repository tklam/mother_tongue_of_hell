shader_type spatial;
render_mode cull_back;
// The game's own colours with the pattern of a real surface over them: one extra picture read per
// pixel, laid out by place in the world, so models need no texture coordinates of their own.
uniform sampler2D paint : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 colour : source_color = vec4(1.0);
uniform bool dyed = false;                // colours come with the vertices
uniform sampler2DArray pattern : filter_linear_mipmap, repeat_enable;
uniform int kind = 2;                     // 0 land, 1 building, 2 anything else, 3 paved road
uniform int low = 1;                      // land: the ground. building: its walls
uniform int high = 2;                     // land: the road. building: a flat roof or floor
uniform bool wild = false;                // trees and rocks: toy colours become natural ones
uniform float strength = 1.0;
// Repeats per metre, in the order of tools/make_surfaces.py.
const float SIZE[10] = { 0.35, 0.5, 0.35, 0.25, 0.3, 0.6, 0.35, 0.6, 0.7, 0.6 };
varying vec3 place;
varying vec3 facing;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb * colour.rgb;
	if (dyed) {
		c *= pow(COLOR.rgb, vec3(2.2));
	}
	vec3 n = abs(facing);
	float up = n.y / max(length(facing), 0.001);
	int layer = low;
	float much = strength;
	if (kind == 0) {
		layer = up < 0.86 ? 4 : (COLOR.a < 0.5 ? high : low);
	} else if (kind == 1) {
		layer = up > 0.95 ? high : (up > 0.3 ? 7 : low);
		// Window panes stay smooth.
		much *= 1.0 - smoothstep(1.1, 1.35, c.b / max(c.r, 0.01));
	} else if (kind == 2) {
		layer = c.g > c.r * 1.12 && c.g > c.b * (wild ? 0.95 : 1.05) ? 1 : (c.r > c.b * 1.5 ? 9 : 4);
		if (wild) {
			float l = dot(c, vec3(0.3, 0.6, 0.1));
			c = layer == 1 ? vec3(0.42, 0.55, 0.2) * l : (layer == 9 ? vec3(0.62, 0.45, 0.32) * l : mix(c, vec3(0.62, 0.6, 0.56) * l, 0.75));
		}
	} else {
		layer = c.r + c.g + c.b > 0.9 ? 6 : 0;
	}
	vec2 at = up > 0.7 ? place.xz : (n.x > n.z ? place.zy * vec2(1.0, -1.0) : place.xy * vec2(1.0, -1.0));
	float p = texture(pattern, vec3(at * SIZE[layer], float(layer))).r;
	ALBEDO = c * mix(1.0, p * 2.0, much);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
