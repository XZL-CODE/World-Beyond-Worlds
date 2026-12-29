// Leaves, needles, stems and blossom of Inkcloud Heights: strokes of ink, black where the brush was full, grey where the light falls
// on them or the brush ran dry. No two trees are equally dark. Green lies under the ink where colour has been brought.
// Vertex colour as in lib/solid.gdshaderinc; CUSTOM0: how far along the stroke, light let through, sway, phase.
#include "air.gdshaderinc"
#include "rock.gdshaderinc"
#include "inkcloud_brush.gdshaderinc"
#ifdef OPEN
global uniform vec4 g_feet;
global uniform vec3 g_eye;
#include "open.gdshaderinc"
#endif
instance uniform float i_still : instance_index(2) = 0.0; // 1 for what is no larger than a hand: no wind reaches it
varying vec3 v_pos;
varying vec3 v_n;
varying vec4 v_aux;
varying flat float v_full;           // how full the brush was for this tree
varying float v_sun;

vec3 gust(vec3 p, float t) {
	float a = sin(p.x * 0.11 + p.z * 0.07 + t * 1.3) + 0.6 * sin(p.x * 0.27 - p.z * 0.19 + t * 2.1);
	return vec3(a * 0.8 + 0.5, 0.0, a * 0.35 + 0.15);
}

void vertex() {
	v_aux = CUSTOM0;
	vec3 seat = MODEL_MATRIX[3].xyz;
	v_full = 0.74 + 0.26 * smoothstep(0.25, 0.6, hash12(seat.xz));
	vec3 p = VERTEX;
	float h = max(p.y - seat.y, 0.0);
	p += gust(seat, TIME * 0.7) * g_weather.x * (1.0 - i_still) * min(h * h * 0.0011, 0.6);
	float a = TIME * (2.4 + 3.0 * v_aux.w) + v_aux.w * 50.0;
	p += (gust(p, TIME) * 0.035 + vec3(sin(a), cos(a * 1.3), sin(a * 0.8 + 1.0)) * 0.03 * v_aux.x) * v_aux.z * (0.15 + g_weather.x) * (1.0 - i_still);
	VERTEX = p;
	v_pos = p;
	v_n = NORMAL;
}

void fragment() {
	vec3 p = v_pos;
#ifdef OPEN
	if (cut_open(p, v_aux.w, FRAGCOORD.xy)) discard;
#endif
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 n = normalize(v_n);
	vec3 c = COLOR.rgb * COLOR.rgb;
	float bloom = smoothstep(0.22, 0.45, luma(c));
	float lit = smoothstep(-0.1, 0.9, dot(n, g_sun_dir)) * COLOR.a;
	float dab = texture(g_noise, p.xz * 0.23 + p.y * 0.19).r;
	float dark = v_full - 0.42 * lit * smoothstep(0.35, 0.65, dab) - 0.26 * v_aux.x * lit;
	dark *= v_aux.w < 0.001 ? 1.05 : mix(0.72, 1.0, smoothstep(0.0, 0.5, v_aux.w));
	dark = mix(dark, dark * 0.72, smoothstep(40.0, 260.0, d));
	dark = mix(dark, 0.10 + 0.25 * (1.0 - v_aux.x), bloom);
	float edge;
	float colour = pigment_at(p.xz, edge);
	vec3 pigment = mix(vec3(0.16, 0.36, 0.25), vec3(0.09, 0.24, 0.26), dab);
	pigment = mix(pigment, vec3(0.95, 0.62, 0.60), bloom);
	// by moon the crown is a dark wash and only the tips carry silver
	float moon = smoothstep(0.4, 0.9, g_sky.z);
	float tip = smoothstep(0.55, 1.0, v_aux.x) * lit;
	ALBEDO = painted(pigment, colour, moon * 0.62 * dark, mix(dark * mix(1.0, 0.62, colour * (1.0 - bloom)), max(tip, bloom) * 0.8, moon));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	IRRADIANCE = vec4(g_horizon * (1.0 - SHADOW), 1.0);
	RADIANCE = vec4(0.0);
	EMISSION = wave_glow(p) * (0.12 + ALBEDO);
	FOG = ink_haze(eye, p);
	v_sun = far_sun(p);
}
INK_LIGHT
