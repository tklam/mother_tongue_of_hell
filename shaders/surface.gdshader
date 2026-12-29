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
uniform float wet = 0.0;                  // 0 dry, 1 after hours of rain: puddles that mirror the sky
// Repeats per metre, in the order of tools/make_surfaces.py.
const float SIZE[10] = { 0.35, 0.5, 0.35, 0.25, 0.3, 0.6, 0.35, 0.6, 0.7, 0.6 };
uniform vec3 sky_low : source_color = vec3(0.0);     // what puddles mirror: near the horizon and above
uniform vec3 sky_high : source_color = vec3(0.0);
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
	// The pattern stands out a little: the light finds its edges. No more pictures are read for it.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 rx = cross(dy, NORMAL);
	vec3 ry = cross(NORMAL, dx);
	float det = dot(dx, rx);
	float close_by = 1.0 - smoothstep(6.0, 22.0, -VERTEX.z);
	vec3 slope = sign(det) * (dFdx(p) * rx + dFdy(p) * ry) * 0.035 * much * close_by;
	vec3 bumpy = normalize(abs(det) * NORMAL - slope + NORMAL * 1e-7);
	ROUGHNESS = 0.98 - 0.3 * p;
	SPECULAR = 0.3;
	if (kind == 1 && much < strength * 0.5) {
		ROUGHNESS = 0.12;              // glass
		SPECULAR = 0.7;
	} else if (wet > 0.0 && up > 0.9 && (kind == 3 || kind == 0)) {
		float deep = texture(pattern, vec3(place.xz * 0.032, 4.0)).r + (p - 0.5) * 0.07;
		float pool = (1.0 - smoothstep(0.41 + 0.05 * wet, 0.45 + 0.05 * wet, deep)) * (kind == 0 && COLOR.a > 0.5 ? 0.3 : 1.0);
		float damp = wet * 0.5 + pool * 0.5;
		ALBEDO *= 1.0 - 0.4 * damp;
		ROUGHNESS = mix(ROUGHNESS, 0.06, max(pool, wet * 0.45));
		SPECULAR = mix(0.3, 1.0, pool);
		bumpy = mix(bumpy, NORMAL, pool);
		// Skies here are so dark that a true mirror hardly shows: a stronger one, most at a low angle.
		float steep = clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0);
		float mirror = 0.12 + 0.88 * pow(1.0 - steep, 3.0);
		EMISSION = mix(sky_low, sky_high, smoothstep(0.05, 0.75, steep)) * mirror * (pool + 0.15 * wet) * 1.6;
	}
	NORMAL = normalize(bumpy);
}
