shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://shaders/colours.gdshaderinc"
// The dance floor: tiles that take turns to glow, fading into the dark at the edge. They swell and fade over eight
// beats, never at once: flashing on every beat flickered, and is bad for people sensitive to light.
uniform vec3 one : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 two : source_color = vec3(0.5, 0.1, 0.8);
uniform float beat = 0.0;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float dice(vec2 cell, float turn) {
	return step(0.6, fract(sin(dot(cell, vec2(12.9, 78.2)) + mod(turn, 64.0) * 3.7) * 437.5));
}

void fragment() {
	vec2 at = place.xz / 1.1;
	vec2 cell = floor(at);
	vec2 in_cell = abs(fract(at) - 0.5);
	float bar = beat / 8.0;
	float lit = mix(dice(cell, floor(bar)), dice(cell, floor(bar) + 1.0), smoothstep(0.0, 1.0, fract(bar)));
	// Lines never thinner than a pixel or two; far away, where they would shimmer, they melt into the tiles.
	vec2 px = fwidth(at);
	vec2 soft = max(px, vec2(0.03));
	vec2 edge = 1.0 - smoothstep(vec2(0.45) - soft, vec2(0.45) + soft, in_cell);
	edge = mix(edge, vec2(0.9), smoothstep(0.15, 0.5, px));
	vec3 c = mix(light_of(one), light_of(two), mix(mod(cell.x + cell.y, 2.0), 0.5, smoothstep(0.15, 0.5, max(px.x, px.y))));
	ALBEDO = look_of(c * edge.x * edge.y * (0.07 + 0.22 * lit) * smoothstep(7.5, 2.0, length(place.xz)));
}
