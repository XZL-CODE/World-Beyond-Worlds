// Shapes of the outer world, seen through the glass: mostly air, a little form where the light falls.
shader_type spatial;
render_mode world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_n;
void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}
void fragment() {
	vec3 n = normalize(v_n);
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec3 lit = c * (sky_light(n) + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * 0.8) * mix(0.6, 1.0, COLOR.a);
	ALBEDO = lit;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0);
}
