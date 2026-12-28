// The sea of cloud: a wide sheet that breathes. Where it meets rock it grows thin and climbs a little.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque, blend_mix, world_vertex_coords;
#include "lib/air.gdshaderinc"
#include "lib/inkcloud_swell.gdshaderinc"
global uniform vec3 g_eye;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float u_rim = 598.0;
uniform float u_level = 1.0;       // see hour() in worlds/inkcloud/world.gd
varying vec3 v_pos;

void vertex() {
	// UV: angle, 0..1 outward. Rings lie closer together near the eye
	float r = 3.0 + 1260.0 * UV.y * UV.y * (0.25 + 0.75 * UV.y);
	vec2 p = g_eye.xz + vec2(cos(UV.x), sin(UV.x)) * r;
	v_pos = vec3(p.x, g_sky.w + cloud_height(p), p.y);
	VERTEX = v_pos;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = v_pos;
	if (length(p.xz) > u_rim) discard;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	float e = 5.0 + d * 0.02;
	float h = p.y - g_sky.w;
	vec3 n = normalize(vec3(cloud_height(p.xz - vec2(e, 0.0)) - cloud_height(p.xz + vec2(e, 0.0)), 2.0 * e, cloud_height(p.xz - vec2(0.0, e)) - cloud_height(p.xz + vec2(0.0, e))));
	float puff = texture(g_noise, p.xz * 0.013 + g_time * vec2(0.0011, -0.0006)).g * 0.6 + texture(g_noise, p.xz * 0.041 - g_time * 0.0013).r * 0.4;

	// how much air lies between the sheet and whatever stands behind it
	float z = texture(u_depth, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float behind = -q.z / q.w + VERTEX.z;
	float soft = smoothstep(0.0, 5.0 + 16.0 * puff, behind);

	float lit = 0.5 + 0.5 * dot(n, normalize(g_sun_dir + vec3(0.0, 0.25, 0.0)));
	float hollow = smoothstep(-7.0, 6.0, h + (puff - 0.5) * 6.0);
	vec3 up = (g_amb_up + g_amb_side) * 0.5;
	vec3 c = up * mix(0.20, 0.58, hollow) + g_sun_col * 0.20 * lit * lit * mix(0.35, 1.0, hollow);
	c += g_sun_col * 0.10 * pow(sat(dot(rd, g_sun_dir)), 4.0);
	c *= (0.90 + 0.20 * puff) * u_level;
	vec4 haze = haze_at(eye, p, 0.0);
	ALBEDO = mix(c, haze.rgb, haze.a * 0.85);
	ALPHA = soft * smoothstep(0.5, 7.0, d);
}
