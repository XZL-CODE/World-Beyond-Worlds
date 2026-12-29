// Sand running low over the ground in thin snakes. A flat ring around the eye, laid on the land.
// UV: angle, share of the way out.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "sandfall_stone.gdshaderinc"
global uniform vec3 g_eye;
uniform vec3 u_sand : source_color = vec3(0.95, 0.84, 0.70);
uniform vec2 u_wind = vec2(0.970, 0.242);
uniform float u_reach = 85.0;
varying vec3 v_pos;

void vertex() {
	float r = 1.2 + u_reach * UV.y * UV.y;
	vec2 p = g_eye.xz + vec2(cos(UV.x), sin(UV.x)) * r;
	v_pos = vec3(p.x, land_y(p) + 0.10 + r * 0.006, p.y);
	VERTEX = v_pos;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = v_pos.xz;
	float d = distance(p, g_eye.xz);
	vec2 q = vec2(dot(p, u_wind), dot(p, vec2(-u_wind.y, u_wind.x)));
	q.y += 2.4 * (texture(g_noise, q * vec2(0.012, 0.02) - vec2(TIME * 0.02, 0.0)).r - 0.5) * 2.0;
	float speed = 0.55 + 0.7 * g_weather.x;
	float snake = texture(g_noise, vec2(q.x * 0.021 - TIME * 0.17 * speed, q.y * 0.17)).r;
	float fine = texture(g_noise, vec2(q.x * 0.06 - TIME * 0.62 * speed, q.y * 0.61)).g;
	float gust = smoothstep(0.42, 0.66, texture(g_noise, p * 0.0065 - u_wind * TIME * 0.045 * speed).g);
	vec3 n = land_normal(p, d);
	float back = smoothstep(-0.25, 0.10, -dot(n.xz, u_wind));     // it climbs the backs, and leaves the lee in peace
	vec4 m = land_mask(p);
	float sand = smoothstep(0.35, 0.75, m.b);
	float a = smoothstep(0.50, 0.82, snake * 0.62 + fine * 0.38) * gust * back * sand;
	a *= smoothstep(1.5, 6.0, d) * smoothstep(u_reach, u_reach * 0.45, d);
	ALPHA = a * 0.62 * smoothstep(0.08, 0.5, g_weather.x) ;
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float through = pow(sat(dot(rd, g_sun_dir)), 4.0);
	vec3 c = redder(u_sand, p);
	ALBEDO = c * (sky_light(vec3(0.0, 1.0, 0.0)) + g_sun_col / PI * far_sun(v_pos) * (0.35 + 0.65 * g_sun_dir.y + through * 0.8)) + wall_light(c, m.a);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
