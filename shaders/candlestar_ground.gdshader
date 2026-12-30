// Salt. Level ground is crusted into plates with raised seams, steps hold pools that mirror the sky, walls hang in folded
// curtains; the wick-stone in the middle is char. The vertex half is that of shaders/ground.gdshader.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "candlestar_heaven.gdshaderinc"

global uniform vec3 g_eye;
uniform float u_reach = 56.0;
uniform vec3 u_wick = vec3(0.0, 0.0, 27.0);      // x, z, radius of the char
varying vec3 v_pos;

void vertex() {
	float side = MODEL_MATRIX[0].x;
	vec2 origin = MODEL_MATRIX[3].xz;
	float skirt = VERTEX.y;
	vec2 at = (VERTEX.xz - origin) / side;
	vec2 g = round(at * UV.x);
	float reach = u_reach * exp2(UV.y);
	float far = distance(g_eye.xz, origin + side * 0.5);
	g -= fract(g * 0.5) * 2.0 * smoothstep(reach * 0.70, reach * 0.97, far);
	vec2 p = origin + g * side / UV.x;
	float y = land_y(p);
	vec3 n = land_normal(p, 0.0);
	vec3 q = vec3(p.x, y, p.y);
	// not right before the eye: the camera keeps clear of the ground, not of what is broken out of it
	float wall = smoothstep(0.62, 0.36, n.y) * (1.0 - smoothstep(60.0, 105.0, distance(g_eye, q))) * smoothstep(0.5, 3.0, distance(g_eye, q));
	if (wall > 0.0) {
		vec2 along = vec2(dot(p, normalize(vec2(-n.z, n.x) + 1e-4)), y);
		q += n * (textureLod(g_rock, along * vec2(0.16, 0.035), 2.0).g - 0.55) * 1.3 * wall;
	}
	VERTEX = land_skirt(q, n, skirt, at);
	v_pos = mix(q, VERTEX, smoothstep(0.85, 0.6, n.y));
	NORMAL = n;
}

// plates of crust: x how close to a seam, yz the way across it, w a number of the plate's own
vec4 plates(vec2 p) {
	vec2 id = floor(p), f = p - id;
	float d1 = 9.0, d2 = 9.0, own = 0.0;
	vec2 c1 = vec2(0.0), c2 = vec2(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 o = vec2(float(i), float(j));
		vec2 c = o + 0.14 + 0.72 * hash22(id + o) - f;
		float d = dot(c, c);
		if (d < d1) { d2 = d1; c2 = c1; d1 = d; c1 = c; own = hash12(id + o + 5.3); }
		else if (d < d2) { d2 = d; c2 = c; }
	}
	vec2 way = normalize(c2 - c1 + 1e-4);
	return vec4(dot(0.5 * (c1 + c2), way), way, own);
}

void fragment() {
	vec3 p = v_pos;
	if (dot(p.xz, p.xz) > g_sky.y * g_sky.y) discard;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = land_normal(p.xz, d);
	vec3 face = land_face(VERTEX, INV_VIEW_MATRIX);
	vec4 m = land_mask(p.xz);
	float up = p.y - g_sky.w;
	float big = texture(g_noise, p.xz * 0.0113).g;
	float mid = texture(g_noise, p.xz * 0.061).r;
	float fine = texture(g_noise, p.xz * 0.71).g;
	float worn = smoothstep(0.25, 0.75, m.r + (fine - 0.5) * 0.45);
	float flat_ = smoothstep(0.70, 0.90, n.y);

	// crust
	vec3 c = mix(vec3(0.70, 0.725, 0.76), vec3(0.80, 0.785, 0.755), smoothstep(0.3, 0.7, mid * 0.6 + big * 0.4)) * (0.88 + 0.2 * fine);
	vec3 nn = vec3(0.0);
	float ao = 1.0;
	float close = smoothstep(85.0, 25.0, d) * flat_ * (1.0 - worn * 0.85);
	if (close > 0.0) {
		vec4 k = plates(p.xz * 0.62 + (vec2(mid, big) - 0.5) * 0.7);
		float w = 0.032 + 0.035 * fine;
		float seam = smoothstep(w, 0.0, k.x);
		nn += vec3(k.y, 0.0, k.z) * seam * (1.0 - seam) * -1.5 * close;
		c *= mix(1.0, (0.90 + 0.14 * k.w) * (1.0 + 0.10 * seam) * (1.0 - 0.09 * smoothstep(w * 3.0, w, k.x) * (1.0 - seam)), close);
	}
	float grain = smoothstep(16.0, 3.0, d);
	if (grain > 0.0) {
		vec4 g = texture(g_rock, p.xz * 0.9);
		nn += vec3(g.b - 0.5, 0.0, g.a - 0.5) * 0.22 * grain * flat_;
		float glint = step(0.985, hash12(floor(p.xz * 60.0))) * pow(sat(dot(reflect(rd, normalize(vec3(hash22(floor(p.xz * 60.0)) - 0.5, 1.0).xzy)), g_sun_dir)), 24.0);
		c += glint * grain * 0.9;
	}

	// walls: curtains folded top to bottom, thin beds of older, warmer salt
	float wall = 1.0 - flat_;
	if (wall > 0.0) {
		vec3 w = tri_w_on(vec3(n.x, 0.001, n.z), normalize(vec3(face.x, 0.001, face.z)));
		vec3 q = p * vec3(1.0, 0.34, 1.0);
		vec4 a = texture(g_rock, q.zy * 0.13) * w.x + texture(g_rock, q.xy * 0.13) * w.z;
		vec4 b = texture(g_rock, q.zy * 0.47 + 0.3) * w.x + texture(g_rock, q.xy * 0.47 + 0.3) * w.z;
		float bed = texture(g_noise, vec2(p.y * 0.061 + big * 0.25, 0.41)).g;
		float cav = a.g * 0.62 + b.g * 0.38;
		vec3 s = mix(vec3(0.62, 0.66, 0.73), vec3(0.80, 0.79, 0.775), smoothstep(0.25, 0.75, cav));
		s = mix(s, vec3(0.70, 0.60, 0.51), 0.16 * smoothstep(0.55, 0.78, bed));
		s = mix(s, vec3(0.54, 0.63, 0.70), 0.30 * smoothstep(0.45, 0.25, bed));
		vec3 side = normalize(vec3(-n.z, 0.0, n.x) + 1e-4);
		nn += (side * ((a.b - 0.5) * 0.9 + (b.b - 0.5) * 0.5) + vec3(0.0, (a.a - 0.5) * 0.4 - (bed - 0.5) * 0.5, 0.0)) * wall;
		c = mix(c, s, wall);
		ao = mix(1.0, 0.62 + 0.45 * cav, wall);
	}
	// trodden salt: smooth, a little grey and warm
	c = mix(c, vec3(0.47, 0.43, 0.38) * (0.82 + 0.3 * fine), worn * 0.62 * smoothstep(0.6, 0.8, n.y));

	// char: the wick-stone and the ash around its foot
	float r = distance(p.xz, u_wick.xy);
	float char_ = smoothstep(u_wick.z + 6.0, u_wick.z - 2.0, r + (mid - 0.5) * 9.0 + (fine - 0.5) * 3.0);
	float ember = 0.0;
	if (char_ > 0.0) {
		float turn = atan(p.z - u_wick.y, p.x - u_wick.x);
		vec2 q = vec2(turn * 3.0 + p.y * 0.045, p.y * 0.05);           // fibres twist as they climb
		float th = texture(g_noise, q * vec2(1.6, 0.35)).r * 0.6 + texture(g_noise, q * vec2(5.1, 0.9)).g * 0.4;
		vec3 soot = mix(vec3(0.020, 0.020, 0.025), vec3(0.150, 0.142, 0.148), smoothstep(0.35, 0.72, th));
		soot = mix(soot, vec3(0.20, 0.19, 0.185), flat_ * (0.25 + 0.5 * worn));
		c = mix(c, soot, char_);
		nn += normalize(vec3(-n.z, 0.0, n.x) + 1e-4) * (th - 0.5) * 1.8 * char_ * wall;
		ember = char_ * wall * smoothstep(12.0, 40.0, up) * smoothstep(0.60, 0.80, texture(g_noise, q * vec2(3.3, 1.1) + 0.2).b) * (0.6 + 0.4 * sin(TIME * 0.5 + p.y * 0.4 + turn * 2.0));
	}

	vec3 s = normalize(n + nn);
	float wet = smoothstep(0.10, -0.03, up + (fine - 0.5) * 0.08);
	// what lies under water is seen through a sheet of night: darker and bluer than the dry salt
	c *= mix(vec3(1.0), vec3(0.40, 0.52, 0.60), smoothstep(0.04, -0.16, up)) * (1.0 - 0.12 * wet);
	float rough = mix(0.82, 0.35, wet);
	rough = mix(rough, 1.0, smoothstep(0.04, -0.16, up));      // under water there is no wet skin that could shine
	// pools held by the steps
	float pool = smoothstep(0.42, 0.62, m.b + (mid - 0.5) * 0.25) * flat_;
	vec3 em = vec3(1.0, 0.36, 0.08) * ember * 0.9;
	c = mix(c, c * vec3(0.62, 0.80, 0.86), pool);
	if (pool > 0.01) {
		vec2 rip = (texture(g_noise, p.xz * 0.23 + TIME * 0.011).rg - 0.5) * 0.02;
		vec3 pn = normalize(vec3(rip.x, 1.0, rip.y));
		s = normalize(mix(s, pn, pool * 0.9));
		vec3 rr = reflect(rd, pn);
		float F = 0.12 + 0.88 * pow(max(1.0 - max(-dot(pn, rd), 0.0), 0.0), 2.7);
		em += heaven_seen(p, normalize(vec3(rr.x, abs(rr.y) + 0.002, rr.z)), 2.0 * p.y - eye.y - g_sky.w, d) * F * pool * m.a;
		c *= 1.0 - F * pool;
		rough = mix(rough, 0.9, pool);
	}

	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = mix(0.45, 1.0, m.a) * ao;            // walls throw light at each other
	v_irr = sky_light(s) * (1.0 + 0.7 * wall);
	v_rad = sky_light(s) * PI * 0.6;
	EMISSION = wave_glow(p) * (0.12 + c) + em * (1.0 - hush_at(p.xz));
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	// light soaks into salt and comes out softly on the shaded side
	v_trans = 0.6 * (1.0 - char_);
	BASK
}
WBW_LIGHT
