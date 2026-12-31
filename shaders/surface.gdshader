shader_type spatial;
render_mode cull_back;
#include "res://shaders/colours.gdshaderinc"
// The game's own colours with a real surface over them: its pattern, its relief, and years of weather. Three
// picture reads per pixel, laid out by place in the world, so models need no texture coordinates of their own.
uniform sampler2D paint : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 colour : source_color = vec4(1.0);
uniform bool dyed = false;                // colours come with the vertices
uniform sampler2DArray pattern : filter_linear_mipmap_anisotropic, repeat_enable;      // red: light and dark; green, blue: slope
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
varying float foot;                       // metres above where the model stands

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	foot = place.y - MODEL_MATRIX[3].y;
}

void fragment() {
	vec3 c = light_of(texture(paint, UV).rgb) * light_of(colour.rgb);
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
	vec3 out_there = normalize(facing);
	int side = up > 0.7 ? 1 : (n.x > n.z ? 0 : 2);
	vec2 at = side == 1 ? place.xz : (side == 0 ? place.zy * vec2(1.0, -1.0) : place.xy * vec2(1.0, -1.0));
	// Wide, slow changes from place to place, so that no two walls or stretches of road look the same.
	float wide = texture(pattern, vec3(at * 0.043 + vec2(0.31, 0.17), 4.0)).r;
	float old = clamp((wide - 0.5) * 3.2 + 0.5, 0.0, 1.0);
	vec3 t = texture(pattern, vec3(at * SIZE[layer], float(layer))).rgb;
	if (kind == 0 && up > 0.86) {
		// Bare earth shows through where the ground is worn; stones and tufts keep above it.
		int under = layer == 2 ? 4 : 2;
		vec3 u = texture(pattern, vec3(at.yx * SIZE[under] * 1.3, float(under))).rgb;
		float worn = smoothstep(-0.12, 0.12, old - 0.62 + (u.r - t.r) * 0.6);
		t = mix(t, u, worn);
		c = mix(c, c * vec3(0.8, 0.68, 0.58), worn * (layer == 3 ? 0.35 : 0.8));
	}
	float p = t.r;
	vec3 seen = c * mix(1.0, p * 2.0, much);
	seen *= mix(vec3(1.0), mix(vec3(0.76, 0.79, 0.84), vec3(1.16, 1.09, 1.0), old), 0.75 * much);
	if (kind == 1 && side != 1 && much > 0.1) {
		// Rain leaves streaks down a wall, and the street splashes its foot.
		float run = texture(pattern, vec3(at.x * 0.16, at.y * 0.012 + 0.4, 4.0), 3.0).r;
		float streaks = smoothstep(0.5, 0.36, run) * (0.35 + 0.65 * old);
		float splash = exp(-max(foot, 0.0) * 1.1) * (0.5 + p);
		seen *= 1.0 - 0.42 * streaks * much;
		seen *= mix(vec3(1.0), vec3(0.5, 0.46, 0.42), clamp(splash, 0.0, 1.0) * 0.75 * much);
	}
	// The relief, turned from the picture's right and down into the world's.
	vec2 s = (t.gb * 2.0 - 1.0) * much * (1.0 - smoothstep(18.0, 45.0, -VERTEX.z));
	vec3 lean = side == 1 ? vec3(s.x, 0.0, s.y) : (side == 0 ? vec3(0.0, -s.y, s.x) : vec3(s.x, -s.y, 0.0));
	lean -= out_there * dot(lean, out_there);
	vec3 bumpy = normalize(NORMAL - (VIEW_MATRIX * vec4(lean, 0.0)).xyz * 1.15);
	ROUGHNESS = 0.98 - 0.3 * p;
	SPECULAR = 0.3;
	if (kind == 1 && much < strength * 0.5) {
		ROUGHNESS = 0.12;              // glass
		SPECULAR = 0.7;
	} else if (wet > 0.0 && up > 0.9 && (kind == 3 || kind == 0)) {
		float deep = texture(pattern, vec3(place.xz * 0.032, 4.0), 3.0).r + (p - 0.5) * 0.06;
		float pool = (1.0 - smoothstep(0.41 + 0.05 * wet, 0.45 + 0.05 * wet, deep)) * (kind == 0 && COLOR.a > 0.5 ? 0.3 : 1.0);
		float damp = wet * 0.5 + pool * 0.5;
		seen *= 1.0 - 0.4 * damp;
		ROUGHNESS = mix(ROUGHNESS, 0.06, max(pool, wet * 0.45));
		SPECULAR = mix(0.3, 1.0, pool);
		bumpy = mix(bumpy, NORMAL, pool);
		// Skies here are so dark that a true mirror hardly shows: a stronger one, most at a low angle.
		float steep = clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0);
		float mirror = 0.12 + 0.88 * pow(1.0 - steep, 3.0);
		EMISSION = look_of(mix(light_of(sky_low), light_of(sky_high), smoothstep(0.05, 0.75, steep)) * mirror * (pool + 0.15 * wet) * 1.6);
	}
	ALBEDO = look_of(seen);
	NORMAL = normalize(bumpy);
}
