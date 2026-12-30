// The skin of a world from inside: old glass, or the paper of a scroll or a lantern. Nothing from afar; it shows when one comes near.
// UV: metres from the place where it will be broken.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords, fog_disabled;
#include "lib/air.gdshaderinc"
uniform sampler2D u_screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float u_crack = 0.0;      // how far the cracks have run, 0..1
uniform float u_gone = 0.0;       // how many of the pieces have fallen out, 0..1
uniform float u_paper = 0.0;      // 0 glass, 1 paper
uniform float u_near = 420.0;     // metres at which it begins to show
uniform float u_wide = 260.0;     // metres the cracks run

varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

const float ROUND = 26.0;
vec2 rnd(vec2 c) { return hash22(vec2(mod(c.x, ROUND), c.y) + 3.7); }

// distance to the nearest edge between two pieces, and the piece's own number
vec3 pieces(vec2 x) {
	vec2 n = floor(x);
	vec2 f = x - n;
	vec2 mg = vec2(0.0), mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 r = g + rnd(n + g) * 0.86 + 0.07 - f;
		float d = dot(r, r);
		if (d < md) { md = d; mr = r; mg = g; }
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 g = mg + vec2(float(i), float(j));
		vec2 r = g + rnd(n + g) * 0.86 + 0.07 - f;
		vec2 e = r - mr;
		if (dot(e, e) > 1e-5) md = min(md, dot(0.5 * (mr + r), normalize(e)));
	}
	return vec3(md, rnd(n + mg + 11.0));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(v_pos, eye);
	vec3 rd = (v_pos - eye) / d;
	float shown = smoothstep(u_near, u_near * 0.08, d);
	float R = length(UV);
	float round_ = atan(UV.y, UV.x) / TAU * ROUND;
	// long splinters running outward, bent a little, and short breaks across them; the bends are wide ones, or glass would break like a coast
	vec2 q = vec2(round_ + (textureLod(g_noise, UV / 90.0, 5.0).r - 0.5) * 0.9 * smoothstep(2.0, 30.0, R), log(R + 1.5) * 1.55 + (textureLod(g_noise, UV / 90.0, 5.0).g - 0.5) * 0.35);
	vec3 pc = pieces(q);
	float run = u_crack * u_wide;
	float broken = smoothstep(run, run * 0.75 - 1.0, R) * step(0.001, u_crack);
	if (pc.y < u_gone * 1.05 * broken - R / u_wide * 0.35 * (1.0 - u_gone)) discard;
	float per = ROUND / (TAU * (R + 1.5));                          // pieces to a metre
	float fine = fwidth(q.y) * 0.9 + 0.0008;
	float width = max((0.10 + 0.42 * smoothstep(60.0, 0.0, R)) * per, fine);
	float strong = 0.35 + 0.65 * smoothstep(0.35, 0.75, textureLod(g_noise, UV / 53.0 + 0.6, 0.0).b + 0.35 * smoothstep(70.0, 0.0, R));
	float crack = smoothstep(width, width * 0.3, pc.x) * broken * strong;
	float dust = smoothstep(11.0, 0.0, R + 7.0 * textureLod(g_noise, UV / 9.0, 0.0).r) * broken * sat(u_crack * 1.6);
	crack = max(crack, dust * (0.35 + 0.65 * textureLod(g_noise, UV / 2.3, 0.0).g));
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	// old glass is wavy in wide bends; finer ones than the picture can show would tear every edge behind it to shreds
	vec3 u1 = textureLod(g_noise, UV / 230.0, 4.0).rgb - 0.5;
	vec3 u2 = textureLod(g_noise, UV / 41.0 + 0.3, 4.0).rgb - 0.5;
	vec3 tilt = u1 * 0.55 + u2 * 0.20 + (vec3(pc.yz, fract(pc.y * 7.0)) - 0.5) * 0.45 * broken;
	n = normalize(n + tilt);
	float nv = sat(-dot(n, rd));
	vec3 col;
	float a;
	if (u_paper < 0.5) {
		float rim = pow(max(1.0 - nv, 0.0), 3.0);
		float F = 0.05 + 0.75 * rim;
		vec2 off = (VIEW_MATRIX * vec4(tilt, 0.0)).xy * 0.10 * shown;
		vec3 behind = textureLod(u_screen, clamp(SCREEN_UV + off, 0.002, 0.998), 1.5 * shown).rgb;
		vec3 r = reflect(rd, n);
		vec3 seen = r.y > 0.0 ? sky_seen(r, 0.3) : mix(g_horizon * 0.55, g_amb_down * 0.5, sat(-r.y * 2.0));
		vec3 h = normalize(g_sun_dir - rd);
		float shine = pow(sat(dot(n, h)), 90.0) * 1.6 + pow(sat(dot(n, h)), 900.0) * 9.0;
		// seeds in the glass: rows of long bubbles that turn with the blower's hand
		vec2 b = vec2(UV.x * 0.8 + UV.y * 0.6, UV.y * 0.8 - UV.x * 0.6) / vec2(34.0, 13.0);
		b.y += textureLod(g_noise, UV / 300.0, 5.0).g * 3.0;
		vec2 id = floor(b);
		vec2 f = (fract(b) - 0.3 - 0.4 * hash22(id)) * vec2(34.0, 13.0) / (0.3 + 0.9 * hash12(id + 5.0));
		float br = length(f * vec2(0.34, 1.0));
		float seed = smoothstep(1.0, 0.86, br) * step(0.62, hash12(id));
		float wall = seed * smoothstep(0.55, 0.95, br);
		vec3 tint = mix(vec3(1.0), vec3(0.74, 0.93, 0.84), 0.55 + 0.4 * rim);
		col = behind * tint * (1.0 - F * 0.6) + seen * F + g_sun_col * shine * 0.35 + (seen * 0.5 + g_sun_col * 0.12) * wall;
		vec3 white = vec3(0.93, 1.0, 0.98) * luma(g_sun_col * 0.5 + g_horizon + g_mid);
		col += (white * 0.85 + g_sun_col * 0.12) * crack * (0.8 + 0.9 * u_crack);
		// the broken edge has a thickness: a dark line beside the bright one
		col *= 1.0 - 0.45 * smoothstep(width * 2.6, width * 1.2, pc.x) * (1.0 - crack) * broken * strong;
		col = mix(col, seen + g_sun_col * 0.25, broken * 0.20 * pc.z);
		a = shown;
	} else {
		float fibre = textureLod(g_noise, UV * vec2(0.021, 0.11), 0.0).r * 0.6 + textureLod(g_noise, UV * vec2(0.17, 0.05), 0.0).g * 0.4;
		vec3 paper = vec3(0.80, 0.74, 0.62) * (0.72 + 0.5 * fibre);
		col = paper * (sky_light(-n) * PI * 0.35 + g_sun_col * 0.16);
		col = mix(col, vec3(1.0, 0.97, 0.90) * luma(g_sun_col + g_mid) * 1.2, crack);
		a = max(shown, crack);
	}
	ALBEDO = col * a;
	ALPHA = a;
}
