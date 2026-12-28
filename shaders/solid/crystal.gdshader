// Clear crystal with a light in it: hard facets, a soft glow from within, a bright rim. CUSTOM0 as in lib/solid.gdshaderinc:
// wear 1 is clouded salt, glow the light inside, sway, phase.
shader_type spatial;
render_mode cull_back, world_vertex_coords;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
global uniform float g_lamps;
instance uniform vec4 i_tint : source_color = vec4(1.0);
instance uniform float i_lit = 1.0;
varying vec3 v_pos;
varying vec4 v_aux;
varying flat vec3 v_seat;

void vertex() {
	v_aux = CUSTOM0;
	v_seat = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
	float a = TIME * 0.9 + v_seat.x * 0.21 + v_seat.z * 0.13 + v_aux.w * 3.0;
	p.xz += vec2(sin(a), cos(a * 0.8)) * v_aux.z * v_aux.z * (0.03 + 0.22 * g_weather.x);
	VERTEX = p;
	v_pos = p;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 soft = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 n = normalize(cross(dFdy(p), dFdx(p)));
	n *= sign(dot(n, soft) + 1e-4);
	n = normalize(mix(n, soft, smoothstep(12.0, 70.0, d) * 0.7));
	float salt = v_aux.x;
	float own = hash12(floor(v_seat.xz * 3.1) + 0.5);
	vec3 c = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	float nv = sat(-dot(n, rd));
	float rim = pow(1.0 - nv, 3.0);
	// what the eye finds inside: veils and flaws that slide against the facets
	vec3 q = p + refract(rd, n, 0.72) * 0.35;
	float veil = texture(g_noise, q.xz * 0.9 + q.y * 0.7).r * 0.6 + texture(g_noise, q.zy * 1.9 + 0.3).g * 0.4;
	float beat = 0.88 + 0.12 * sin(TIME * (0.35 + 0.3 * own) + own * 40.0 + p.y * 0.5);
	float on = v_aux.y * i_lit * mix(0.40, 1.0, g_lamps) * beat;
	vec3 warm = mix(vec3(1.0, 0.80, 0.55), vec3(0.72, 0.86, 1.0), sat(own * 1.5 - 0.2));
	vec3 inner = c * warm * on * (0.25 + 1.25 * veil * veil) * (0.35 + 0.65 * nv);
	vec3 sky = sky_base(normalize(vec3(0.0, 0.05, 0.0) + abs(reflect(rd, n)) * sign(vec3(reflect(rd, n).x, 1.0, reflect(rd, n).z))), 0.4);
	vec3 body = c * mix(0.30 + 0.35 * veil, 0.9 + 0.2 * veil, salt);
	float hush = hush_at(p.xz);
	ALBEDO = mix(body, vec3(luma(body)) * vec3(0.50, 0.53, 0.60), hush * 0.96);
	ROUGHNESS = mix(0.16, 0.6, salt);
	SPECULAR = 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = COLOR.a;
	IRRADIANCE = vec4(sky_light(n), 1.0);
	RADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	vec3 em = inner * 1.5 + (sky + g_amb_up * 0.12) * (0.06 + 0.94 * rim) * (1.0 - 0.75 * salt);
	EMISSION = em * (1.0 - 0.85 * hush) + wave_glow(p) * (0.12 + body);
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = mix(0.9, 0.35, salt);
}
WBW_LIGHT
