// Puffs of fine sand that turn to the eye: the cloud where the thread lands.
// UV: the corner, 0..1. UV2: seed, share of the way round.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords, shadows_disabled;
#include "lib/air.gdshaderinc"
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 u_sand : source_color = vec3(0.93, 0.80, 0.64);
uniform vec2 u_wind = vec2(0.970, 0.242);
uniform float u_own = 0.0;
varying vec3 v_pos;
varying vec4 v_puff;   // age, seed, size, lift

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float seed = UV2.x;
	float age = fract(TIME * (0.075 + 0.05 * seed) + seed * 7.13);
	float a = UV2.y * TAU + age * (seed - 0.5);
	float out_ = 0.6 + 13.0 * pow(max(age, 0.0), 0.75) * (0.6 + 0.8 * seed);
	float up = 0.6 + 7.5 * age * (1.0 - 0.72 * age) * (0.4 + fract(seed * 5.7)) - out_ * 0.30;
	vec3 at = foot + vec3(cos(a) * out_, up, sin(a) * out_);
	at.xz += u_wind * age * age * 15.0 * (0.35 + g_weather.x);
	float size = 2.0 + 8.5 * age;
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + 1e-5);
	vec2 q = UV * 2.0 - 1.0;
	v_pos = at + (side * q.x + cross(to, side) * q.y * 0.85) * size;
	v_puff = vec4(age, seed, size, up);
	VERTEX = v_pos;
	NORMAL = to;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float age = v_puff.x;
	float n1 = texture(g_noise, q * 0.16 + v_puff.y * 3.1 + vec2(0.0, -age * 0.25)).r;
	float n2 = texture(g_noise, q * 0.47 + v_puff.y * 9.0 + vec2(age * 0.3, -age * 0.6)).g;
	float body = smoothstep(1.0, 0.1, length(q) + (n1 - 0.5) * 0.7 + (n2 - 0.5) * 0.35);
	body *= smoothstep(1.0, 0.7, max(abs(q.x), abs(q.y)));      // the noise must not carry it as far as the straight edge of its square
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(u_depth, SCREEN_UV, 0.0).r, 1.0);
	float gap = VERTEX.z - v.z / v.w;
	float near = smoothstep(1.5, 7.0, -VERTEX.z);
	ALPHA = body * smoothstep(0.0, 0.10, age) * pow(max(1.0 - age, 0.0), 1.5) * 0.75 * smoothstep(0.0, 1.8, gap) * near;
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 x = normalize(vec3(-rd.z, 0.0, rd.x) + 1e-5);
	vec3 nrm = normalize(-rd * 0.7 - x * q.x + vec3(0.0, 1.0, 0.0) * q.y * 0.9);
	float through = pow(sat(dot(rd, g_sun_dir)), 4.0);
	vec3 light = sky_light(nrm) + g_sun_col / PI * (sat(dot(nrm, g_sun_dir) * 0.55 + 0.45) + through * 0.9);
	ALBEDO = u_sand * light * (0.78 + 0.35 * n1) + u_sand * u_own * 0.4;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
