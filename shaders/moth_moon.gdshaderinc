// How the moon moth moves, shared by its coat and its wings. creatures/moth_moon.gd sets all of this once a frame.
// Rest pose: head to -z, wings flat. CUSTOM0 and uv: see tools/bake/moth_moon.py.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
global uniform float g_lamps;
uniform vec4 u_beat = vec4(0.0, 0.10, 0.55, 0.16);  // phase of the stroke, how much later per metre outward, how much later behind, twist
uniform vec4 u_wing = vec4(0.0);                    // fore wings: raised and beating, right, then left
uniform vec4 u_hind = vec4(0.0);                    // hind wings, the same
uniform vec4 u_open = vec4(1.0);                    // unfolded: fore, hind, tails; and how far the wings may sink towards the ground
uniform vec4 u_tail = vec4(0.0);                    // tails: swung aside, trailing in the wind, phase and size of their waves
uniform vec4 u_head = vec4(0.0);                    // turned left, raised; antennae: spread, phase
uniform vec4 u_body = vec4(0.0);                    // hind body curled up, aside; breath; legs 1 standing .. 0 drawn in
uniform float u_glow = 0.0;                         // light of its own
const vec3 FORE = vec3(0.70, 0.34, -0.70);
const vec3 HIND = vec3(0.62, 0.20, 0.40);

varying vec3 v_pos;
varying vec3 v_n;
varying vec4 v_aux;

struct Skin { vec3 c; float rough; float ao; float trans; vec3 glow; };

// what every solid thing in the world shares; behind: light that comes through from the other side
#define MOTH_LIGHT_UP(s, n, behind) \
	float hush = hush_at(v_pos.xz); \
	vec3 c = mix(s.c, vec3(luma(s.c)) * vec3(0.50, 0.53, 0.60), hush * 0.9); \
	ALBEDO = c; ROUGHNESS = s.rough; METALLIC = 0.0; SPECULAR = 0.5; \
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); \
	AO = s.ao; AO_LIGHT_AFFECT = 0.0; \
	IRRADIANCE = vec4(mix(sky_light(n), sky_light(-n), behind), 1.0); \
	vec3 r = reflect(rd, n); \
	RADIANCE = vec4(s.rough > 0.5 ? sky_light(r) * PI * 0.55 : mix(g_amb_down * 0.3, sky_seen(r, s.rough), smoothstep(-0.3, 0.15, r.y)), 1.0); \
	EMISSION = s.glow * (1.0 - hush) + c * wave_glow(v_pos) + wave_glow(v_pos) * 0.08; \
	FOG = haze_at(eye, v_pos, 0.0); \
	v_sun = far_sun(v_pos); \
	v_trans = s.trans;
