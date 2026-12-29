// The sheet of cloud a painted mote world stands in: knee deep, breathing, thin where it touches rock.
// Drawn on the grid of core/sea.gd round the eye.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque, blend_mix, world_vertex_coords, fog_disabled;
#include "lib/air.gdshaderinc"
global uniform vec3 g_eye;
global uniform float g_time;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float u_level = 1.0;
uniform float u_wide = 140.0;    // metres from the middle to where it ends, behind the wall
varying vec3 v_pos;

float height(vec2 p) {
	float a = textureLod(g_noise, p * 0.011 + g_time * vec2(0.0016, 0.0006), 0.0).r;
	float b = textureLod(g_noise, p * 0.034 - g_time * vec2(0.0012, -0.0020), 0.0).g;
	return (a - 0.5) * 2.6 + (1.0 - abs(2.0 * b - 1.0) - 0.6) * 1.5;
}

void vertex() {
	float r = 0.4 + 280.0 * UV.y * UV.y * (0.2 + 0.8 * UV.y);
	vec2 p = g_eye.xz + vec2(cos(UV.x), sin(UV.x)) * r;
	v_pos = vec3(p.x, g_sky.w + height(p), p.y);
	VERTEX = v_pos;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = v_pos;
	if (length(p.xz) > u_wide) discard;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	float e = 0.8 + d * 0.02;
	vec3 n = normalize(vec3(height(p.xz - vec2(e, 0.0)) - height(p.xz + vec2(e, 0.0)), 2.0 * e, height(p.xz - vec2(0.0, e)) - height(p.xz + vec2(0.0, e))));
	float puff = texture(g_noise, p.xz * 0.045 + g_time * vec2(0.0021, -0.0012)).g * 0.6 + texture(g_noise, p.xz * 0.15 - g_time * 0.0026).r * 0.4;
	float z = texture(u_depth, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float behind = -q.z / q.w + VERTEX.z;
	float soft = smoothstep(0.0, 1.0 + 4.5 * puff, behind);
	float lit = 0.5 + 0.5 * dot(n, normalize(g_sun_dir + vec3(0.0, 0.25, 0.0)));
	float hollow = smoothstep(-1.4, 1.2, p.y - g_sky.w + (puff - 0.5) * 1.8);
	vec3 c = (g_amb_up + g_amb_side) * 0.5 * mix(0.26, 0.58, hollow) + g_sun_col * 0.20 * lit * lit * mix(0.35, 1.0, hollow);
	c += g_sun_col * 0.10 * pow(sat(dot(rd, g_sun_dir)), 4.0);
	c *= (0.88 + 0.24 * puff) * u_level;
	vec4 haze = haze_at(eye, p, 0.0);
	ALBEDO = mix(c, haze.rgb, haze.a * 0.85);
	ALPHA = soft * smoothstep(0.4, 4.0, d);
}
