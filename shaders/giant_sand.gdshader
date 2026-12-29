// What stands on the sand out there: like giant.gdshader, but the wind drives that sand about its feet; and a palm leaf has two sides,
// and light falls through it.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/outer.gdshaderinc"
uniform float u_level = -200.0;           // how high that sand lies
instance uniform float i_leaf = 0.0;      // 1 for a palm. It is also seen a little clearer: so thin a trunk was the colour of the sky
varying vec3 v_pos;
varying vec3 v_n;
void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}
void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 v = v_pos - eye, vx = dFdx(v_pos), vy = dFdy(v_pos);
	vec3 n = normalize(v_n);
	float away = max(dot(n, v), 0.0);
	n = i_leaf > 0.5 && away > 0.0 ? -n : normalize(n - v * away / dot(v, v));      // stone turned right round would have a dotted edge
	vec3 c = COLOR.rgb * COLOR.rgb;
	float s = dot(n, g_sun_dir);
	ALBEDO = c * (sky_light(n) + g_sun_col / PI * (max(s, 0.0) * 0.8 + max(-s, 0.0) * 0.35 * i_leaf)) * mix(0.6, 1.0, COLOR.a);
	vec4 air = haze_at(eye, v_pos, 1.0);
	FOG = vec4(air.rgb, 1.0 - pow(max(1.0 - air.a, 1e-4), 0.5 - 0.08 * i_leaf));
	float dust = 0.85 * smoothstep(u_level + 95.0, u_level, v_pos.y);
	if (dust > 0.0) FOG = vec4(mix(FOG.rgb, outer_sand(v, vx, vy, eye, u_level), dust), 1.0 - (1.0 - FOG.a) * (1.0 - dust));
}
