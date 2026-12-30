// How a landscape is painted here: the paper is the light, the form is told by washes in a few steps and by strokes that follow the
// fall of the rock and gather where it turns from the sun. Lay a wash with ink_wash(), the strokes with ink_strokes(), and light
// the result with INK_LIGHT, which knows only sun and shadow. The pigments lie under the ink and show where the paper is not hushed.
// By moon the paper is dyed with indigo, and the brush carries silver.
uniform sampler2D u_strokes : hint_default_black, repeat_enable, filter_linear_mipmap_anisotropic;   // r hemp fibre, g axe cuts, b dots, a grain; see tools/bake/inkcloud_strokes.py

const vec3 INK = vec3(0.026, 0.029, 0.036);
const float SHADOW = 0.25;       // how much of the paper's light one wash of shadow takes
const float TILE = 5.0;          // metres of one tile of strokes at the feet

// one tile seen from a side: u runs across the slope, v down it. fall is a flat direction, one of eight
vec4 tile_from(vec3 p, vec3 px, vec3 py, float turn, float size) {
	float a = turn * PI * 0.25;
	vec2 fall = vec2(cos(a), sin(a));
	mat3 m = mat3(vec3(-fall.y, fall.x * 0.6, 0.0), vec3(0.0, -0.8, 0.0), vec3(fall.x, fall.y * 0.6, 0.0)) / size;
	return textureGrad(u_strokes, (m * p).xy + turn * vec2(0.37, 0.61), (m * px).xy, (m * py).xy);
}
// strokes down the slope n, of a size that suits the distance. Families of strokes give way to others one by one, never as a ghost
vec4 brushed(vec3 p, vec3 n, float d) {
	vec3 px = dFdx(p), py = dFdy(p);
	vec3 face = normalize(cross(px, py) + 1e-12);      // the drawn triangle: where rock is broken out of a wall it looks another way than the slope
	p.xz += (texture(g_noise, p.xz * 0.021 + p.y * 0.017).rg - 0.5) * 2.4;
	float turn = atan(n.z, n.x) / PI * 4.0;
	float t0 = floor(turn), side = smoothstep(0.3, 0.7, turn - t0);
	float level = clamp(log2(max(d, 1.0) / 15.0), 0.0, 3.4);
	float size = TILE * exp2(floor(level)), next = smoothstep(0.35, 0.95, fract(level));
	vec4 s = vec4(0.0);
	for (int i = 0; i < 2; i++) {
		float turned = mod(t0 + float(i), 8.0), out_i = i == 0 ? side : 1.0 - side;
		if (out_i > 0.98) continue;
		float a = turned * PI * 0.25;
		out_i = max(out_i, 1.0 - smoothstep(0.22, 0.42, abs(dot(face, vec3(0.8 * cos(a), 0.6, 0.8 * sin(a))))));      // seen edgewise from where the strokes are laid on
		if (out_i > 0.98) continue;
		if (next < 0.99) s = max(s, tile_from(p, px, py, turned, size) - vec4(vec3(max(out_i, next) * 0.9), 0.0));
		if (next > 0.01) s = max(s, tile_from(p + 7.7, px, py, turned, size * 2.0) - vec4(vec3(max(out_i, 1.0 - next) * 0.9), 0.0));
	}
	return s;
}
// how black a stroke stands on the paper when the place asks for this much ink
float laid(float s, float want, float grain) {
	float from = mix(0.98, 0.16, want);
	return smoothstep(from, from + 0.30, s + (grain - 0.5) * 0.16 * step(0.02, s));
}
// three steps; ink gathers where one ended, but in places the paper was wet and the step runs out softly. want 0..1, q flows down the rock
float ink_wash(float want, vec2 q, float wet) {
	float run = texture(g_noise, q * vec2(0.047, 0.013)).g;
	want += (run - 0.5) * 0.46 + (texture(g_noise, q * vec2(0.27, 0.11)).r - 0.5) * 0.06;
	want += 0.12 * wet;
	float damp = max(wet, smoothstep(0.46, 0.60, texture(g_noise, q * vec2(0.021, 0.029) + 0.4).r));
	vec3 at = want - vec3(0.24, 0.45, 0.68);
	vec3 soft = vec3(0.05, 0.055, 0.07) * (1.0 + 3.5 * damp);
	vec3 on = smoothstep(vec3(0.0), soft, at);
	vec3 rim = on * (1.0 - smoothstep(soft, soft * 2.6, at));
	return (dot(on, vec3(0.12, 0.15, 0.21)) + dot(rim, vec3(0.05, 0.07, 0.09)) * (1.0 - 0.8 * damp)) * (1.0 + 0.6 * wet);
}
// paper, then pigment, then washes, then strokes
vec3 painted(vec3 pigment, float colour, float wash, float strokes) {
	float moon = smoothstep(0.4, 0.9, g_sky.z);
	vec3 c = mix(vec3(1.0), vec3(0.58), moon);
	c *= mix(vec3(1.0), pigment, colour * min(0.90 + 0.35 * wash, 1.0));
	c = mix(c, INK * mix(1.0, 2.2, moon), min(wash * mix(1.0, 0.55, colour), 0.92));
	return mix(c, mix(INK, vec3(1.0, 1.02, 1.04), moon), strokes * mix(1.0, 0.78, moon));
}
// how much colour has been brought here, with the dark rim wet paint leaves where it stops
float pigment_at(vec2 q, out float rim) {
	float c = 1.0 - hush_at(q);
	rim = smoothstep(0.05, 0.45, c) * (1.0 - smoothstep(0.55, 0.98, c));
	return c;
}
// far ranges stand on mist: one pale wash, darkest at the crest
vec4 ink_haze(vec3 eye, vec3 p) {
	vec4 h = haze_at(eye, p, 0.0);
	float d = distance(eye, p);
	float foot = exp(-max(p.y - g_sky.w, 0.0) / 42.0) * smoothstep(90.0, 420.0, d);
	h.a = 1.0 - (1.0 - h.a) * (1.0 - 0.80 * foot);
	return h;
}

struct Rock { float want; float strokes; float wash; vec3 pigment; };
// n: the slope as a whole, s: its surface. open: how much sky the place sees
Rock ink_rock(vec3 p, vec3 n, float d, float open) {
	Rock r;
	vec3 nn = vec3(0.0);
	vec3 w = tri_w(n);
	vec4 m = tri_rock(p + 11.3, w, 0.031, 0.50, nn);
	vec4 a = tri_rock(p, w, 0.115, 0.42, nn);
	float cavity = m.g * 0.55 + a.g * 0.45;      // for the strokes, which find the cracks; the washes know only the big form
	vec3 s = normalize(n + nn);
	float up = p.y - g_sky.w;
	float away = smoothstep(0.62, -0.30, dot(s, g_sun_dir)), turned = smoothstep(0.62, -0.30, dot(n, g_sun_dir));
	float blank = smoothstep(0.36, 0.62, texture(g_noise, p.xz * 0.0071 + p.y * 0.0093).r);     // places the painter left alone
	float steep = smoothstep(0.86, 0.45, n.y);
	r.want = away * 0.62 + (0.62 - cavity) * 0.95 + (0.75 - open) * 0.40 - 0.06 - 0.16 * blank;
	// in full sun, too, some dry strokes here and there tell that this is rock and not a hole cut in the picture
	r.want = max(r.want, 0.05 + 0.24 * smoothstep(0.40, 0.60, texture(g_noise, p.xz * 0.037 + p.y * vec2(0.023, -0.031)).r));
	r.want *= mix(0.45, 1.0, steep);
	float tone = (turned * 0.46 + (0.75 - open) * 0.45 + 0.05 - 0.14 * blank) * mix(0.45, 1.0, steep);
	tone = max(tone, 0.25 * steep);               // and a first pale wash, here and there
	vec4 b = brushed(p, n, d);
	float cut = smoothstep(0.42, 0.62, texture(g_noise, p.xz * 0.011 + p.y * 0.004).g + 0.25 * smoothstep(0.5, 0.2, n.y) - 0.10);
	float line = mix(b.r, b.g, cut);
	r.strokes = laid(line, sat(r.want * 1.15 + 0.27 * steep), b.a) * mix(0.60, 0.97, sat(r.want * 1.3));
	r.strokes = max(r.strokes, laid(b.b, sat((r.want - 0.12) * 0.8 + 0.13 * smoothstep(0.5, 0.8, n.y)), b.a) * 0.92);
	r.strokes *= mix(1.0, 0.25, smoothstep(110.0, 420.0, d));
	float far = smoothstep(110.0, 340.0, d);
	r.wash = ink_wash(mix(tone, 0.10, far * 0.7) + 0.05 * steep, vec2(dot(p.xz, vec2(0.77, 0.64)) + 0.12 * p.y, dot(p.xz, vec2(-0.32, 0.38)) - p.y), g_weather.y);
	r.wash = mix(r.wash, r.wash * 0.4 + 0.50, far * smoothstep(-0.1, 0.5, steep));
	r.pigment = mix(g_rock_seam, g_rock_warm, smoothstep(4.0, 58.0, up + (a.r - 0.5) * 40.0));
	r.pigment = mix(r.pigment, g_rock_cool, smoothstep(70.0, 140.0, up + (m.r - 0.5) * 70.0));
	return r;
}

// sun and shadow only: what the sun reaches is bare paper, the rest lies under one wash. Lamps shine as everywhere. The light of the sky
// is the last line of each fragment(), see lib/light.gdshaderinc: render_mode ambient_light_disabled, specular_disabled
#define INK_LIGHT void light() { \
	float nl = dot(NORMAL, LIGHT); \
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += g_horizon * SHADOW * smoothstep(0.25, 0.75, ATTENUATION * v_sun * smoothstep(-0.02, 0.22, nl)); \
	else DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * clamp(nl * 0.7 + 0.3, 0.0, 1.0); \
}
