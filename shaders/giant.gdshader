// Shapes of the outer world, seen through the glass: mostly air, a little form where the light falls.
shader_type spatial;
render_mode world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_lamps;
instance uniform float i_lamp = 0.0;      // a lamp of that world burning beside the thing: how bright, where its model says so
instance uniform float i_air = 0.5;       // how much of the haze lies before it. With all of it nobody would find the outer world
varying vec3 v_pos;
varying vec3 v_n;
varying float v_lit;
void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_lit = CUSTOM0.y * i_lamp * g_lamps;
}
void fragment() {
	vec3 n = normalize(v_n);
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec3 lit = c * (sky_light(n) + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * 0.8) * mix(0.6, 1.0, COLOR.a);
	lit += c * vec3(1.0, 0.66, 0.36) * v_lit;
	ALBEDO = lit;
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0);
	FOG = vec4(air.rgb, 1.0 - pow(max(1.0 - air.a, 1e-4), i_air));
}
