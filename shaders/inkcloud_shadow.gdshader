// A light behind the paper sky, and the shadow of whoever carries it. The paper glows golden round the lamp; the shadow is dark and sharp
// beside it and runs out softly further off, as ink does in wet paper. Sheet and lamp are measured in metres of her own world.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
#include "lib/air.gdshaderinc"
uniform sampler2D u_her : repeat_disable, filter_linear;      // her outline, alpha
uniform vec4 u_frame = vec4(-1.6, -0.1, 3.2, 2.4);            // what of her world that picture shows: left, bottom, width, height
uniform vec2 u_lamp = vec2(0.5, 1.0);
uniform vec2 u_paper = vec2(0.0);     // what moves is she, the grain of the paper stays
uniform float u_light = 0.0;
uniform float u_shade = 0.0;
uniform float u_bend = 0.0;           // she bends over the painting
varying vec3 v_dir;
varying vec2 v_q;

void vertex() {
	v_q = UV2;
	v_dir = mat3(MODEL_MATRIX) * VERTEX;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec4 back = PROJECTION_MATRIX * vec4(0.0, 0.0, -1500.0, 1.0);      // behind all there is. The sky is a ball: at the edge of the picture it is only half as deep as in the middle
	POSITION.z = back.z / back.w * POSITION.w;
}

float her(vec2 q, float soft) {
	float s = 0.0;
	for (int i = 0; i < 22; i++) {
		float k = float(i) + 0.5, a = k * 2.39996;
		vec2 p = q + vec2(cos(a), sin(a)) * soft * sqrt(k / 22.0);
		vec2 uv = (p - u_frame.xy) / u_frame.zw;
		s += textureLod(u_her, vec2(uv.x, 1.0 - uv.y), 0.0).a;
	}
	return s / 22.0;
}

void fragment() {
	float up = normalize(v_dir).y;
	vec2 at = v_q + u_paper;
	vec4 slow = textureLod(g_noise, at * 0.23, 0.0);
	vec4 fine = textureLod(g_noise, at * vec2(0.9, 1.3) + 0.3, 0.0);
	vec4 fibre = textureLod(g_noise, at * vec2(2.1, 5.3), 0.0);
	float grain = slow.r * 0.5 + fine.g * 0.3 + fibre.b * 0.2 - 0.5;
	float day = smoothstep(0.10, 0.55, luma(g_horizon));

	// light through paper: a white heart, a golden field, and a warmth far round it
	float d = length((v_q - u_lamp) * vec2(1.0, 1.06)) * (1.0 - 0.30 * grain);
	float wide = mix(1.0, 1.35, u_bend);
	float heart = exp(-d * d / (0.035 * wide));
	float field = exp(-d * d / (1.25 * wide * wide));
	float round_ = exp(-d / (1.15 * wide));
	float sink = smoothstep(-0.005, 0.15, up + 0.10 * (slow.g - 0.5));
	float lit = sat(field * mix(0.62, 0.72, u_bend) + round_ * 0.36) * (1.0 + 0.35 * grain) * u_light * sink * (1.0 - smoothstep(1.8, 3.2, d));
	vec3 gold = mix(vec3(1.00, 0.63, 0.25), vec3(1.02, 0.80, 0.45), sat(field * 0.8 + heart)) * (1.0 + 0.10 * u_bend) + vec3(0.45, 0.40, 0.28) * heart;
	gold *= mix(vec3(0.40, 0.30, 0.19), vec3(1.0), day);

	// her shadow
	float off = smoothstep(0.25, 1.75, d);
	float soft = mix(0.010, 0.095, off) + 0.022 * u_bend + 0.05 * (1.0 - u_shade);
	vec2 bleed = vec2(fine.r - 0.5, fine.b - 0.5) * mix(0.012, 0.055, off) + (fibre.rg - 0.5) * 0.010;
	float s = her(v_q + bleed, soft);
	s *= 1.0 - 0.72 * exp(-d * d * d * d * 7600.0);                                       // her lamp is paper, too
	float dark = s * mix(0.90, 0.46, off) * mix(1.0, 0.86, u_bend) * (1.0 + 0.45 * grain);
	dark += s * (1.0 - s) * 0.30 * (1.0 - 0.6 * off);                                  // ink gathers at the edge
	dark = sat(dark) * u_shade * smoothstep(0.0, 0.17, up + 0.12 * (slow.g - 0.5));
	vec3 ink = mix(vec3(0.010, 0.012, 0.020), vec3(0.105, 0.072, 0.050), day);

	ALPHA = 1.0 - (1.0 - lit) * (1.0 - dark);
	ALBEDO = (gold * lit * (1.0 - dark) + ink * dark) / max(ALPHA, 1e-4);
}
