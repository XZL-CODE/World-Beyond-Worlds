// The mark a boat leaves: a V of broken foam that widens and fades. A flat strip; the shader lays it along the places
// the bow has been and lifts it onto the swell. UV.x across -1..1, UV.y which place.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/swell.gdshaderinc"
global uniform float g_time;
global uniform vec4 g_sea;
uniform vec4 u_path[40];             // x, z, seconds old, how fast the boat went 0..1
varying vec2 v_uv;
varying float v_old;
varying float v_fast;
varying float v_along;
varying vec3 v_at;

void vertex() {
	int i = int(UV.y + 0.5);
	vec4 a = u_path[i];
	vec2 way = u_path[max(i - 1, 0)].xy - u_path[min(i + 1, 39)].xy;
	way = length(way) > 1e-3 ? normalize(way) : vec2(0.0, 1.0);
	float wide = 0.10 + 0.85 * (1.0 - exp(-a.z * 4.0)) + a.z * 0.42;
	vec2 p = a.xy + vec2(-way.y, way.x) * UV.x * wide;
	float bed = land_y(p) - g_sky.w;
	float y = g_sky.w + swell(p, g_time).x * mix(0.16, 1.0, smoothstep(-0.2, -5.5, bed)) * g_sea.w;
	v_at = vec3(p.x, y + 0.045 + 0.0035 * distance(CAMERA_POSITION_WORLD, vec3(p.x, y, p.y)), p.y);
	VERTEX = v_at;
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_uv = UV;
	v_old = a.z;
	v_fast = a.w;
	v_along = UV.y;
}

void fragment() {
	vec2 p = v_at.xz;
	float x = abs(v_uv.x);
	float lace = texture(g_noise, p * 0.33 + g_time * 0.012).b;
	float fine = texture(g_noise, p * 1.10 - g_time * 0.02).r;
	float web = lace * 0.62 + fine * 0.42;
	float edge = smoothstep(0.55, 0.88, x) * smoothstep(1.0, 0.90, x);
	float mid = smoothstep(0.62, 0.0, x) * smoothstep(0.35, 0.9, v_old) * 0.75;
	float fade = exp(-v_old * 0.52) * smoothstep(39.0, 30.0, v_along) * smoothstep(0.0, 0.10, v_old);
	float much = (edge + mid) * fade * v_fast;
	float foam = smoothstep(0.78 - 0.62 * much, 0.98 - 0.45 * much, web) * smoothstep(0.02, 0.25, much);
	vec3 light = g_sun_col * far_sun(v_at) * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	ALBEDO = vec3(0.80, 0.83, 0.82) * light / PI;
	ALPHA = foam * 0.78;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_at, 0.0);
}
