// Mane, beard, whiskers, tail: every ribbon is one stroke of a dry brush and always shows its broad side.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "dragon.gdshaderinc"

void vertex() {
	v_aux = CUSTOM0;
	float down = v_aux.z, own = v_aux.w * TAU;
	vec3 t = TANGENT, n = NORMAL;
	float broad = v_aux.x * 0.8;
	float side = UV.y * 2.0 - 1.0;
	vec3 p = VERTEX - normalize(cross(t, n)) * side * broad;
	float jaw = COLOR.r * COLOR.r, free = COLOR.g * COLOR.g;
	v_rest = p;
	if (jaw > 0.5) open_jaw(p, n, 1.0);
	float sway = free * UV.x * 0.13;
	p += vec3(sin(u_flow.x - UV.x * 0.62 + own), cos(u_flow.x * 0.83 - UV.x * 0.54 + own * 1.7), 0.35 * sin(u_flow.x * 0.6 + own)) * sway * down;
	p += u_flow.yzw * UV.x * UV.x * 0.035 * free;
	v_flat = hang(p, n, t, p.z);
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_pos);
	vec3 along = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);
	vec3 out_of_rock = normalize((MODEL_MATRIX * vec4(u_rock, 0.0)).xyz);
	v_pos += normalize(cross(along, normalize(mix(to_eye, out_of_rock, v_flat))) + 1e-5) * side * broad * mix(1.0, length(u_up[6].xyz), v_flat);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v_pos, 1.0)).xyz;
	v_n = to_eye;
	v_t = along;
	POSITION = on_rock(PROJECTION_MATRIX, VIEW_MATRIX, v_pos, CAMERA_POSITION_WORLD, v_flat);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(v_pos - eye);
	float down = v_aux.z;
	float across = abs(UV.y * 2.0 - 1.0);
	float own = v_aux.w;
	// bristles part as the stroke runs out
	float hair = texture(g_noise, vec2(UV.y * 0.36 + own * 5.0, UV.x * 0.035 + own * 3.0)).r * 0.6 + texture(g_noise, vec2(UV.y * 1.1 + own * 9.0, UV.x * 0.05)).g * 0.4;
	if (hair < 0.62 * smoothstep(0.25, 1.05, down) * smoothstep(0.03, 0.09, v_aux.x) + 0.42 * pow(max(across, 0.0), 6.0) - 0.02) discard;
	float tone = v_aux.y * (1.0 - 0.32 * down) + 0.35 * (hair - 0.5);
	float along = v_rest.z + 7.5;
	tone = mix(tone * 0.86, pow(clamp(tone, 0.0, 1.0), 0.6), u_ink.z) + exp(-pow(abs((along - u_ink.x) / 2.2), 2.0)) * u_ink.y * 0.5;
	if (u_ghost > 0.5) {
		if (hair < 0.52) discard;
		tone = 0.12;
	}
	if (missing(tone, v_rest, v_pos, UV.y, v_flat)) discard;
	vec3 c = washed(tone, 0.9);
	vec3 n = normalize(mix(v_n, vec3(0.0, 1.0, 0.0), 0.35));
	n = normalize(mix(n, normalize((MODEL_MATRIX * vec4(u_rock, 0.0)).xyz), v_flat));
	DRAGON_LIGHT_UP(c, n, 0.8, 0.9)
	v_trans = 0.5;
	BASK
}
WBW_LIGHT
