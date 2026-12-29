// What stands on the sand out there: like giant.gdshader, but its feet are lost in the dust over that land, which one looks down on
// from the Cloud Terrace; and a palm leaf has two sides, and light falls through it.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform vec4 g_rock_mix;
global uniform vec3 g_sea_deep;
instance uniform float i_leaf = 0.0;      // 1 for a palm. It is also seen a little clearer: so thin a trunk was the colour of the sky
varying vec3 v_pos;
varying vec3 v_n;
void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}
void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(v_pos - eye);
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	vec3 c = COLOR.rgb * COLOR.rgb;
	float s = dot(n, g_sun_dir);
	ALBEDO = c * (sky_light(n) + g_sun_col / PI * (max(s, 0.0) * 0.8 + max(-s, 0.0) * 0.35 * i_leaf)) * mix(0.6, 1.0, COLOR.a);
	vec4 air = haze_at(eye, v_pos, 1.0);
	// what sky.gdshader shows under the horizon
	vec3 below = haze_col(rd) * 0.92;
	below = mix(below, below * 0.35 + g_mid * 0.30 + g_sea_deep, g_rock_mix.z * 0.55);
	float dust = smoothstep(20.0, -170.0, v_pos.y);
	FOG = vec4(mix(air.rgb, below, dust), 1.0 - pow(max(1.0 - air.a, 1e-4), 0.5 - 0.08 * i_leaf) * (1.0 - dust));
}
