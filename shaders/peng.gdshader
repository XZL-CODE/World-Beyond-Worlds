// The skin of Peng. All of the whale's (shaders/whale.gdshader) is still there: slate and pale belly, scars, freckles of stars;
// its pleats have become breast feathers.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "peng.gdshaderinc"
varying float v_bird;

void vertex() {
	v_aux = CUSTOM0;
	bool arm = v_aux.w > 0.5;
	vec3 p = VERTEX, n = NORMAL, t = TANGENT;
	vec3 back = (COLOR.rgb * 2.0 - 1.0) * (arm ? 18.0 : 7.0);
	if (arm && p.x < 0.0) back.x = -back.x;
	v_rest = p + back;
	float k = turned(v_rest.z, v_aux.z, v_aux.w);
	if (arm) {
		on_wing(p, n, t, v_aux.z, 0.0, 0.0);
	} else {
		mat2 open = spin(-u_pose.w * v_aux.z);
		vec3 hinge = vec3(0.0, -0.2, -15.6);
		p.yz = open * (p - hinge).yz + hinge.yz; n.yz = open * n.yz; t.yz = open * t.yz;
		on_neck(p, n, t);
		bend(p, n, t, 0.0, 0.0);
	}
	if (k < 1.0) {
		vec3 q = v_rest, m = NORMAL, u = TANGENT;
		bend(q, m, u, v_aux.z, v_aux.w);
		p = mix(q, p, k);
		n = normalize(mix(m, n, k));
		t = normalize(mix(u, t, k));
	}
	v_bird = k;
	v_light = u_change < 1.5 ? 4.0 * k * (1.0 - k) + 0.35 * step(0.999, k) * (1.0 - smoothstep(0.6, 1.4, u_change)) : 0.0;
	VERTEX = p; NORMAL = n; TANGENT = t;
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	v_t = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);
}

// Rows of small round feathers over each other. x: from its quill (0) to its edge (1), y: shade under the edge before it, z: which one, w: across it
vec4 plumage(vec2 q) {
	vec4 o = vec4(0.0);
	for (int r = 2; r >= 0; r--) {
		float row = floor(q.x) - float(r);
		float x = q.x - row;
		float y = q.y + 0.5 * mod(row, 2.0);
		float f = fract(y) - 0.5;
		float edge = 1.35 + 0.85 * sqrt(max(1.0 - 4.0 * f * f, 0.0));
		if (x < edge) return vec4(x / edge, o.y, hash12(vec2(row, floor(y))), f * 2.0);
		o.y = max(o.y, smoothstep(0.30, 0.0, x - edge));
	}
	return o;
}

vec4 cloud_on(vec3 p, vec3 w, float s) {
	return texture(g_noise, p.zy * s) * w.x + texture(g_noise, p.zx * s + 0.37) * w.y + texture(g_noise, p.xy * s + 0.71) * w.z;
}

// thin pale rakes, two or three side by side, one place in three
float scars(vec2 q, float size, float width) {
	vec2 id = floor(q / size);
	vec2 h = hash22(id + 3.7);
	vec2 f = (fract(q / size) - 0.5) - (h - 0.5) * 0.3;
	float a = (h.x - 0.5) * 2.2 + h.y;
	f = spin(a) * f;
	f.y += f.x * f.x * (h.y - 0.5) * 1.6;
	float reach = 0.16 + 0.2 * h.x;
	float many = floor(1.0 + h.y * 2.99);
	float y = abs(f.y) * size;
	float gap = 0.11 * size * 0.4;
	y = min(y, abs(y - gap) + step(many, 1.5) * 9.0);
	return smoothstep(width, width * 0.35, y) * smoothstep(reach, reach * 0.5, abs(f.x)) * step(hash12(id + 9.0), 0.42);
}
// round healed bites
float rings(vec2 q, float size) {
	vec2 id = floor(q / size);
	vec2 h = hash22(id * 1.7 + 0.3);
	float r = length(fract(q / size) - 0.3 - 0.4 * h) * size;
	float want = 0.10 + 0.13 * h.x;
	return (smoothstep(0.05, 0.015, abs(r - want)) + 0.35 * smoothstep(want, want * 0.6, r)) * step(hash12(id + 5.0), 0.3);
}
// points of light, few of them bright
vec2 star(vec2 q, float size, float keep) {
	vec2 id = floor(q / size);
	vec2 h = hash22(id + 17.0);
	float r = length((fract(q / size) - 0.2 - 0.6 * h) * size);
	float big = pow(hash12(id + 31.0), 5.0);
	float w = 0.035 + 0.075 * big;
	return vec2(exp(-r * r / (w * w)) + 0.10 * exp(-r / (w * 2.6)), hash12(id + 2.0) * 6.28) * vec2(step(hash12(id + 23.0), keep) * (0.45 + big * 1.4), 1.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	if (in_the_way(v_pos, eye, FRAGCOORD.xy)) discard;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	if (!FRONT_FACING) n = -n;
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	float look = floor(v_aux.y * 4.0 + 0.5);
	vec3 q = v_rest;
	vec3 rn = normalize(cross(dFdx(q), dFdy(q)) + 1e-9);
	float bird = v_aux.w > 0.5 ? 0.0 : v_bird;
	vec3 w = pow(abs(rn), vec3(3.0));
	w /= w.x + w.y + w.z;
	Skin s;
	s.ao = COLOR.a;
	s.trans = 0.0;
	s.glow = vec3(0.0);
	s.rough = 0.62;
	vec4 big = cloud_on(q, w, 0.031);
	vec4 mid = cloud_on(q + 7.0, w, 0.13);
	vec4 fine = cloud_on(q + 3.0, w, 0.61);
	float near = smoothstep(60.0, 12.0, d);

	if (look < 0.5) {
		// a printer's gradation from slate to paper, broken into speckles where the two meet
		float pale = v_aux.x;
		float edge = pale + (mid.r - 0.5) * 0.42 + (fine.g - 0.5) * 0.34;
		vec3 slate = mix(vec3(0.030, 0.056, 0.078), vec3(0.085, 0.138, 0.168), smoothstep(0.32, 0.72, big.r * 0.6 + mid.g * 0.4));
		slate = mix(slate, vec3(0.150, 0.195, 0.205), smoothstep(0.57, 0.72, fine.r * 0.45 + mid.b * 0.55) * 0.55);
		slate = mix(slate, vec3(0.092, 0.098, 0.052), smoothstep(0.50, 0.75, big.g + 0.12 * mid.r) * smoothstep(0.1, 0.8, rn.y * sign(rn.y)) * 0.45 * step(v_aux.w, 0.5) * (1.0 - pale));
		slate *= 1.0 + 0.75 * smoothstep(0.0, 0.42, pale);
		vec3 paper = mix(vec3(0.50, 0.52, 0.50), vec3(0.72, 0.71, 0.65), smoothstep(0.3, 0.7, mid.r));
		paper *= 0.86 + 0.28 * fine.r;
		s.c = mix(slate, mix(slate, paper, 0.5) , smoothstep(0.30, 0.50, edge));
		s.c = mix(s.c, paper, smoothstep(0.48, 0.66, edge));
		// pleats from the chin to the navel
		float k = (UV.y - 1.0) * 46.0;
		float line = floor(k);
		float own = hash12(vec2(line, 4.0));
		float room = step(1.0, UV.y) * step(v_aux.w, 0.5) * smoothstep(0.10, 0.135, UV.y - 1.0) * smoothstep(0.90, 0.865, UV.y - 1.0);
		room *= smoothstep(-22.6 + own * 0.8, -21.4 + own * 0.8, UV.x) * smoothstep(1.2 + own * 4.5, -1.5 + own * 4.5, UV.x);
		room *= 1.0 - bird * smoothstep(-15.5 + own * 2.5, -12.5 + own * 2.5, UV.x);
		float f = fract(k + (big.r - 0.5) * 0.5) - 0.5;
		float thin = fwidth(k);
		float clear = smoothstep(0.9, 0.25, thin);
		float cut = smoothstep(0.30, 0.49, abs(f));
		s.c *= 1.0 - room * mix(0.22, 0.74 * cut, clear);
		s.c = mix(s.c, s.c * vec3(1.08, 0.94, 0.88), room * cut * 0.6);
		s.ao *= 1.0 - 0.6 * room * mix(0.3, cut, clear);
		n = normalize(n + bt * room * clear * sin(f * PI) * abs(f) * 1.5);
		// the pleats break up into breast feathers, row under row
		float down = bird * smoothstep(-15.5, -12.0, UV.x + (fine.r - 0.5) * 2.0) * smoothstep(21.5, 20.5, UV.x);
		vec4 f4 = plumage(vec2(UV.x * 1.25, UV.y * 13.0));
		float seen = smoothstep(0.55, 0.12, fwidth(UV.x * 1.25)) * down;
		s.c *= mix(1.0, (0.62 + 0.42 * f4.x + 0.22 * f4.z) * mix(1.0, 0.55, f4.y), seen);
		s.c = mix(s.c, mix(vec3(0.23, 0.29, 0.33), vec3(0.66, 0.65, 0.60), pale), seen * smoothstep(0.72, 0.98, f4.x) * 0.45);
		s.ao *= 1.0 - 0.45 * f4.y * seen;
		n = normalize(n + (t * (0.5 - f4.x) * 0.35 + bt * f4.w * 0.30) * seen);
		// what a long life leaves
		vec2 side = abs(rn.y) > 0.75 ? q.zx : vec2(q.z, UV.y * 9.0);
		float mark = (1.0 - 0.8 * down) * max(scars(side, 3.4, 0.045), scars(side + 11.0, 1.7, 0.022) * 0.8) * 0.8 + rings(side + 5.0, 2.3) * 0.55;
		s.c = mix(s.c, vec3(0.42, 0.44, 0.42), sat(mark) * (0.35 + 0.5 * fine.r) * smoothstep(110.0, 30.0, d) * (1.0 - 0.6 * pale));
		s.c *= 0.80 + 0.36 * fine.b;
		vec3 dn = vec3(fine.r - 0.5, mid.r - 0.5, fine.g - 0.5) * 0.20 * near;
		n = normalize(n + t * dn.x + bt * dn.z + (t * (mid.r - 0.5) + bt * (mid.g - 0.5)) * 0.22);
		// freckles along the flank, waking with the lamps
		float flank = v_aux.w > 0.5 ? 0.35 * smoothstep(0.1, 0.5, v_aux.z) * step(0.0, v_n.y) : exp(-pow(abs((abs(abs(UV.y - 0.5) - 0.42) - 0.0) / 0.12), 2.0)) * step(UV.y, 1.15) + 0.8 * step(1.85, UV.y);
		flank *= smoothstep(-21.0, -14.0, q.z) * smoothstep(23.0, 17.0, q.z);
		vec2 at = v_aux.w > 0.5 ? q.xz : vec2(q.z, UV.y * 9.0);
		float grouped = smoothstep(0.42, 0.68, mid.b * 0.5 + big.b * 0.5) * 0.7 + 0.18;
		vec2 a = star(at, 0.62, grouped * flank);
		vec2 b = star(at + 40.0, 1.35, grouped * flank);
		float dusk = g_lamps * g_lamps;
		float lit = a.x * (0.75 + 0.25 * sin(TIME * 0.7 + a.y)) * 0.7 + b.x * (0.7 + 0.3 * sin(TIME * 0.45 + b.y)) * 1.5;
		s.c = mix(s.c, vec3(0.55, 0.62, 0.60), sat(lit) * 0.35);
		s.glow = mix(vec3(0.42, 0.72, 1.0), vec3(1.0, 0.86, 0.60), smoothstep(2.0, 5.0, b.y)) * lit * dusk * 0.62;
	} else if (look < 1.5) {
		s.c = vec3(0.050, 0.034, 0.034) * (0.6 + fine.r);
		s.rough = 0.4;
	} else if (look < 2.5) {
		s.c = mix(vec3(0.30, 0.29, 0.25), vec3(0.60, 0.58, 0.50), v_aux.x) * (0.55 + 0.75 * fine.r) * (0.35 + 0.65 * COLOR.a);
		s.rough = 0.9;
	} else {
		// a dark amber eye with a calm light far inside
		vec2 e = (UV - 0.5) * 2.0;
		float r = length(e);
		float fan = texture(g_noise, vec2(atan(e.x, e.y) * 0.9, r * 0.35)).r;
		float hole = smoothstep(0.38, 0.31, length(e * vec2(0.66, 1.0)));
		vec3 iris = mix(vec3(0.085, 0.052, 0.026), vec3(0.24, 0.155, 0.065), fan * smoothstep(0.62, 0.30, r));
		s.c = mix(iris, vec3(0.05, 0.05, 0.055), smoothstep(0.56, 0.70, r)) * (1.0 - 0.94 * hole);
		vec3 warm = mix(vec3(1.0, 0.66, 0.28), vec3(0.62, 0.84, 1.0), 0.18);
		s.glow = warm * u_calm * (0.50 * smoothstep(0.60, 0.28, r) * (1.0 - hole) * (0.35 + fan) + 0.10 * hole) * (0.35 + 1.1 * g_lamps);
		s.rough = 0.08;
		s.ao = 1.0;
	}

	s.glow += mix(vec3(0.45, 0.74, 1.0), vec3(1.0, 0.72, 0.40), fine.r) * v_light * (0.10 + 1.6 * smoothstep(0.50, 0.72, mid.r * 0.5 + fine.g * 0.5)) * step(look, 2.5);

	// wet skin shines; water that is still running draws bright threads down the sides
	float under = smoothstep(0.35, -0.25, v_pos.y - g_sky.w) * g_rock_mix.z;
	float wet = max(max(u_wet, under), g_weather.y * 0.6);
	s.c *= 1.0 - 0.30 * wet * step(look, 2.5);
	if (look < 2.5) s.rough = mix(s.rough, 0.34 + 0.26 * fine.g, wet * 0.9);
	if (u_run > 0.01) {
		vec2 fall = vec2(q.z * 0.55 + (v_aux.w > 0.5 ? q.x * 0.55 : 0.0), v_pos.y * 0.085 + TIME * 0.42);
		float thread = texture(g_noise, fall).r * 0.55 + texture(g_noise, fall * vec2(3.1, 1.6) + 0.4).g * 0.45;
		float drip = smoothstep(0.60 - 0.12 * u_run, 0.80 - 0.12 * u_run, thread) * u_run * (1.0 - under) * (1.0 - 0.55 * sat(n.y));
		s.c = mix(s.c, vec3(0.70, 0.74, 0.74), drip * 0.75);
		s.rough = mix(s.rough, 0.5, drip);
	}
	s.ao = s.ao / (1.0 - 0.45 * luma(s.c) * (1.0 - s.ao));
	WHALE_LIGHT_UP(s, n, n)
	BASK
}
WBW_LIGHT
