// The island on the back of Kun: moss, bark, needles, stone and one small light.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "whale.gdshaderinc"

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = TIME * (1.6 + 2.0 * CUSTOM0.w) + CUSTOM0.w * 50.0 + dot(at.xz, vec2(0.05));
	float wind = 0.25 + g_weather.x + u_stroke.y * 0.1;
	VERTEX += (vec3(sin(a), 0.4 * cos(a * 1.3), sin(a * 0.8 + 1.0) + 0.5) * 0.035 * (0.4 + CUSTOM0.x)) * CUSTOM0.z * wind;
	WHALE_VERTEX(0.0, 0.0)
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	float look = floor(v_aux.y * 5.0 + 0.5);
	vec3 q = v_rest;
	float near = smoothstep(40.0, 6.0, d);
	vec4 a = texture(g_noise, q.xz * 0.45 + q.y * 0.2);
	vec4 b = texture(g_noise, q.xz * 1.9 + q.y * 0.7);
	Skin s;
	s.c = COLOR.rgb * COLOR.rgb;
	s.ao = COLOR.a;
	s.trans = 0.0;
	s.glow = vec3(0.0);
	s.rough = 0.9;
	if (look < 0.5) {
		s.c *= (0.52 + 0.55 * a.r + 0.45 * b.r);
		n = normalize(n + (t * (b.r - 0.5) + bt * (b.g - 0.5)) * 0.75 * near + (t * (a.r - 0.5) + bt * (a.g - 0.5)) * 0.35);
		s.trans = 0.12;
	} else if (look < 1.5) {
		float ridge = texture(g_noise, vec2(UV.y * 2.6, UV.x * 0.5)).r;
		s.c *= 0.45 + 0.95 * ridge;
	} else if (look < 2.5) {
		if (!FRONT_FACING) n = mix(n, -n, 0.35);
		s.trans = 0.35;
		s.rough = 0.7;
	} else if (look < 3.5) {
		vec4 k = texture(g_rock, q.xz * 0.5 + q.y * 0.4);
		s.c *= 0.5 + 0.8 * k.r;
		n = normalize(n + (t * (k.b * 2.0 - 1.0) + bt * (k.a * 2.0 - 1.0)) * 0.6);
	} else {
		s.glow = s.c * (0.15 + 3.2 * g_lamps) * (0.92 + 0.08 * sin(TIME * 7.0) * sin(TIME * 4.3));
		s.c *= 0.2;
	}
	float under = smoothstep(0.35, -0.25, v_pos.y - g_sky.w) * g_rock_mix.z;
	float wet = max(max(u_wet, under), g_weather.y * 0.6);
	s.c *= 1.0 - 0.35 * wet;
	s.rough = mix(s.rough, 0.42, wet * 0.7);
	s.ao = s.ao / (1.0 - 0.45 * luma(s.c) * (1.0 - s.ao));
	WHALE_LIGHT_UP(s, n, n)
	BASK
}
WBW_LIGHT
