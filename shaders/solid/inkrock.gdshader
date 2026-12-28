// The painted rock of Inkcloud Heights, for everything that is not the land itself: floating stones, arches, boulders.
shader_type spatial;
render_mode cull_back, world_vertex_coords;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
#include "../lib/inkcloud_brush.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 n = normalize(v_n);
	vec3 nn;
	float cav;
	vec3 c = COLOR.rgb * COLOR.rgb * ink_rock(v_pos, n, distance(eye, v_pos), COLOR.a, nn, cav);
	vec3 s = normalize(n + nn);
	ALBEDO = on_paper(c, v_pos.xz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = COLOR.a * (0.55 + 0.45 * cav);
	AO_LIGHT_AFFECT = 0.0;
	IRRADIANCE = vec4(sky_light(s), 1.0);
	RADIANCE = vec4(sky_light(s) * PI * 0.55, 1.0);
	EMISSION = wave_glow(v_pos) * (0.12 + c);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = far_sun(v_pos);
	v_trans = 0.0;
}
WBW_LIGHT
