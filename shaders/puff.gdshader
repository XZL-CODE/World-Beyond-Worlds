// Loose cloud one flies through: soft cards that turn to the eye and thin out when it comes close.
// INSTANCE_CUSTOM: seed, how dense, stretch.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
uniform float u_on = 1.0;
varying vec3 v_mid;
varying flat vec4 v_one;
varying float v_far;

void vertex() {
	v_one = INSTANCE_CUSTOM;
	vec3 c = MODEL_MATRIX[3].xyz + vec3(TIME * 1.4, 0.0, TIME * 0.6);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 to = CAMERA_POSITION_WORLD - c;
	v_far = length(to);
	vec3 f = to / v_far;
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f) + vec3(1e-4, 0.0, 0.0));
	vec3 u = cross(f, r);
	vec2 q = UV * 2.0 - 1.0;
	VERTEX = c + (r * q.x * (1.0 + INSTANCE_CUSTOM.z) + u * q.y) * size;
	v_mid = VERTEX;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 w = UV * vec2(1.0 + v_one.z, 1.0) * 0.34 + v_one.x * vec2(3.1, 7.7);
	float n = textureLod(g_noise, w, 1.0).r * 0.62 + textureLod(g_noise, w * 2.7 + 0.4, 1.0).g * 0.27 + textureLod(g_noise, w * 6.1, 1.0).b * 0.11;
	float r = length(q);
	float body = smoothstep(0.62, 0.02, r + (0.52 - n) * 1.25);
	float a = body * v_one.y * smoothstep(14.0, 70.0, v_far) * smoothstep(1500.0, 700.0, v_far) * u_on;
	// round, lit from the sun's side, with light coming through the thin parts
	vec3 view_n = normalize(vec3(q + (n - 0.5) * 1.1, 0.65));
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(view_n, 0.0)).xyz);
	vec3 rd = normalize(v_mid - CAMERA_POSITION_WORLD);
	float day = sat(dot(wn, g_sun_dir) * 0.6 + 0.45);
	float through = pow(sat(dot(rd, g_sun_dir)), 6.0) * (1.0 - body * 0.8);
	vec3 c = sky_light(wn) * PI * 0.55 + g_sun_col * (day * 0.17 + through * 0.5);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_mid, 0.0);
	c = mix(c, air.rgb, air.a);
	ALBEDO = c * a;
	ALPHA = a;
}
