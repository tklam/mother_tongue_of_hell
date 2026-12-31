shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// What demons throw. 0: a ball of fire, a white-hot heart in rolling flames whose tongues are torn upwards. 1: a bubble of acid that
// boils. 2: a ball of lightning. 3: a black sun that swallows light. 4: a ghost light, a cold flame with a long tail.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0, 0.4, 0.08);
uniform int form = 0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float t = mod(TIME, 60.0);
	vec2 way = p * 0.32 / (0.6 + 0.5 * length(p));          // bulges like a ball
	vec3 a = texture(wisps, way + vec2(t * 0.11, t * 0.42)).rgb;
	vec3 b = texture(wisps, way * 1.9 + vec2(-t * 0.17, t * 0.75) + a.r * 0.12).rgb;
	float lick = a.r * 0.6 + b.r * 0.4;
	float d = length(p * vec2(1.0, p.y < 0.0 ? 0.72 : 1.2));
	float shape = d - (lick - 0.45) * (0.42 + 0.3 * max(-p.y, 0.0));
	float fire = smoothstep(0.6, 0.18, shape);
	float threads = (a.g * 0.6 + b.g * 0.8) * smoothstep(0.75, 0.3, shape);
	float heart = smoothstep(0.34, 0.0, d + (0.5 - b.r) * 0.16);
	float glow = pow(clamp(1.0 - length(p), 0.0, 1.0), 2.5);
	vec3 fire_ball = tint * (fire * (0.45 + 1.4 * lick) + threads * 1.1 + glow * 0.7) + (tint * 0.3 + vec3(0.7, 0.62, 0.45)) * (heart * 1.5 + threads * fire * 0.55);
	vec3 white = tint * 0.3 + vec3(0.7);
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU;
	if (form == 1) {
		vec2 q = p * (0.35 + 0.25 * r * r);                      // seen on the skin of a ball
		vec3 u = texture(wisps, q * 1.3 + vec2(t * 0.09, -t * 0.13)).rgb;
		vec3 v = texture(wisps, q * 2.6 - vec2(t * 0.16, t * 0.05)).rgb;
		float ball = smoothstep(0.56, 0.5, r + (u.r - 0.5) * 0.12);
		float skin = smoothstep(0.25, 0.55, r) * ball;
		ALBEDO = tint * (ball * (0.25 + 0.9 * u.b + 0.7 * v.b * u.r) + skin * 0.9 + glow * 0.8) + white * (pow(u.b, 4.0) * ball * 0.6 + smoothstep(0.12, 0.0, length(p - vec2(-0.18, -0.2))) * 0.8);
	} else if (form == 2) {
		float jump = floor(t * 14.0);
		vec3 u = texture(wisps, vec2(turn * 2.0 + jump * 0.37, r * 0.35 + jump * 0.19)).rgb;
		vec3 v = texture(wisps, p * 0.5 + jump * 0.23).rgb;
		float arcs = (pow(u.g, 2.0) + pow(v.g, 2.0) * 0.8) * smoothstep(1.0, 0.25, r);
		float core = smoothstep(0.3, 0.05, r);
		ALBEDO = tint * (arcs * 1.6 + glow * 1.1 + core) + white * (arcs * arcs * 0.9 + core * 0.9);
	} else if (form == 3) {
		vec3 u = texture(wisps, vec2(turn * 2.0 + t * 0.12, log(max(r, 0.03)) * 0.5 + t * 0.35)).rgb;
		float hole = smoothstep(0.24, 0.3, r);
		float corona = hole * exp(-(r - 0.27) * 5.5) * (0.35 + 1.2 * u.r + 0.9 * u.g) * smoothstep(1.0, 0.7, r);
		float ring = smoothstep(0.045, 0.0, abs(r - 0.29));
		ALBEDO = tint * corona * 1.5 + white * ring * 1.1;
	} else if (form == 4) {
		vec2 q = vec2(p.x + sin(p.y * 5.0 + t * 7.0) * 0.12 * max(-p.y, 0.0), p.y);
		vec3 u = texture(wisps, q * 0.4 + vec2(0.0, t * 0.6)).rgb;
		float w = length(q * vec2(1.6 + max(-p.y, 0.0) * 1.2, p.y < 0.0 ? 0.62 : 1.5)) - (u.r - 0.5) * 0.3;
		float body_of = smoothstep(0.6, 0.15, w);
		// Two hollow eyes.
		float eyes = smoothstep(0.1, 0.05, length((q - vec2(-0.13, 0.05)) * vec2(1.0, 0.7))) + smoothstep(0.1, 0.05, length((q - vec2(0.13, 0.05)) * vec2(1.0, 0.7)));
		ALBEDO = (tint * (body_of * (0.7 + 0.8 * u.g) + glow * 0.6) + white * pow(body_of, 3.0) * 0.55) * (1.0 - 0.9 * clamp(eyes, 0.0, 1.0));
	} else {
		ALBEDO = fire_ball;
	}
}
