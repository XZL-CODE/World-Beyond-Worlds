// Silk wound round something that breathes: pale threads, and a light within that swells and fades like slow breath.
// CUSTOM0.y (glow) is how much light comes through, w sets threads apart.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
global uniform float g_lamps;
instance uniform float i_lit : instance_index(1) = 1.0;  // the light within; the great creature may turn it up before it wakes. The snow on it has i_tint at 0
varying vec3 v_pos;
varying vec3 v_n;
varying vec4 v_aux;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_aux = CUSTOM0;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	float strand = texture(g_noise, UV * vec2(0.35, 7.0) + v_aux.w * 3.7).r;
	float fine = texture(g_noise, UV * vec2(1.1, 23.0) + v_aux.w).g;
	vec3 c = COLOR.rgb * COLOR.rgb * (0.66 + 0.34 * strand + 0.20 * (fine - 0.5) * smoothstep(12.0, 3.0, d));
	float rough = 0.55;
	c = snow_on(c, n, n, p, -0.12, rough);
	float breath = 0.72 + 0.28 * sin(TIME * 0.9);
	float facing = sat(-dot(n, rd));
	float through = v_aux.y * i_lit * breath * (0.25 + 0.75 * facing * facing) * mix(0.35, 1.0, g_lamps);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = COLOR.a;
	v_irr = sky_light(n);
	v_rad = sky_light(reflect(rd, n)) * 1.6;
	EMISSION = c * vec3(0.62, 0.80, 1.0) * through * (0.5 + 0.9 * (1.0 - strand)) * 0.55 * (1.0 - hush_at(p.xz)) + wave_glow(p) * (0.12 + c);
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.6;
	BASK
}
WBW_LIGHT
