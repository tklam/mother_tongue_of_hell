shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Neural networks as papers draw them, in one mesh. A link is a thin ribbon from VERTEX to CUSTOM0, turned to the eye; a node is a
// circle (CUSTOM0.w = 1). UV2.x is its place in the order in which they light up. Signals run along the links that are lit.
uniform float grown = 0.0;                // how much of it is lit, 0 to 1
uniform float blaze = 0.0;                // all of it at once, at the end
uniform float faint = 0.05;               // what is not lit yet
uniform float wide = 0.03;
uniform float round_it = 0.3;             // of a node
uniform float gain = 1.0;                 // thousands of links lie over each other in the large one
varying float order;
varying float own;
varying float is_node;
varying float near_by;                    // nothing right before the eye

void vertex() {
	order = UV2.x;
	own = UV2.y;
	is_node = CUSTOM0.w;
	vec4 a = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	near_by = smoothstep(4.0, 11.0, -a.z);
	if (is_node > 0.5) {
		a.xy += (UV * 2.0 - 1.0) * round_it * 1.6;
	} else {
		// Never thinner than a pixel or so, or it would crawl.
		float w = max(wide, -a.z * 0.0009);
		vec4 b = MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0);
		vec2 way = normalize((b.xy / max(-b.z, 0.1) - a.xy / max(-a.z, 0.1)) * (UV.y < 0.5 ? 1.0 : -1.0) + vec2(1e-6));
		a.xy += vec2(-way.y, way.x) * (UV.x * 2.0 - 1.0) * w * 1.6;
	}
	POSITION = PROJECTION_MATRIX * a;
}

void fragment() {
	float lit = smoothstep(0.0, 0.004, grown - order);
	float fresh = lit * exp(-max(grown - order, 0.0) * 30.0);        // just lit: white-hot
	float t = mod(TIME, 300.0);
	vec3 c = COLOR.rgb;
	float k;
	if (is_node > 0.5) {
		float r = length(UV * 2.0 - 1.0) * 1.6;
		float px = fwidth(r) + 0.02;
		float rim = smoothstep(0.14 + px, 0.14 - px * 0.5, abs(r - 0.86));
		float body = smoothstep(1.0, 0.9, r) * (0.28 + 0.14 * sin(t * 3.0 + own * 40.0) + 0.35 * blaze);
		float halo = pow(max(1.0 - r / 1.6, 0.0), 2.0) * 0.5 * (0.4 + blaze);
		k = (rim * 1.1 + body + halo) * (faint * 1.5 + lit);
	} else {
		float across = 1.0 - abs(UV.x * 2.0 - 1.0);
		float run = fract(UV.y - t * (0.4 + 0.6 * own) + own * 9.0);
		k = across * (faint + lit * (0.42 + 1.5 * pow(run, 12.0))) * gain * (1.0 + 0.7 * blaze);
	}
	k *= near_by;
	ALBEDO = c * k + vec3(1.0, 0.95, 0.85) * k * (fresh * 1.5 + blaze * 0.08);
}
