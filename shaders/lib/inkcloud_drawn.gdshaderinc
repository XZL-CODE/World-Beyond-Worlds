// Things drawn with a brush in Inkcloud Heights. A file sets SHEET (paper with a light behind it) or nothing: then the material says in
// u_kind whether it is ink and wash or cinnabar, the one pigment that needs no waking (core/mats.gd).
// CUSTOM0 of ink: how dry the brush was, how wet the ink still is, sway, phase. Of the others: wear, glow, sway, phase.
// uv.x runs the way the brush was pulled.
#include "air.gdshaderinc"
#include "light.gdshaderinc"
global uniform float g_lamps;        // evening lights, 0..1
instance uniform vec4 i_tint : source_color = vec4(1.0);
instance uniform float i_lit = 1.0;  // for lamps that must first be kindled
#ifndef SHEET
uniform int u_kind = 0;              // 0 ink and wash, 1 cinnabar
#endif

varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying vec4 v_aux;
varying flat vec3 v_seat;

void vertex() {
	v_aux = CUSTOM0;
	v_seat = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
	float w = TIME * 2.2 + v_aux.w * 40.0 - p.y * 1.6;
	p += (vec3(sin(p.x * 0.3 + w * 0.6) * 0.16 + 0.06, 0.0, sin(p.z * 0.4 + w * 0.5) * 0.08) + NORMAL * sin(w) * 0.05) * v_aux.z * (0.2 + 1.3 * g_weather.x);
	VERTEX = p;
	v_pos = p;
	v_n = NORMAL;
	v_t = TANGENT;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	if (!FRONT_FACING) n = -n;
	vec3 c = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	float ao = COLOR.a;
	vec2 uv = UV + v_aux.w * vec2(3.7, 1.9);
	float hush = hush_at(p.xz);
	float pool = texture(g_noise, uv * vec2(0.13, 0.31)).r;
	float rough = 0.88;
	float trans = 0.0;
	vec3 glow = vec3(0.0);

#ifdef SHEET
	float fibre = texture(g_noise, uv * vec2(1.3, 5.0)).r;
	c *= 0.84 + 0.28 * fibre;
	trans = 0.6;
	float flame = 0.92 + 0.08 * sin(TIME * 7.0 + v_seat.x * 3.0) * sin(TIME * 4.3 + v_seat.z);
	glow = c * vec3(2.9, 1.55, 0.66) * v_aux.y * i_lit * (0.6 + 0.6 * fibre) * flame * mix(0.12, 1.0, g_lamps);
	c = mix(c, vec3(luma(c)) * 0.86, hush * 0.8);
#else
	if (u_kind == 0) {
		// every hair of the brush leaves its own line; where the brush was dry the paper shows between them
		float hair = texture(g_noise, vec2(uv.x * 0.10, uv.y * 2.3)).r * 0.55 + texture(g_noise, vec2(uv.x * 0.27, uv.y * 6.1)).g * 0.45;
		float dry = smoothstep(0.03, 0.12, hair - (0.72 - 0.34 * v_aux.x)) * smoothstep(0.02, 0.15, v_aux.x);
		float dark = 1.0 - smoothstep(0.10, 0.45, luma(c));
		c = mix(c * (1.0 + (pool - 0.5) * mix(0.16, 0.9, dark)), vec3(0.50, 0.485, 0.44), dry * 0.62 * dark);
		c *= 1.0 - (1.0 - dark) * dry * 0.35;
		float wet = v_aux.y * (1.0 - dry);
		rough = mix(0.9, 0.16, wet);
		c *= 1.0 - 0.35 * wet;
		c = mix(c, luma(c) * vec3(0.98, 1.0, 1.06) * mix(0.52, 0.82, smoothstep(0.25, 0.6, luma(c))), hush * 0.96);
	} else {
		c *= 0.86 + 0.28 * pool;
		rough = mix(0.34, 0.9, v_aux.x);
	}
#endif

	ao = ao / (1.0 - 0.55 * luma(c) * (1.0 - ao));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(n);
	vec3 r = reflect(rd, n);
	v_rad = rough > 0.7 ? sky_light(r) * PI * 0.55 : mix(g_amb_down * 0.3, sky_seen(r, rough), smoothstep(-0.3, 0.15, r.y));
	EMISSION = glow + c * wave_glow(p) + wave_glow(p) * 0.12;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = trans;
	BASK
}
WBW_LIGHT
