// Shapes of the outer world, seen through the glass: mostly air, a little form where the light falls.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/outer.gdshaderinc"
global uniform float g_lamps;
instance uniform float i_lamp = 0.0;      // a lamp of that world burning beside the thing: how bright, where its model says so
instance uniform float i_air = 0.5;       // how much of the haze lies before it. With all of it nobody would find the outer world
instance uniform float i_water = -1e5;    // how high the water stands in which its feet are
instance uniform float i_mirror = 0.0;    // 1: this is its image in that water. -1: it has one, and is itself not seen below the surface
instance uniform vec2 i_lost = vec2(1e6, 2e6);   // metres from the eye at which it begins to be lost in the haze, and where nothing is left of it
varying vec3 v_pos;
varying vec3 v_n;
varying float v_lit;
void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_lit = CUSTOM0.y * i_lamp * g_lamps;
}
void fragment() {
	vec3 v = v_pos - CAMERA_POSITION_WORLD, vx = dFdx(v_pos), vy = dFdy(v_pos);
	vec3 n = normalize(v_n) * (FRONT_FACING || i_mirror > 0.5 ? 1.0 : -1.0);       // the brim of a hat from below, the inside of a sleeve
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec3 lit = c * (sky_light(n) + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * 0.8) * mix(0.6, 1.0, COLOR.a);
	lit += c * vec3(1.0, 0.66, 0.36) * v_lit;
	ALBEDO = lit;
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0);
	FOG = vec4(air.rgb, 1.0 - pow(max(1.0 - air.a, 1e-4), i_air));
	if (i_mirror * (v_pos.y - i_water) > 0.0) discard;
	if (v_pos.y < i_water) {
		vec4 lake = outer_water(v, vx, vy, CAMERA_POSITION_WORLD, i_water);
		float seen = seen_under(i_water - v_pos.y, lake.a);
		if (i_mirror > 0.5) {
			// broken by the hills of that water, and the deeper the paler
			float down = (i_water - CAMERA_POSITION_WORLD.y) / min(v.y, -1e-3);
			vec2 p = (CAMERA_POSITION_WORLD.xz + v.xz * down) / 760.0 + TIME * vec2(0.0016, 0.0009);
			vec2 px = (vx.xz - v.xz * vx.y / min(v.y, -1e-3)) * down / 760.0, py = (vy.xz - v.xz * vy.y / min(v.y, -1e-3)) * down / 760.0;
			float chop = 0.6 * textureGrad(g_noise, p, px, py).r + 0.4 * textureGrad(g_noise, p.yx * 2.7, px.yx * 2.7, py.yx * 2.7).g;
			seen = 0.75 * smoothstep(0.02, 0.30, lake.a) * smoothstep(0.34, 0.58, chop) * exp((v_pos.y - i_water) / 330.0);
		}
		if (seen < 0.015) discard;
		ALBEDO = mix(lake.rgb, mix(lit, FOG.rgb, FOG.a), seen);
		FOG = vec4(0.0);
	}
	float lost = smoothstep(i_lost.x, i_lost.y, length(v));
	if (lost > 0.0) {
		vec3 d = normalize(v);
		vec4 cl = clouds(d);
		vec3 behind = cl.rgb + cl.a * sky_base(d, 0.25);
		if (d.y < 0.0) behind = mix(haze_col(d) * 0.92, outer_water(v, vx, vy, CAMERA_POSITION_WORLD, i_water).rgb, smoothstep(-0.004, -0.03, d.y));
		ALBEDO = mix(mix(ALBEDO, FOG.rgb, FOG.a), behind, lost);
		FOG = vec4(0.0);
	}
}
