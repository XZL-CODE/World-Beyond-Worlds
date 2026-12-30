// Soft sheets of mist that turn to the eye and drift. They thicken with the low mist of the hour; those at the falls never leave.
// Custom data: width, height, 1 for the falls, a number to tell sheets apart.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
#include "lib/air.gdshaderinc"
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 v_pos;
varying flat vec4 v_own;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 q = VERTEX.xy - MODEL_MATRIX[3].xy;
	v_own = INSTANCE_CUSTOM;
	vec3 to = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + 1e-4);
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), cross(normalize(to), side), 0.5));
	at.x += 9.0 * sin(TIME * 0.021 + v_own.w * 3.0) * (1.0 - v_own.z);
	v_pos = at + side * q.x * v_own.x + up * q.y * v_own.y;
	VERTEX = v_pos;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec2 q = UV * 2.0 - 1.0;
	float falls = v_own.z;
	vec2 drift = mix(vec2(TIME * 0.004, 0.0), vec2(0.0, TIME * 0.055), falls);
	vec2 w = UV * mix(vec2(v_own.x / 260.0, v_own.y / 150.0), vec2(0.5, 0.4), falls) + v_own.w * vec2(0.37, 0.71) + drift;
	float puff = texture(g_noise, w).r * 0.62 + texture(g_noise, w * 2.7 + 0.2 + drift).g * 0.38;
	float shape = smoothstep(1.0, 0.15, length(q * vec2(1.0, 1.0)) + (0.5 - puff) * 0.9);
	float k = mix(smoothstep(0.0018, 0.0095, g_haze.y) * 0.62, 0.55, falls) * shape * smoothstep(0.25, 0.65, puff + 0.12);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(u_depth, SCREEN_UV, 0.0).r, 1.0);
	float behind = -v.z / v.w + VERTEX.z;
	k *= smoothstep(0.0, mix(22.0, 3.5, falls), behind);
	k *= smoothstep(mix(18.0, 2.0, falls), mix(70.0, 9.0, falls), d);
	vec3 c = haze_col(rd);
	c += g_sun_col * far_sun(v_pos) * (0.030 + 0.10 * pow(sat(dot(rd, g_sun_dir)), 6.0));
	c = mix(c, (sky_light(vec3(0.0, 1.0, 0.0)) * PI + g_sun_col * 0.35) * 0.30, falls * 0.6);
	vec4 air = haze_at(eye, v_pos, 0.0);
	ALBEDO = mix(c, air.rgb, air.a);
	ALPHA = sat(k);
}
