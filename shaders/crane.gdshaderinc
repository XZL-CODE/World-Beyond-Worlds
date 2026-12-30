// How the crane hangs on her bones, shared by body and feathers. creatures/crane.gd moves the bones, tools/bake/crane.py made the
// vertices and says what CUSTOM0 and uv hold. Rest pose: wings open along x, neck along -z, legs along +z.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/wet.gdshaderinc"
uniform mat4 u_bones[28];                           // body, 12 of the neck, head, jaw, 3 a leg, 3 a wing, tail; from rest to now
uniform vec4 u_right = vec4(0.0);                   // right wing: arm folded, hand folded, how far the air bends the arm feathers up, the fingers
uniform vec4 u_left = vec4(0.0);
uniform vec4 u_air = vec4(0.0, 0.0, 0.0, 1.0);      // trembling of the tips, feathers ruffled, breath, seen (0: still inside the mist)
uniform vec4 u_face = vec4(0.0, 1.0, 0.0, 0.0);     // lids shut, light in the eye

varying vec3 v_rest;
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying vec4 v_aux;

const vec3 SHOULDER = vec3(0.95, 0.75, -1.35);
const vec3 ELBOW = vec3(3.70, 0.80, -0.80);
const vec3 WRIST = vec3(7.45, 0.85, -1.75);
const vec3 HAND = vec3(9.35, 0.85, -1.35);
const vec3 TURNS = vec3(1.51, -1.13, 1.50);         // how far upper arm, forearm and hand turn back when the wing is folded, as in crane.gd

vec3 heading(vec3 v, float a) {                     // about y, from +x towards +z
	float c = cos(a), s = sin(a);
	return vec3(v.x * c - v.z * s, v.y, v.x * s + v.z * c);
}
void raise(inout vec3 q, inout vec3 n, inout vec3 t, float a) {      // bends a feather up along its length
	vec3 d = normalize(vec3(t.x, 0.0, t.z) + vec3(1e-5, 0.0, 0.0));
	float l = dot(q, d);
	q += d * l * (cos(a * 0.5) - 1.0) + vec3(0.0, l * sin(a * 0.5), 0.0);
	n = normalize(n - d * sin(a));
	t = normalize(t + vec3(0.0, sin(a), 0.0));
}

void on_bones(inout vec3 p, inout vec3 n, inout vec3 t, int bone, float next) {
	vec3 a = (u_bones[bone] * vec4(p, 1.0)).xyz, b = mat3(u_bones[bone]) * n, c = mat3(u_bones[bone]) * t;
	if (next > 0.001) {
		mat4 m = u_bones[bone + 1];
		a = mix(a, (m * vec4(p, 1.0)).xyz, next);
		b = mix(b, mat3(m) * n, next);
		c = mix(c, mat3(m) * t, next);
	}
	p = a;
	n = normalize(b);
	t = normalize(c);
}

// a feather of the wing: turned about its root so that the wing shuts like a fan, bent by the air, then taken along by the arm
void on_wing(inout vec3 p, inout vec3 n, inout vec3 t, float s, float before, float v, float side, float stiff) {
	vec4 w = side > 0.0 ? u_right : u_left;
	vec3 root = s < 1.0 ? mix(SHOULDER, ELBOW, s) : (s < 2.0 ? mix(ELBOW, WRIST, s - 1.0) : mix(WRIST, HAND, s - 2.0));
	root.z -= before;
	root.x *= side;
	vec3 q = p - root;
	float up = mix(w.z, w.w, smoothstep(1.0, 2.9, s)) * mix(0.22, 1.0, stiff);
	float shiver = sin(TIME * (9.0 + 5.0 * fract(s * 7.3)) + s * 41.0) * u_air.x * (0.25 + stiff);
	raise(q, n, t, up * v + shiver * v * v * 0.12 + u_air.y * (0.25 + 0.3 * fract(s * 23.7 + before * 5.0)) * (1.0 - 0.6 * stiff));
	float shut = s < 2.0 ? mix(0.12, 0.26, s * 0.5) : 0.38 + 1.05 * (s - 2.0);
	if (stiff > 0.5 && before > 0.1) shut = 1.45;        // the thumb
	int k = int(min(s, 2.99));
	float near = s - floor(s + 0.5);
	float next = 0.0;
	if (abs(near) < 0.14 && s > 0.5 && s < 2.5) {
		k = int(s + 0.5) - 1;
		next = smoothstep(-0.14, 0.14, near);
	}
	vec3 at = vec3(0.0), nn = vec3(0.0), tt = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float much = i == 0 ? 1.0 - next : next;
		if (much < 0.001) continue;
		int b = k + i;
		float a = (shut - TURNS[b]) * (b == 2 ? w.y : w.x) * side;
		mat4 m = u_bones[(side > 0.0 ? 21 : 24) + b];
		at += much * (m * vec4(root + heading(q, a), 1.0)).xyz;
		nn += much * (mat3(m) * heading(n, a));
		tt += much * (mat3(m) * heading(t, a));
	}
	p = at;
	n = normalize(nn);
	t = normalize(tt);
}

#define TO_WORLD(p, n, t) \
	VERTEX = p; NORMAL = n; TANGENT = t; \
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz; \
	v_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz); \
	v_t = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);

// the rest is what every solid thing in the world shares
struct Skin { vec3 c; float rough; float ao; float trans; };

#define CRANE_LIGHT_UP(s, n) \
	float hush = hush_at(v_pos.xz); \
	vec3 c = mix(s.c, vec3(luma(s.c)) * vec3(0.50, 0.53, 0.60), hush * 0.9); \
	float ao = s.ao / (1.0 - 0.55 * luma(c) * (1.0 - s.ao)); \
	ALBEDO = c; ROUGHNESS = s.rough; METALLIC = 0.0; SPECULAR = 0.5; \
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); \
	AO = ao; AO_LIGHT_AFFECT = 0.0; \
	IRRADIANCE = vec4(mix(sky_light(n), sky_light(-n), s.trans * 0.35), 1.0); \
	vec3 r = reflect(rd, n); \
	RADIANCE = vec4(s.rough > 0.6 ? sky_light(r) * PI * 0.55 : mix(g_amb_down * 0.3, sky_seen(r, s.rough), smoothstep(-0.3, 0.15, r.y)), 1.0); \
	EMISSION = c * (wave_glow(v_pos) + water_light(v_pos, n) * ao / PI) + wave_glow(v_pos) * 0.12; \
	vec4 air = haze_at(eye, v_pos, 0.0); \
	FOG = vec4(air.rgb, max(air.a, 1.0 - u_air.w)); \
	v_sun = far_sun(v_pos) * under_light(v_pos); \
	v_trans = s.trans;
