// The contour line: one sheet over the picture that finds where a near form stands before something far behind it, and sets a broken
// line of ink just outside. Its width and darkness belong to the place on the rock, so it stays put when one walks. Thin things
// (grass, twigs) are too narrow to get one, near things have their own drawing, far ranges have none.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, blend_mix, fog_disabled;
#include "lib/air.gdshaderinc"
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float u_wide = 0.0030;    // of the picture's height
uniform float u_much = 1.0;

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

float far_at(vec2 uv, vec2 lens) { return lens.x / max(textureLod(u_depth, uv, 0.0).r + lens.y, 1e-6); }

void fragment() {
	vec2 lens = vec2(PROJECTION_MATRIX[3][2], PROJECTION_MATRIX[2][2]);
	float here = far_at(SCREEN_UV, lens);
	vec2 k = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * u_wide;
	float first = 1e9;
	for (int i = 0; i < 4; i++) {
		float a = float(i) * 1.5707963 + 0.4;
		first = min(first, far_at(SCREEN_UV + vec2(cos(a), sin(a)) * k, lens));
	}
	if (first > 460.0 || here < first * 1.10 + 3.0) discard;
	// the place on the form this line belongs to
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz / -v.z * first, 1.0)).xyz;
	float size = 0.04 * exp2(-floor(log2(max(first, 12.0) / 12.0)));
	vec2 q = p.xz + p.y * vec2(0.71, -0.52);
	float press = textureLod(g_noise, q * size * 2.0, 0.0).r * 0.65 + textureLod(g_noise, q * size * 7.0, 0.0).g * 0.35;
	float wide = mix(0.25, 1.0, smoothstep(0.36, 0.66, press));
	float in_form = 0.0;
	vec2 inward = vec2(0.0);
	for (int i = 0; i < 10; i++) {
		float a = float(i) * 0.6283185;
		vec2 to = vec2(cos(a), sin(a));
		float hit = step(far_at(SCREEN_UV + to * k * wide, lens) * 1.08 + 2.5, here);
		in_form += hit;
		inward += to * hit;
	}
	// only a body of some breadth has an outline, not a shelf of needles: in a gap between those the hits lie all round
	if (length(inward) < 0.38 * in_form) discard;
	inward = normalize(inward + 1e-4) * k;
	if (far_at(SCREEN_UV + inward * 4.0, lens) > first * 1.2 + 3.0 || far_at(SCREEN_UV + inward * 9.0, lens) > first * 1.2 + 6.0) discard;
	float line = smoothstep(0.17, 0.40, in_form * 0.1) * smoothstep(0.33, 0.44, press);
	float moon = smoothstep(0.4, 0.9, g_sky.z);
	vec4 haze = haze_at(CAMERA_POSITION_WORLD, p, 0.0);
	ALBEDO = mix(mix(vec3(0.012, 0.013, 0.017), g_horizon * 1.6, moon), haze.rgb, haze.a * 0.7);
	ALPHA = u_much * line * mix(0.92, 0.35, smoothstep(40.0, 300.0, first)) * smoothstep(9.0, 16.0, first) * (1.0 - smoothstep(260.0, 440.0, first)) * (1.0 - haze.a * 0.6);
}
