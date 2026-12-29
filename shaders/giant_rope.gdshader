// The net round the first world: ropes as thick as towers, seen from inside through the glass. They are the first riddle of all,
// so one must see at a glance that it is rope: three strands with furrows between them, sunlit hemp, less haze than the giants have.
shader_type spatial;
render_mode world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/outer.gdshaderinc"
const float R = 0.0125;                 // of a rope in the model, see net_giant() in tools/bake/isles_props.py
instance uniform float i_water = -1e5;  // how high the water stands into which the ropes go down
varying vec3 v_pos;
varying vec3 v_n;
void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}
void fragment() {
	vec3 n = normalize(v_n);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float strand = UV.y / R * 3.0;                              // a whole turn for each strand: 0 on its back, PI in the furrow
	float furrow = mix(0.25, 1.0, smoothstep(0.0, 0.55, 0.5 + 0.5 * cos(strand)));
	float yarn = UV.x / R * 2.4 + strand * 1.1;                 // the threads of a strand run across it the other way
	float fine = mix(1.0, 0.975 + 0.175 * sin(yarn), smoothstep(2.4, 0.8, fwidth(yarn)));
	// fibre lets some light through: most at its edge, and where the sun stands behind the rope
	float rim = 1.0 - abs(dot(n, rd));
	float behind = max(dot(rd, g_sun_dir), 0.0);
	float glow = 0.10 + 0.55 * rim * rim * rim * (0.25 + 0.75 * behind * behind * behind);
	vec3 c = COLOR.rgb * COLOR.rgb * vec3(2.64, 2.35, 1.90) * mix(0.5, 1.0, COLOR.a) * fine;
	ALBEDO = c * (sky_light(n) * mix(0.45, 1.0, furrow) + g_sun_col / PI * (max(dot(n, g_sun_dir), 0.0) * furrow + glow));
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0);
	FOG = vec4(air.rgb, 1.0 - pow(max(1.0 - air.a, 1e-4), 0.45));
	vec3 vx = dFdx(v_pos), vy = dFdy(v_pos);
	if (v_pos.y < i_water) {
		vec4 lake = outer_water(v_pos - CAMERA_POSITION_WORLD, vx, vy, CAMERA_POSITION_WORLD, i_water);
		float seen = seen_under(i_water - v_pos.y, lake.a);
		if (seen < 0.015) discard;
		ALBEDO = mix(lake.rgb, mix(ALBEDO, FOG.rgb, FOG.a), seen);
		FOG = vec4(0.0);
	}
}
