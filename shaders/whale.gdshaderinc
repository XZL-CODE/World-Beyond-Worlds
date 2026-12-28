// How the great whale bends, shared by its skin and by what grows on it. creatures/whale.gd has the same sums in spine() and fin().
// Rest pose: nose at z -23, tail at z +23. CUSTOM0 and uv: see tools/bake/whale.py.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/wet.gdshaderinc"
global uniform float g_lamps;
uniform vec4 u_stroke = vec4(0.0, 0.0, 0.0, 0.0);   // phase of the tail, how far it swings, phase of the fins, how far they beat
uniform vec4 u_pose = vec4(0.0, 0.0, 0.0, 0.0);     // bent to the side, arched, head lifted, mouth open
uniform vec4 u_fins = vec4(0.0, 0.0, 0.0, 0.0);     // both raised, swept back, turned, breath
uniform float u_wet = 1.0;                          // water on it: 1 just out of the sea .. 0 dry
uniform float u_run = 0.0;                          // water still running off
uniform float u_calm = 1.0;                         // light in the eyes
const vec3 FIN = vec3(4.0, -2.3, -8.6);

varying vec3 v_rest;
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying vec4 v_aux;

// the middle line of the body: how far aside and how far up it runs at z
vec2 spine(float z) {
	float k = clamp((z + 10.0) / 33.0, 0.0, 1.0);
	float s = u_stroke.y * ((0.06 + 0.94 * k * k) * sin(u_stroke.x - z * 0.105) - 0.05 * sin(u_stroke.x + 1.6));
	float h = min(z + 4.0, 0.0);
	float b = z * z * 0.01;
	return vec2(u_pose.x * b * (z > 0.0 ? 1.0 : 0.45), s + u_pose.y * b + u_pose.z * h * h * 0.01);
}
mat2 spin(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

void bend(inout vec3 p, inout vec3 n, inout vec3 t, float far, float is_fin) {
	if (is_fin > 0.5) {
		float side = sign(p.x);
		vec3 q = p - vec3(side * FIN.x, FIN.y, FIN.z);
		mat2 up = spin(side * (u_fins.x + u_stroke.w * (0.35 + 0.65 * far) * sin(u_stroke.z - far * 1.3) + u_fins.x * 0.35 * far));
		mat2 aft = spin(side * u_fins.y * (0.75 + 0.4 * far));
		mat2 turn = spin(u_fins.z + u_stroke.w * 0.45 * cos(u_stroke.z - far * 1.3));
		q.yz = turn * q.yz; n.yz = turn * n.yz; t.yz = turn * t.yz;
		q.xz = aft * q.xz; n.xz = aft * n.xz; t.xz = aft * t.xz;
		q.xy = up * q.xy; n.xy = up * n.xy; t.xy = up * t.xy;
		p = q + vec3(side * FIN.x, FIN.y, FIN.z);
	} else {
		float jaw = u_pose.w * far;
		vec3 q = p - vec3(0.0, -1.5, -12.8);
		mat2 open = spin(-jaw);
		q.yz = open * q.yz; n.yz = open * n.yz;
		p = q + vec3(0.0, -1.5, -12.8);
		float chest = u_fins.w * smoothstep(12.0, 2.0, abs(p.z + 7.0)) * smoothstep(1.5, -1.5, p.y);
		p.xy *= 1.0 + 0.022 * chest;
		// the thin edges of the tail come after
		float wing = smoothstep(1.0, 7.9, abs(p.x)) * smoothstep(15.0, 20.0, p.z);
		p.y -= u_stroke.y * 0.42 * wing * cos(u_stroke.x - p.z * 0.105);
	}
	vec2 a = spine(p.z);
	vec2 d = (spine(p.z + 0.4) - spine(p.z - 0.4)) / 0.8;
	vec3 z = normalize(vec3(d, 1.0));
	vec3 x = normalize(vec3(z.z, 0.0, -z.x));
	vec3 y = cross(z, x);
	mat3 m = mat3(x, y, z);
	p = vec3(a, p.z) + x * p.x + y * p.y;
	n = m * n;
	t = m * t;
}

// the rest is what every solid thing in the world shares
struct Skin { vec3 c; float rough; float ao; float trans; vec3 glow; };

#define WHALE_VERTEX(far, is_fin) \
	v_aux = CUSTOM0; \
	v_rest = VERTEX; \
	vec3 p = VERTEX, n = NORMAL, t = TANGENT; \
	bend(p, n, t, far, is_fin); \
	VERTEX = p; NORMAL = n; TANGENT = t; \
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz; \
	v_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz); \
	v_t = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);

#define WHALE_LIGHT_UP(s, n, face) \
	float hush = hush_at(v_pos.xz); \
	vec3 c = mix(s.c, vec3(luma(s.c)) * vec3(0.50, 0.53, 0.60), hush * 0.9); \
	ALBEDO = c; ROUGHNESS = s.rough; METALLIC = 0.0; SPECULAR = 0.5; \
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); \
	AO = s.ao; AO_LIGHT_AFFECT = 0.0; \
	IRRADIANCE = vec4(sky_light(n), 1.0); \
	vec3 r = reflect(rd, n); \
	RADIANCE = vec4(s.rough > 0.7 ? sky_light(r) * PI * 0.55 : mix(g_amb_down * 0.3, sky_seen(r, s.rough), smoothstep(-0.3, 0.15, r.y)), 1.0); \
	EMISSION = s.glow * (1.0 - hush) + c * (wave_glow(v_pos) + water_light(v_pos, n) * s.ao / PI) + wave_glow(v_pos) * 0.12; \
	FOG = haze_at(eye, v_pos, 0.0); \
	v_sun = far_sun(v_pos) * under_light(v_pos); \
	v_trans = s.trans;
