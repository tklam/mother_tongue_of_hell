shader_type spatial;
render_mode unshaded, shadows_disabled;
// The dance floor: tiles that take turns to light up on the beat, fading into the dark at the edge.
uniform vec3 one : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 two : source_color = vec3(0.5, 0.1, 0.8);
uniform float beat = 0.0;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = floor(place.xz / 1.1);
	vec2 in_cell = fract(place.xz / 1.1) - 0.5;
	float turn = floor(beat);
	float dice = fract(sin(dot(cell, vec2(12.9, 78.2)) + turn * 3.7) * 437.5);
	float lit = step(0.6, dice) * exp(-fract(beat) * 1.8);
	float tile = smoothstep(0.48, 0.42, max(abs(in_cell.x), abs(in_cell.y)));
	vec3 c = mix(one, two, step(0.5, fract((cell.x + cell.y) * 0.5)));
	ALBEDO = c * tile * (0.05 + 0.5 * lit) * smoothstep(7.5, 2.0, length(place.xz));
}
