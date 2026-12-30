// Everything over the Candlestar Sea, as one function: indigo sky, ink-and-gold nebula, the river of stars, the constellations,
// the flame, and the lantern's paper that only shows where the flame lights it. The dome draws it and the water mirrors it, so
// both are always the same sky. Include after air.gdshaderinc. core values come from worlds/candlestar/heavens.gd.
uniform sampler2D u_stars : repeat_disable, filter_linear;  // rg the way to the nearest line, b how far it is, a how far the nearest star
uniform sampler2D u_ink : repeat_disable, filter_linear;    // r which constellation, g how far along it, b ink on the paper
uniform vec4 u_signs[8];                 // each constellation: brightness, how much of it is drawn 0..1
uniform vec4 u_heaven = vec4(1.0, 1.0, 0.2, 1.0);           // river, nebula, paper glow, gold dust
uniform vec4 u_flame = vec4(1.0, 1.0, 0.0, 1.0);            // size, brightness, the way it leans, light in the lantern's mouth
uniform vec3 u_paper = vec3(1.0, 0.56, 0.25);
uniform sampler2D u_bearer : repeat_disable, filter_linear; // the shadow of whoever carries the lantern: r how dark, g their own light
uniform vec4 u_bearer_at = vec4(0.0);                       // the foot of that picture on the paper, and how many metres it is wide and tall
uniform vec4 u_bearer_eye = vec4(0.0);                      // where it is looked at from, and how much of it is there
const vec3 LANTERN = vec3(600.0, 1050.0, 600.0);            // half axes of the paper body; its mouth is open above 1000 m

float breath() { return 1.0 + 0.05 * sin(TIME * 0.43) + 0.03 * sin(TIME * 1.07 + 1.3); }

// a direction on the round picture of the upper sky: middle is up, the rim is the horizon
vec2 disc(vec3 d) {
	float l = length(d.xz) + 1e-5;
	return d.xz / l * atan(l, max(d.y, 0.0)) / PI + 0.5;
}

vec3 star_layer(vec2 uv, float cells, float power, float size, float seed) {
	vec2 q = uv * cells;
	vec2 id = floor(q);
	vec2 r = hash22(id + seed);
	float b = pow(hash12(id + 3.7 + seed), power);
	float l = length(fract(q) - 0.2 - 0.6 * r);
	float tw = 0.72 + 0.28 * sin(TIME * (0.6 + 2.0 * r.x) + r.y * 40.0);
	vec3 tint = mix(vec3(0.66, 0.80, 1.0), vec3(1.0, 0.80, 0.52), smoothstep(0.45, 0.8, r.x));
	float w = size * (0.55 + b);
	return tint * b * tw * (smoothstep(w, w * 0.25, l) + 0.10 * smoothstep(w * 3.6, 0.0, l));
}

// The noises along the river repeat a whole number of times on their way round, so that the river closes without a seam.
const float ROUND = 1.0 / (2.0 * PI);

vec3 night(vec3 d, float open, float crowded) {
	vec3 k = abs(d);
	vec2 uv = k.x > k.y && k.x > k.z ? d.yz / k.x : (k.y > k.z ? d.xz / k.y : d.xy / k.z);
	uv += dot(sign(d) * step(max(k.yzx, k.zxy), k), vec3(17.0, 31.0, 53.0));
	// the river runs from the north-west horizon over the flame to the south-east
	vec3 pole = vec3(0.395, -0.660, -0.637);
	vec3 a = vec3(-0.858, -0.513, 0.0);
	vec3 b = cross(pole, a);
	float off = dot(d, pole);
	float turn = atan(dot(d, b), dot(d, a));
	float other = turn < 0.0 ? turn + 2.0 * PI : turn;      // the same place counted from elsewhere: its slope does not jump where the first one does
	// a clear step only: where both slopes are the same, their last digits would choose pixel by pixel, and the noises would crumble
	vec2 r = vec2(fwidth(other) + 0.5 < fwidth(turn) ? other : turn, off);
	vec2 warp = texture(g_noise, r * vec2(ROUND, 0.34)).rg - 0.5;
	vec2 curl = texture(g_noise, r * vec2(4.0 * ROUND, 1.60) + warp * 0.5).rg - 0.5;
	r += warp * vec2(0.6, 0.30) + curl * vec2(0.16, 0.09);
	float flow = texture(g_noise, r * vec2(3.0 * ROUND, 1.10)).r;
	float vein = texture(g_noise, r * vec2(10.0 * ROUND, 5.2) + 0.37).g;
	float hair = texture(g_noise, r * vec2(26.0 * ROUND, 15.0) + 0.71).r;
	float bank = exp(-r.y * r.y * 11.0);
	float core = exp(-r.y * r.y * 70.0);
	float wash = sat(flow * 1.1 + (vein - 0.5) * 0.9 + (hair - 0.5) * 0.45 + bank * 0.45 - 0.42);
	// dark lanes, torn like the edge of wet paper
	float lane = smoothstep(0.50, 0.70, texture(g_noise, r * vec2(6.0 * ROUND, 3.0) + 0.61).r * 0.6 + vein * 0.25 + hair * 0.15) * exp(-pow(abs(r.y + 0.04), 2.0) * 60.0);
	vec3 teal = vec3(0.022, 0.105, 0.130), violet = vec3(0.092, 0.058, 0.160), pale = vec3(0.215, 0.175, 0.185);
	vec3 pigment = mix(teal, violet, smoothstep(0.38, 0.62, texture(g_noise, r * vec2(ROUND, 0.5) + 0.13).g + curl.x * 0.4));
	pigment = mix(pigment, pale, core * (0.35 + 0.65 * vein));
	vec3 c = pigment * bank * wash * (0.7 + 1.5 * core) * (1.0 - 0.80 * lane) * u_heaven.x;
	// thin washes of ink away from the river, darker where the brush went twice
	vec2 q = disc(d) * 1.7 + warp * 0.55 + curl * 0.22;
	float ink = texture(g_noise, q).r * 0.55 + texture(g_noise, q * 2.7 + 0.2).g * 0.30 + texture(g_noise, q * 7.9).r * 0.15;
	c += mix(teal, violet, smoothstep(-0.25, 0.25, warp.y + curl.x)) * smoothstep(0.42, 0.78, ink) * 0.42 * u_heaven.y;
	float rim = smoothstep(0.53, 0.57, ink) * smoothstep(0.62, 0.57, ink);
	// stars, thick in the river; gold dust where the ink has dried
	vec3 s = star_layer(uv, 21.0, 18.0, 0.052, 0.0) * 4.6;
	float crowd = 0.25 + 1.1 * smoothstep(0.34, 0.66, flow);
	s += star_layer(uv, 47.0, 13.0, 0.075, 71.0) * 2.0 * crowd;
	s += star_layer(uv, 104.0, 9.0 - 6.0 * bank * wash, 0.115, 142.0) * (0.55 * crowd + 0.9 * bank * wash);
	vec2 g = uv * 150.0;
	float gold = step(0.90 - 0.14 * core, hash12(floor(g) + 9.1)) * smoothstep(0.34, 0.05, length(fract(g) - 0.5));
	s += vec3(1.0, 0.68, 0.30) * gold * (rim * 0.55 + bank * wash * 0.42) * u_heaven.w * (0.6 + 0.4 * sin(TIME * 0.7 + hash12(floor(g)) * 40.0));
	return c * open + s * crowded * g_sky.x * open * (1.0 - 0.6 * lane);
}

vec3 constellations(vec2 uv, vec4 s) {
	vec4 k = textureLod(u_ink, uv, 0.0);
	vec2 sign_ = u_signs[clamp(int(k.r * 8.0 + 0.5), 0, 7)].xy;
	float l = length((s.rg - 0.5) * 4.0);
	float hair = smoothstep(0.10, 0.025, l) * step(s.b, 0.12);
	hair *= 0.55 + 0.6 * texture(g_noise, uv * 9.0).r;
	float drawn = smoothstep(sign_.y + 0.004, sign_.y - 0.004, k.g) * step(0.001, sign_.y);
	float far = s.a * 4.0;
	float dot_ = smoothstep(0.26, 0.12, far) * 3.0 + exp(-far * 3.6) * 0.42;
	float beat = 0.9 + 0.1 * sin(TIME * 0.8 + k.g * 30.0);
	return (vec3(0.95, 0.80, 0.52) * (hair * 1.0 + exp(-s.b * 11.0) * 0.045) * drawn + vec3(1.0, 0.90, 0.70) * dot_ * beat) * sign_.x;
}

// the great candle flame. rgb and how much it covers
vec4 flame(vec3 d) {
	float s = dot(d, g_sun_dir);
	if (s < 0.9) return vec4(0.0);
	vec3 x = normalize(cross(g_sun_dir, vec3(0.0, 1.0, 0.0)));
	vec2 q = vec2(dot(d, x), dot(d, cross(x, g_sun_dir))) / (0.0785 * u_flame.x);
	float t = q.y * 0.5 + 0.5;
	float up = sat(t);
	q.x += u_flame.z * up * up + 0.07 * up * sin(TIME * 0.61 + up * 2.6) + 0.10 * up * up * (texture(g_noise, vec2(TIME * 0.017, up * 0.21 - TIME * 0.045)).r - 0.5);
	float w = 0.70 * sqrt(max(t, 0.0)) * pow(max(1.0 - t, 0.0), 0.92) + 1e-4;
	float in_ = 1.0 - abs(q.x) / w;
	float body = smoothstep(0.0, 0.42, in_) * smoothstep(0.0, 0.10, t) * step(t, 1.0);
	float heart = smoothstep(0.18, 0.95, in_) * smoothstep(0.10, 0.42, t) * smoothstep(1.0, 0.62, t);
	vec3 c = mix(vec3(1.0, 0.36, 0.075), vec3(1.0, 0.70, 0.28), smoothstep(0.35, 1.0, body));
	c = mix(c, vec3(1.0, 0.90, 0.66), heart) * (0.62 + 1.1 * heart);
	c = mix(vec3(0.16, 0.20, 0.42), c, smoothstep(0.03, 0.30, t));
	float near = length(vec2(q.x, (q.y + 0.12) * 0.62));
	vec3 halo = vec3(1.0, 0.50, 0.19) * (exp(-near * 1.9) * 0.62 + exp(-near * 0.62) * 0.13);
	halo *= smoothstep(0.90, 0.955, s);      // gone before the cone ends, or its rim stands in the sky as a line
	vec4 lit = vec4((c * body * 1.25 + halo * (1.0 - body)) * u_flame.y * breath(), body * smoothstep(0.02, 0.4, t));
	// what it burns on: a curl of charred wick, its tip still red; further down it is lost in the glow
	float along = sat((q.y + 1.40) / 0.90);
	float wick = smoothstep(0.044, 0.020, abs(q.x - 0.13 * along * along * along)) * smoothstep(-1.36, -0.84, q.y) * smoothstep(-0.50, -0.55, q.y);
	vec3 char_ = mix(vec3(0.030, 0.018, 0.016), vec3(0.90, 0.24, 0.05), smoothstep(-0.74, -0.52, q.y)) * u_flame.y;
	return mix(lit, vec4(char_, 1.0), wick * 0.92 * sat(u_flame.y * 2.5));      // goes with the painted flame when the near one takes its place
}

// The shadow on the paper at h: how dark it is there, the light of its lantern, the light round about it, how high in the picture.
// It is thrown from the eye, so that no curve of the paper bends it; the mirror asks for the same place and finds the same.
vec4 bearer(vec3 h) {
	vec3 to = u_bearer_at.xyz - u_bearer_eye.xyz;
	vec2 ahead = normalize(to.xz + vec2(0.0, 1e-4));
	vec3 q = h - u_bearer_eye.xyz;
	float far = dot(q.xz, ahead);
	if (far < 1.0) return vec4(0.0);
	q *= dot(to.xz, ahead) / far;
	vec2 p = vec2(dot(q.xz, vec2(-ahead.y, ahead.x)), u_bearer_eye.y + q.y - u_bearer_at.y) / u_bearer_at.w;
	vec2 off = (p - vec2(0.0, 0.42)) * vec2(1.25, 1.0);
	float round_ = exp(-dot(off, off) * 7.0);
	vec2 edge = smoothstep(vec2(0.5, 0.52), vec2(0.42, 0.46), abs(p - vec2(0.0, 0.5)));
	vec2 seen = textureLod(u_bearer, vec2(p.x + 0.5, 1.0 - p.y), 0.0).rg * edge.x * edge.y;
	return vec4(seen, round_, p.y) * vec4(vec3(u_bearer_eye.w), 1.0);
}

// the lantern's body: glowing paper, ribs of bamboo, ink; and the open mouth far above. Laid over the sky behind it
vec3 lantern(vec3 c, vec3 ro, vec3 rd) {
	vec3 o = ro / LANTERN, v = rd / LANTERN;
	float a = dot(v, v), b = dot(o, v), k = dot(o, o) - 1.0;
	float h2 = b * b - a * k;
	if (h2 <= 0.0) return c;
	float t = (-b + sqrt(h2)) / a;
	if (t <= 0.0) return c;
	vec3 h = ro + rd * t;
	vec3 out_ = normalize(h);
	float up = smoothstep(18.0, 230.0, h.y);
	float turn = atan(h.x, -h.z);          // the seam lies in the south
	float near = max(dot(out_, g_sun_dir), 0.0);
	float light = (pow(max(near, 0.0), 14.0) * 1.0 + pow(max(near, 0.0), 3.0) * 0.42 + 0.085) * u_heaven.z * breath();
	vec4 who = u_bearer_eye.w > 0.0 ? bearer(h) : vec4(0.0);
	light += who.z * (0.07 + 0.50 * u_heaven.z);
	float shade = who.x * smoothstep(-5.0, 70.0, h.y);           // the feet are lost in the haze over the sea
	// long fibres, one web of them near and one far
	float x = turn / (2.0 * PI);
	vec2 bend = textureLod(g_noise, vec2(x * 4.0, h.y / 900.0), 1.0).rg - 0.5;
	float f1 = textureLod(g_noise, vec2(x * 7.0, h.y / 90.0) + bend * vec2(0.35, 2.1), 0.5).b;
	float f2 = textureLod(g_noise, vec2(x * 59.0, h.y / 390.0) + bend * vec2(1.9, 0.3), 0.5).b;
	float fibre = smoothstep(0.55, 0.95, f1) + 0.7 * smoothstep(0.6, 0.95, f2);
	float pulp = textureLod(g_noise, vec2(x * 11.0, h.y / 330.0) + bend * 0.3, 1.0).g;
	vec3 paper = u_paper * light * (0.72 + 0.5 * pulp + 0.30 * fibre);
	float ink = textureLod(u_ink, disc(out_), 0.0).b;
	paper *= 1.0 - 0.62 * ink;
	paper = mix(paper, paper * mix(vec3(0.13, 0.10, 0.09), vec3(0.34, 0.27, 0.24), smoothstep(0.25, 0.75, who.w)), shade) + u_paper * who.y * (0.16 + 0.9 * u_heaven.z);
	// bamboo: eighteen great staves with their knots, hoops between them, and thin canes the paper is pasted on
	float bay = x * 18.0;
	float side = (fract(bay) - 0.5) * 2.0 * PI / 18.0 * length(h.xz);
	float knot = abs(fract(h.y / 118.0 + 0.37 * floor(bay)) - 0.5) * 118.0;
	float wide = 6.6 + 1.6 * smoothstep(4.0, 0.0, knot);
	float stave = smoothstep(wide + 0.9, wide - 0.9, abs(side));
	float round_ = side / wide;
	float hoop_y = abs(fract(h.y / 172.0 + 0.32) - 0.5) * 172.0;
	float hoop = smoothstep(4.4, 3.2, hoop_y) * (1.0 - stave);
	float cane = smoothstep(1.5, 0.5, abs(fract(h.y / 21.5) - 0.5) * 21.5) * (1.0 - stave) * (1.0 - hoop);
	float show = mix(0.10, 1.0, smoothstep(6.0, 260.0, h.y)) * min(1.0, 0.30 + u_heaven.z);
	float cover = max(sat(light * 1.15) * mix(0.35, 1.0, up), shade);
	c = mix(c, c * 0.25, cover) + paper * mix(0.22, 1.0, up);
	c *= 1.0 - 0.10 * cane * show - 0.30 * ink * (1.0 - cover) * smoothstep(0.0, 40.0, h.y);
	vec3 pole = u_paper * vec3(0.42, 0.34, 0.26) * light * (0.55 + 0.45 * sqrt(max(1.0 - round_ * round_, 0.0))) * (1.0 - 0.45 * smoothstep(2.2, 0.8, knot)) * (1.0 - 0.40 * shade);
	pole += u_paper * light * 0.55 * smoothstep(0.62, 0.95, abs(round_));
	c = mix(c, pole + c * 0.16, max(stave * 0.88, hoop * 0.62) * show);
	// the mouth: a hoop with the flame's light on it, and beyond it another night, clouds, a few large stars and a little morning
	float r = length(h.xz);
	if (h.y > 900.0 && r < 202.0) {
		vec2 m = h.xz / 184.0;
		float cloud = textureLod(g_noise, m * vec2(0.17, 0.42) + vec2(TIME * 0.0016, 0.3), 1.0).r * 0.65 + textureLod(g_noise, m * vec2(0.6, 1.5) + 0.7, 0.0).g * 0.35;
		float dawn = smoothstep(-1.05, 1.15, m.y + m.x * 0.5);
		vec3 beyond = mix(vec3(0.006, 0.013, 0.030), vec3(0.030, 0.062, 0.088), dawn) + star_layer(m + 40.0, 6.0, 5.0, 0.040, 11.0) * 0.9 * smoothstep(0.62, 0.45, cloud);
		beyond += mix(vec3(0.028, 0.045, 0.066), vec3(0.110, 0.080, 0.062), dawn) * smoothstep(0.46, 0.68, cloud);
		beyond = mix(beyond, vec3(0.50, 0.62, 0.70), dawn * u_flame.w);
		beyond += u_paper * 0.050 * breath() * smoothstep(0.80, 1.0, length(m));
		c = mix(c, beyond, smoothstep(188.0, 180.0, r));
		c = mix(c, u_paper * (light * 0.3 + 0.10 * smoothstep(200.0, 181.0, r)), smoothstep(12.0, 9.0, abs(r - 188.0)));
	}
	return c;
}

// The painted sky ends where the paper stands in the water, and from high up that is well below the level of the eye: near the
// water the sky is drawn from the foot of the paper upwards, further up from the eye. For something mirrored, tall is the height of
// the mirrored eye (below the water, less than 0) and back how far the eye is from ro; so sky and mirror meet at the water's edge.
vec3 heaven_seen(vec3 ro, vec3 rd, float tall, float back) {
	vec3 o = ro / LANTERN, v = rd / LANTERN;
	float a = dot(v, v), b = dot(o, v);
	float h2 = b * b - a * (dot(o, o) - 1.0);
	float t = (-b + sqrt(max(h2, 0.0))) / a;
	vec3 d = vec3(rd.x, abs(rd.y), rd.z);
	if (h2 > 0.0 && t > 0.0) {
		float up = clamp(tall, -250.0, 250.0) * smoothstep(400.0, 0.0, ro.y + rd.y * t);
		d = normalize(vec3(rd.x, max(rd.y + up / (t + back), 0.0), rd.z));
	}
	vec3 c = sky_base(d, 0.15);
	float open = smoothstep(0.0, 0.16, d.y);
	// the constellations stay where they are: their stars hang before them
	vec2 uv = disc(rd);
	vec4 near = textureLod(u_stars, uv, 0.0);
	// lesser stars step back from the constellations
	c += night(d, open, 1.0 - 0.75 * smoothstep(0.55, 0.12, min(near.b, near.a)));
	c += constellations(uv, near) * smoothstep(0.02, 0.12, rd.y) * min(1.0, g_sky.x * 1.6);
	c = lantern(c, ro, rd);
	vec4 f = flame(rd);
	return c * (1.0 - f.a) + f.rgb;
}

// the whole sky as seen from ro along rd
vec3 heaven(vec3 ro, vec3 rd) { return heaven_seen(ro, rd, 0.0, 0.0); }
