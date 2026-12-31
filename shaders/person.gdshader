shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/colours.gdshaderinc"
// People halfway between a drawing and a photograph. Of a drawing: light and shade that meet at an edge, tinted
// shade, a bright rim. Of a photograph: light that falls off around the body, blood under the skin, a soft gloss,
// the weave of cloth. `drawn` mixes the two.
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float drawn : hint_range(0, 1) = .5;
uniform float skin = 0.0;          // each of these 0 or 1
uniform float hair = 0.0;
uniform float cloth = 0.0;
uniform float eye = 0.0;
uniform float cut = 0.0;           // see-through where the picture is
varying vec3 at;                   // on the body at rest, in metres

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec4 c = texture(picture, UV);
	if (cut > .5 && c.a < .5) {
		discard;
	}
	vec3 paint = light_of(c.rgb) * light_of(tint.rgb);
	// Cloth has threads, seen only from near by; further away they would flicker.
	float near = cloth * (1.0 - smoothstep(.25, 1.0, length(fwidth(at)) * 900.0));
	if (near > 0.0) {
		vec2 t = vec2(at.x + at.z, at.y) * 2600.0;
		paint *= 1.0 + near * (1.0 - drawn) * .16 * (sin(t.x + t.y) * sin(t.y - t.x));
	}
	// Folds and hollows look away from the sky: a little darker underneath.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	paint *= 1.0 - (1.0 - drawn) * .22 * (1.0 - eye) * smoothstep(.1, -.9, up);
	ALBEDO = look_of(paint);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	float photo = max(n, 0.0);
	float ink = smoothstep(.0, .1, n) * .85;
	float lit = mix(mix(photo, ink, drawn), .55, eye * .7);
	vec3 col = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += col * lit;
	// Where light turns to shade, skin glows red.
	float turning = smoothstep(-.35, .05, n) * (1.0 - smoothstep(.05, .4, n));
	DIFFUSE_LIGHT += col * skin * turning * vec3(.20, .06, .035);
	vec3 h = normalize(LIGHT + VIEW);
	float shine = max(dot(NORMAL, h), 0.0);
	float gloss = skin * .10 * pow(shine, 22.0) + cloth * .035 * pow(shine, 8.0) + eye * .5 * pow(shine, 90.0);
	// Hair: a band of light across the strands, with a drawn edge.
	float band = pow(shine, 16.0);
	gloss += hair * .10 * mix(band, smoothstep(.35, .85, band), drawn);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5) * smoothstep(-.1, .5, n);
	gloss += (1.0 - eye) * (.08 + .3 * max(max(ALBEDO.r, ALBEDO.g), ALBEDO.b)) * .7 * mix(rim, smoothstep(.25, .45, rim), drawn);
	SPECULAR_LIGHT += col * gloss;
}
