// How the ink dragon hangs on its line, shared by skin and hair. creatures/dragon.gd lays the line; spine() there is the same sum.
// Laid out straight: nose at z -7.5, tail at z 62.5, right side +x. The spare numbers of a vertex: see tools/bake/dragon.py.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/wet.gdshaderinc"
const int KNOTS = 48;
const float STEP = 1.5, FIRST = -7.5;
uniform vec4 u_line[48];                            // where the body runs, a knot every STEP metres; w: 1 flat on the rock .. 0 round
uniform vec4 u_up[48];                              // where its back points; as long as the body is big there
uniform vec4 u_legs[4];                             // front right, front left, hind right, hind left: swing, splay, knee, foot
uniform vec4 u_head = vec4(0.15, 0.0, 0.0, 0.0);    // mouth open, lids closed, first eye painted, second eye painted
uniform vec3 u_gaze = vec3(0.0, 0.0, -1.0);         // where the eyes look, in the space of the head
uniform vec3 u_rock = vec3(0.0, 0.0, 1.0);          // out of the rock, in its own space
uniform vec4 u_ink = vec4(-20.0, 0.0, 0.0, 0.0);    // the ring of ink: metres from the nose, strength; how wet it is; how far it is gone
uniform vec4 u_flow = vec4(0.0, 0.0, 0.0, 0.0);     // hair: the running of its waves; how far it trails to the side, up, back
uniform float u_ghost = 0.0;                        // 1: only the pale place it has left on the rock
const vec3 HINGE = vec3(0.0, -0.62, -1.9);
const vec3 KNEE = vec3(1.15, -1.75, 1.75), WRIST = vec3(1.75, -3.45, -0.10);
const vec3 HIP_A = vec3(1.15, -0.45, 13.5), HIP_B = vec3(1.15, -0.40, 37.0);
const float LEG = 1.38;
const vec3 INK = vec3(0.0095, 0.0110, 0.0165), BARE = vec3(0.60, 0.575, 0.51);

varying vec3 v_rest;
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying vec4 v_aux;
varying float v_flat;

mat2 spin(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

// the frame of the body z metres behind the joint of the neck: right, up, back; at: the middle; big: its size
mat3 spine(float z, out vec3 at, out float big, out float lies) {
	float f = (z - FIRST) / STEP;
	int i = clamp(int(floor(f)), 0, KNOTS - 2);
	float u = f - float(i), w = clamp(u, 0.0, 1.0);
	vec3 a = u_line[max(i - 1, 0)].xyz, b = u_line[i].xyz, c = u_line[i + 1].xyz, d = u_line[min(i + 2, KNOTS - 1)].xyz;
	vec3 q2 = 2.0 * a - 5.0 * b + 4.0 * c - d, q3 = 3.0 * b - a - 3.0 * c + d;
	vec3 along = 0.5 * ((c - a) + 2.0 * q2 * w + 3.0 * q3 * w * w);
	at = 0.5 * (2.0 * b + (c - a) * w + q2 * w * w + q3 * w * w * w) + along * (u - w);
	vec3 up = mix(u_up[i].xyz, u_up[i + 1].xyz, w);
	big = length(up);
	lies = mix(u_line[i].w, u_line[i + 1].w, w);
	vec3 back = normalize(along);
	vec3 right = normalize(cross(up, back));
	return mat3(right, cross(back, right), back);
}

// hip, knee and foot of a leg; z of p becomes metres from the hip
void walk(inout vec3 p, inout vec3 n, inout vec3 t, float down, int leg) {
	float side = leg % 2 == 0 ? 1.0 : -1.0;
	vec3 hip = leg < 2 ? HIP_A : HIP_B;
	vec4 a = u_legs[leg];
	vec3 flip = vec3(side, 1.0, 1.0);
	vec3 q = (p * flip - hip) / LEG;
	n *= flip; t *= flip;
	mat2 m = spin(a.w * smoothstep(0.62, 0.78, down));
	q.yz = m * (q.yz - WRIST.yz) + WRIST.yz; n.yz = m * n.yz; t.yz = m * t.yz;
	m = spin(a.z * smoothstep(0.30, 0.50, down));
	q.yz = m * (q.yz - KNEE.yz) + KNEE.yz; n.yz = m * n.yz; t.yz = m * t.yz;
	float free = smoothstep(0.0, 0.16, down);
	m = spin(a.x * free);
	q.yz = m * q.yz; n.yz = m * n.yz; t.yz = m * t.yz;
	m = spin(a.y * free);
	q.xy = m * q.xy; n.xy = m * n.xy; t.xy = m * t.xy;
	p = (q * LEG + vec3(hip.xy, 0.0)) * flip;
	n *= flip; t *= flip;
}

void open_jaw(inout vec3 p, inout vec3 n, float k) {
	mat2 m = spin(-u_head.x * k);
	p.yz = m * (p.yz - HINGE.yz) + HINGE.yz;
	n.yz = m * n.yz;
}

// onto the line, and flat against the rock where it is still a painting. z0: which place of the line carries it; returns how flat
float hang(inout vec3 p, inout vec3 n, inout vec3 t, float z0) {
	vec3 at;
	float big, lies;
	mat3 m = spine(z0, at, big, lies);
	vec3 off = m * vec3(p.xy, p.z - z0) * big;
	off -= u_rock * dot(u_rock, off) * lies * 0.985;
	p = at + off;
	n = m * n;
	t = m * t;
	return lies;
}

// a painting lies on every bump of the rock: it is drawn as if it stood a little nearer
vec4 on_rock(mat4 to_screen, mat4 to_view, vec3 p, vec3 eye, float lies) {
	vec4 a = to_screen * (to_view * vec4(p, 1.0));
	vec4 b = to_screen * (to_view * vec4(p + normalize(eye - p) * 1.5, 1.0));
	a.z = mix(a.z, b.z / b.w * a.w, lies);
	return a;
}

// ink on paper: 0 bare .. 1 black
vec3 washed(float tone, float bare) {
	return mix(INK, BARE * bare, pow(1.0 - clamp(tone, 0.0, 1.0), 2.1));
}
// what is not painted yet, worn off, or dissolving
bool missing(float tone, vec3 rest, vec3 pos, float round_it, float lies) {
	float grain = texture(g_noise, vec2(rest.z * 0.11, round_it * 0.9)).r * 0.5 + texture(g_noise, pos.xy * 0.23 + pos.z * 0.17).g * 0.5;
	float lost = u_ink.w * 1.3 + lies * (smoothstep(16.0, 60.0, rest.z) * 0.95 - 0.10 - tone * 0.30);
	return grain * 0.8 + 0.1 < lost;
}

#define DRAGON_LIGHT_UP(c, n, rough, open) \
	c *= mix(1.0, 0.62, hush_at(v_pos.xz)); \
	ALBEDO = c; ROUGHNESS = rough; METALLIC = 0.0; SPECULAR = 0.5; \
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); \
	LIGHT_VERTEX += (VIEW_MATRIX * MODEL_MATRIX * vec4(u_rock, 0.0)).xyz * v_flat * 1.6; \
	AO = open; AO_LIGHT_AFFECT = 0.0; \
	IRRADIANCE = vec4(sky_light(n), 1.0); \
	vec3 away = reflect(rd, n); \
	RADIANCE = vec4(rough > 0.7 ? sky_light(away) * PI * 0.55 : mix(g_amb_down * 0.3, sky_seen(away, rough), smoothstep(-0.3, 0.15, away.y)), 1.0); \
	EMISSION = c * wave_glow(v_pos) + wave_glow(v_pos) * 0.12; \
	FOG = haze_at(eye, v_pos, 0.0); \
	v_sun = far_sun(v_pos);
