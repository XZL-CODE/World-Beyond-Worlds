// The coat of the moon moth: white fur, feathered antennae, legs, and two dark eyes with a moon in them.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "moth_moon.gdshaderinc"
uniform vec3 u_look = vec3(0.0, 0.0, -1.0);         // where the eyes turn, seen from the head
const vec3 NECK = vec3(0.0, -0.05, -2.0);
varying vec3 v_head;

mat2 spin(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

void vertex() {
	v_aux = CUSTOM0;
	float part = floor(CUSTOM0.w * 5.0 + 0.5);
	vec3 p = VERTEX, n = NORMAL;
	float along = CUSTOM0.z;
	v_head = n;
	if (part > 3.5 || (part > 0.5 && part < 2.5)) {
		if (part > 1.5 && part < 2.5) {
			// antennae tremble, spread and lean into the wind, their tips last
			float side = sign(p.x);
			float k = along * along;
			p.y += k * (0.20 * sin(u_head.w - along * 2.4) + 0.05 * sin(u_head.w * 3.7 + side) - 0.55 * u_tail.y);
			p.x += side * k * (u_head.z + 0.10 * sin(u_head.w * 0.7 + side * 0.6 - along * 2.0));
			p.z += k * 0.9 * u_tail.y;
		}
		vec3 q = p - NECK;
		mat2 nod = spin(u_head.y);
		q.zy = vec2(nod * vec2(-q.z, q.y)) * vec2(-1.0, 1.0);
		n.zy = vec2(nod * vec2(-n.z, n.y)) * vec2(-1.0, 1.0);
		mat2 turn = spin(-u_head.x);
		q.xz = turn * q.xz;
		n.xz = turn * n.xz;
		p = NECK + q;
	} else if (part > 2.5) {
		// legs are drawn up into the fur when it flies
		vec3 in_fur = vec3(p.x * 0.62, -0.55 - 0.42 * along + 0.12 * p.y, p.z * 0.75 + 0.95 * along);
		p = mix(in_fur, p, u_body.w);
	}
	float hair = CUSTOM0.x;
	if (part < 0.5) {
		float far = clamp((p.z - 0.2) / 3.4, 0.0, 1.0);
		float swell = u_body.z * (p.z > 0.2 ? cos(p.z * 1.4) * 0.6 + 0.5 : 0.35);
		p.xy *= 1.0 + 0.030 * swell;
		p.y += far * far * u_body.x * 1.5;
		p.x += far * far * u_body.y * 1.4;
		p.z += far * swell * 0.05;
	}
	vec3 at = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	// wind in the fur
	float w = TIME * 2.2 + dot(at, vec3(0.9, 0.5, 0.7)) * 1.3 + UV.x * 3.0;
	p += vec3(sin(w), cos(w * 1.2) * 0.6, 0.4 * sin(w * 0.8)) * 0.035 * hair * hair * (part > 1.5 ? 0.25 : 1.0) * (0.35 + g_weather.x + 1.3 * u_tail.y);
	VERTEX = p;
	NORMAL = n;
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	float part = floor(v_aux.w * 5.0 + 0.5);
	Skin s;
	s.c = COLOR.rgb * COLOR.rgb;
	s.ao = COLOR.a;
	s.rough = 0.92;
	s.trans = 0.55;
	float rim = pow(max(1.0 - abs(dot(n, rd)), 0.0), 2.5);
	vec3 silver = vec3(0.86, 0.94, 1.0);
	s.glow = s.c * silver * u_glow * (0.35 + 0.65 * v_aux.x) * (0.55 + 0.9 * rim);
	if (part < 3.5) {
		// the ends of the hairs hold the light round its outline
		s.glow += s.c * rim * v_aux.x * (sky_light(vec3(0.0, 1.0, 0.0)) * 0.9 + g_sun_col * pow(sat(dot(rd, g_sun_dir)), 4.0) * 0.35 * far_sun(v_pos));
	} else {
		vec3 q = normalize(v_head);
		float facets = texture(g_noise, UV * 3.0).b;
		s.c = mix(vec3(0.020, 0.026, 0.050), vec3(0.055, 0.072, 0.125), smoothstep(0.2, 0.9, q.y * 0.5 + 0.5) * (0.6 + 0.5 * facets));
		s.rough = 0.12;
		s.trans = 0.0;
		// a new moon swims in the dark and shows where it looks
		vec3 look = normalize(u_look);
		float side = sign(q.x);
		vec3 middle = normalize(normalize(vec3(0.80 * side, 0.04, -0.46)) + look * 0.62);
		float r = acos(clamp(dot(q, middle), -1.0, 1.0));
		float cut = acos(clamp(dot(q, normalize(middle + vec3(0.0, 0.20, 0.0) - look * 0.10)), -1.0, 1.0));
		float moon = smoothstep(0.50, 0.46, r) * smoothstep(0.42, 0.50, cut);
		float light = 0.35 + 0.65 * g_lamps;
		s.glow = silver * (0.34 * moon + 0.05 * smoothstep(0.75, 0.2, r)) * light * (0.55 + 0.9 * luma(sky_light(vec3(0.0, 1.0, 0.0))) + u_glow);
		s.ao = 1.0;
	}
	s.ao = s.ao / (1.0 - 0.45 * luma(s.c) * (1.0 - s.ao));
	MOTH_LIGHT_UP(s, n, 0.2)
	BASK
}
WBW_LIGHT
