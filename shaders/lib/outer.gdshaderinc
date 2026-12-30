// What a whole world stands in, seen from high up over its own rim: the water it floats in, or the sand under its tray. Include after air.
global uniform vec3 g_sea_deep;
uniform sampler2D u_wave_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_wave_b : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 u_posts[6];        // what stands on that sand and throws a shadow: x, z, how thick, how high
uniform vec4 u_walkers[4];      // and who walks over it, a man and three camels behind him: x, z, how many times larger than life, heading
const float OUTER = 95.0;       // as many times larger is everything out there, see jetty_giant in worlds/isles/world.gd

// the ripples of water.gdshaderinc once more, so many times as long and accordingly slow
vec2 octave_out(sampler2D tex, vec2 p, vec2 px, vec2 py, float scale, float w) {
	float k = 1.0 / (5.0 * OUTER * scale);
	vec4 s = textureGrad(tex, p * k, px * k, py * k) * 2.0 - 1.0;
	float a = TIME * w / sqrt(scale * OUTER);
	return (s.rg * cos(a) + s.ba * sin(a)) * 0.42;
}

// Every ripple out there is a hill: that is how large the next world is. v: from the eye through this pixel, however long; vx, vy: how it
// changes from pixel to pixel; level: how high that water stands. a: how much it mirrors, the rest is what one sees in it.
vec4 outer_water(vec3 v, vec3 vx, vec3 vy, vec3 eye, float level) {
	vec3 d = normalize(v);
	float down = max(-v.y, 1e-3 * length(v));
	float t = max(eye.y - level, 1.0) / down;
	vec2 p = eye.xz + v.xz * t;
	vec2 px = (vx.xz + v.xz * vx.y / down) * t, py = (vy.xz + v.xz * vy.y / down) * t;
	vec2 sl = octave_out(u_wave_a, p, px, py, 1.0, 6.48) * 0.8 + octave_out(u_wave_b, p, px, py, 1.0, 15.45) * 0.6;
	sl += (octave_out(u_wave_a, p.yx + 311.0, px.yx, py.yx, 4.2, 6.48) * 0.7 + octave_out(u_wave_b, p.yx, px.yx, py.yx, 4.2, 15.45) * 0.5).yx;
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	vec3 r = reflect(d, n);
	r.y = abs(r.y) + 0.002;
	vec4 cl = clouds_soft(r, 0.03);
	float f = 0.02 + 0.98 * pow(max(1.0 - max(dot(n, -d), 0.0), 0.0), 5.0);
	vec3 light = g_sun_col * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 c = mix(g_sea_deep * vec3(1.6, 1.9, 1.3) * light, cl.rgb + cl.a * sky_base(r, 0.0), f);
	c += g_sun_col * f * 9.0 * pow(max(dot(r, g_sun_dir), 0.0), 700.0);
	vec4 air = haze_at(eye, vec3(p.x, level, p.y), 1.0);
	// at the horizon the haze shows the clouds that stand there; further down they would hang into the water as pale streaks
	vec3 veil = mix(air.rgb, haze_col(d), smoothstep(-0.006, -0.06, d.y));
	return vec4(mix(veil, c, sqrt(max(1.0 - air.a, 0.0))), f);      // half the haze, as before all giant things
}

// The sand on which a whole valley stands in its tray, seen over the rim: the ripples the wind has left there are as long as a village.
// Height of that sand; w: length of a pixel on it.
float outer_dunes(vec2 p, vec2 px, vec2 py, float w) {
	const float LONG = 104.0;      // metres from crest to crest
	vec4 slow = textureGrad(g_noise, p / 3100.0, px / 3100.0, py / 3100.0);
	vec4 mid = textureGrad(g_noise, p.yx / 1270.0 + 0.3, px.yx / 1270.0, py.yx / 1270.0);
	float k = 6.2831853 * (dot(p, vec2(0.80, 0.60)) / LONG + slow.r * 4.0 + mid.g * 0.55);
	float ripple = sin(k) + 0.30 * sin(2.0 * k + 0.9);
	return slow.g * 190.0 + mid.r * 46.0 + ripple * 5.2 * mix(0.45, 1.3, mid.b) * smoothstep(0.42, 0.10, w / LONG);
}

// How much of a round mass (its middle, its half sizes) lies between o and the sun: 1 all of it. soft: how unsharp its edge has become
float shaded_by(vec3 o, vec3 to_sun, vec3 mid, vec3 half_size, float soft) {
	vec3 a = (o - mid) / half_size, b = to_sun / half_size;
	return 1.0 - smoothstep(1.0 - soft, 1.0 + soft, length(a - b * dot(a, b) / dot(b, b)));
}

// What the caravan leaves of the sun at p. to: how far a shadow reaches for every metre of height, and where to; w: length of a pixel
float past_walkers(vec2 p, vec2 to, float w) {
	float sun = 1.0;
	for (int i = 0; i < 4; i++) {
		vec4 who = u_walkers[i];
		if (who.z < 1.0) continue;
		vec2 q = (p - who.xy) / who.z;
		if (abs(q.x * to.y - q.y * to.x) > 2.8 * length(to)) continue;
		vec2 ahead = vec2(sin(who.w), -cos(who.w)), right = vec2(cos(who.w), sin(who.w));
		vec3 o = vec3(dot(q, right), 0.0, -dot(q, ahead)), l = vec3(-dot(to, right), 1.0, dot(to, ahead));
		float soft = min(0.12 + 2.0 * w / who.z, 0.9);
		if (i == 0) {
			sun *= 1.0 - shaded_by(o, l, vec3(0.0, 0.72, 0.0), vec3(0.30, 0.80, 0.30), soft);
			continue;
		}
		sun *= 1.0 - shaded_by(o, l, vec3(0.0, 1.38, 0.0), vec3(0.42, 0.50, 1.05), soft);
		sun *= 1.0 - shaded_by(o, l, vec3(0.0, 1.85, -0.33), vec3(0.20, 0.32, 0.24), soft) * (i < 3 ? 1.0 : 0.0);
		sun *= 1.0 - shaded_by(o, l, vec3(0.0, 1.85, 0.46), vec3(0.20, 0.30, 0.24), soft) * (i < 3 ? 1.0 : 0.0);
		sun *= 1.0 - shaded_by(o, l, vec3(0.0, 1.62, -1.45), vec3(0.20, 0.62, 0.32), soft);
		sun *= 1.0 - shaded_by(o, l, vec3(0.0, 2.10, -1.98), vec3(0.14, 0.17, 0.42), soft);
		sun *= 1.0 - 0.8 * shaded_by(o, l, vec3(0.0, 0.55, -0.62), vec3(0.30, 0.65, 0.16), soft);
		sun *= 1.0 - 0.8 * shaded_by(o, l, vec3(0.0, 0.55, 0.70), vec3(0.30, 0.65, 0.18), soft);
	}
	return sun;
}

// v, vx, vy, eye, level: as for the water. What stands on it (the tray, round and 620 m wide) keeps the light from the sand beside it.
vec3 outer_sand(vec3 v, vec3 vx, vec3 vy, vec3 eye, float level) {
	vec3 d = normalize(v);
	float down = max(-v.y, 1e-3 * length(v));
	float high = max(eye.y - level, 1.0);
	float t = high / down;
	vec2 p = eye.xz + v.xz * t;
	vec2 px = (vx.xz + v.xz * vx.y / down) * t, py = (vy.xz + v.xz * vy.y / down) * t;
	float w = max(length(px), length(py));
	float e = clamp(w * 0.5, 5.0, 60.0);
	float h = outer_dunes(p, px, py, w);
	vec3 n = normalize(vec3(h - outer_dunes(p + vec2(e, 0.0), px, py, w), e, h - outer_dunes(p + vec2(0.0, e), px, py, w)));
	vec2 off = -g_sun_dir.xz / max(g_sun_dir.y, 0.16) * 230.0;
	float along = clamp(dot(p, off) / max(dot(off, off), 1.0), 0.0, 1.0);
	float sun = smoothstep(560.0, 700.0, distance(p, off * along));
	vec2 to = off / 230.0;
	float far = max(length(to), 1e-3);
	for (int i = 0; i < 6; i++) {
		vec4 post = u_posts[i];
		vec2 q = p - post.xy;
		float a = dot(q, to) / far, soft = 5.0 + w + 0.02 * max(a, 0.0);
		float s = length(vec2(q.x * to.y - q.y * to.x, 0.0) / far + vec2(0.0, a - clamp(a, 0.0, max(post.w * far - post.z, 0.0))));
		sun *= 1.0 - smoothstep(post.z + soft, post.z - soft, s) * step(1.0, post.z);
	}
	sun *= past_walkers(p, to, w);
	float open = 0.45 + 0.55 * smoothstep(560.0, 1150.0, length(p));
	vec3 c = mix(vec3(0.560, 0.355, 0.225), vec3(0.720, 0.510, 0.345), smoothstep(40.0, 190.0, h));      // the sands of World 3
	c *= sky_light(n) * open + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * sun;
	vec4 air = haze_at(eye, vec3(p.x, level, p.y), 1.0);
	vec3 veil = mix(air.rgb, haze_col(d), smoothstep(-0.006, -0.06, d.y));
	return mix(veil, c, sqrt(max(1.0 - air.a, 0.0)));
}

// How much one still sees of what stands in that water, so far under its surface. mirrored: a of outer_water
float seen_under(float depth, float mirrored) { return exp(-depth / 45.0) * (1.0 - mirrored); }
