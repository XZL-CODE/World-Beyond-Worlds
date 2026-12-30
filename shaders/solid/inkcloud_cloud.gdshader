// The small clouds of Inkcloud Heights that bear one: blank paper with a pale wash under the belly, lit as the rocks are.
// They hang between the eye and the seal, and must stay light there as every cloud of the picture does. UV: metres, from above.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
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
	if (!FRONT_FACING) n = -n;
	float below = smoothstep(0.35, -0.85, n.y);
	float wash = ink_wash(0.04 + 0.40 * below + 0.30 * (1.0 - COLOR.a), UV * 3.0 + n.y * 2.0, g_weather.y);
	float edge;
	float colour = pigment_at(v_pos.xz, edge);
	ALBEDO = painted(vec3(0.72, 0.84, 0.88), colour, wash, 0.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = wave_glow(v_pos) * (0.12 + ALBEDO * 0.3);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = far_sun(v_pos);
	EMISSION += g_horizon * (1.0 - SHADOW) * ALBEDO;
}
INK_LIGHT
