// The painted rock of Inkcloud Heights, for everything that is not the land itself: floating stones, arches, boulders.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/rock.gdshaderinc"
#include "../lib/inkcloud_brush.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_n;
varying float v_sun;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 n = normalize(v_n);
	Rock r = ink_rock(v_pos, n, distance(eye, v_pos), COLOR.a);
	float edge;
	float colour = pigment_at(v_pos.xz, edge);
	ALBEDO = painted(COLOR.rgb * COLOR.rgb * r.pigment, colour, r.wash + 0.12 * edge, r.strokes);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = wave_glow(v_pos) * (0.12 + ALBEDO * 0.3);
	FOG = ink_haze(eye, v_pos);
	v_sun = far_sun(v_pos);
	EMISSION += g_horizon * (1.0 - SHADOW) * ALBEDO;
}
INK_LIGHT
