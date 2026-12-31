shader_type spatial;
#include "res://shaders/colours.gdshaderinc"
// The demons' skins: colours come with the vertices, as amounts of light; what they feel like (scales, fur, wet flesh, leather,
// cloth, bone, metal, warts) comes from a slope and a height read from assets/hides.png, laid on from the two sides that see
// the surface best. Two picture reads per pixel.
uniform sampler2DArray hides : filter_linear_mipmap, repeat_enable;
uniform int feel = 0;                     // in the order of tools/make_hides.py
uniform float often = 2.0;                // repeats per metre of the model
uniform float deep = 1.0;                 // how much it stands out
uniform float rough = 0.7;                // in the hollows
uniform float gloss = 0.0;                // how much smoother the heights are
uniform float metal = 0.0;
uniform float shine = 0.4;
uniform float sheen = 0.0;                // hairs that catch the light at the edge
uniform float shade = 0.6;                // how dark the hollows are
uniform bool dyed = true;
uniform vec4 colour : source_color = vec4(1.0);
varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 w = pow(abs(n), vec3(4.0));
	// The least important of the three sides is left out.
	w -= min(w.x, min(w.y, w.z));
	w /= w.x + w.y + w.z + 0.0001;
	vec3 p = at * often;
	vec3 slope = vec3(0.0);               // in the space of the model
	float h = 0.0;
	// Upright patterns run down the body: the picture's own down is the model's down.
	if (w.x > 0.0) {
		vec3 t = textureGrad(hides, vec3(p.z, -p.y, float(feel)), vec2(dFdx(p.z), -dFdx(p.y)), vec2(dFdy(p.z), -dFdy(p.y))).rgb;
		slope += w.x * vec3(0.0, 1.0 - t.g * 2.0, t.r * 2.0 - 1.0);
		h += w.x * t.b;
	}
	if (w.y > 0.0) {
		vec3 t = textureGrad(hides, vec3(p.x, p.z, float(feel)), vec2(dFdx(p.x), dFdx(p.z)), vec2(dFdy(p.x), dFdy(p.z))).rgb;
		slope += w.y * vec3(t.r * 2.0 - 1.0, 0.0, t.g * 2.0 - 1.0);
		h += w.y * t.b;
	}
	if (w.z > 0.0) {
		vec3 t = textureGrad(hides, vec3(p.x, -p.y, float(feel)), vec2(dFdx(p.x), -dFdx(p.y)), vec2(dFdy(p.x), -dFdy(p.y))).rgb;
		slope += w.z * vec3(t.r * 2.0 - 1.0, 1.0 - t.g * 2.0, 0.0);
		h += w.z * t.b;
	}
	vec3 bent = normalize(n + (slope - n * dot(slope, n)) * deep);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bent - n, 0.0)).xyz / length(MODEL_MATRIX[1].xyz));
	vec3 c = light_of(colour.rgb) * (dyed ? COLOR.rgb : vec3(1.0));
	c *= mix(1.0 - shade, 1.0 + shade * 0.5, h);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	c *= 1.0 + sheen * edge * (0.4 + 1.6 * h);
	ALBEDO = look_of(c);
	ROUGHNESS = clamp(rough - gloss * h, 0.08, 1.0);
	METALLIC = metal;
	SPECULAR = shine;
}
