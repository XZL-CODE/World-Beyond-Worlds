// The stones around the hot springs: always wet, never white.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	vec3 nn;
	float cav;
	vec3 c = rock_surf(p, n, d, nn, cav) * vec3(0.34, 0.37, 0.42);
	n = normalize(n + nn * 0.7);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = 0.30;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = COLOR.a * (0.45 + 0.6 * cav);
	v_irr = sky_light(n);
	v_rad = sky_seen(reflect(rd, n), 0.35);
	EMISSION = wave_glow(p) * (0.12 + c);
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
