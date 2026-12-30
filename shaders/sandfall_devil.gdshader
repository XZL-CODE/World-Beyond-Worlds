// A dust devil: two funnels of blown sand one inside the other, narrow at the foot, swaying more the higher they reach.
// UV: share of the way round, share of the way up. UV2.x: 0 the outer funnel, 1 the inner one.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_time;
uniform vec3 u_sand : source_color = vec3(0.95, 0.84, 0.70);
instance uniform vec4 i_air = vec4(4.0, 50.0, 1.0, 1.0);    // radius, height, how much of it blows 0..1
varying vec3 v_pos;
varying vec2 v_out;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float s = UV.y;
	float a = UV.x * 2.0 * PI;
	float wide = (0.34 + 0.42 * s + 0.75 * s * s) * mix(1.0, 0.52, UV2.x) * (1.0 + 0.09 * sin(s * 13.0 - g_time * 2.0 + UV2.x * 2.0));
	vec2 lean = vec2(sin(g_time * 0.31 + s * 2.6 + foot.x), cos(g_time * 0.23 + s * 3.1)) * s * s * i_air.x * 0.8;
	vec2 out_ = vec2(cos(a), sin(a));
	v_pos = foot + vec3(out_.x * wide * i_air.x + lean.x, s * i_air.y * 1.06, out_.y * wide * i_air.x + lean.y);
	v_out = out_;
	VERTEX = v_pos;
	NORMAL = vec3(out_.x, 0.0, out_.y);
}

void fragment() {
	float s = UV.y;
	// threads of sand wound about it. Whole numbers before UV.x: it must meet itself again
	vec2 q = vec2(UV.x * 2.0 + g_time * mix(0.42, 0.66, UV2.x), s * i_air.y * 0.055 - UV.x - g_time * 0.13);
	float n = texture(g_noise, q).r * 0.58 + texture(g_noise, vec2(q.x * 2.0 + 0.31, q.y * 2.6)).g * 0.42;
	float gust = 0.75 + 0.25 * sin(g_time * 0.7 + s * 5.0);
	float body = smoothstep(0.36 + 0.10 * s, 0.80, n + 0.16 * (1.0 - s) * (1.0 - s));
	float d = distance(CAMERA_POSITION_WORLD, v_pos);
	// gone at its rim. Seen from the skin, not from the middle: close by, the rim would be cut off hard
	vec2 see = CAMERA_POSITION_WORLD.xz - v_pos.xz;
	float face = abs(dot(v_out, see)) / max(length(v_out) * length(see), 0.001);
	ALPHA = body * smoothstep(0.04, 0.85, face) * smoothstep(0.0, 0.025, s) * pow(max(1.0 - s, 0.0), 0.7) * gust * i_air.z * 0.78 * smoothstep(1.5, 22.0, d);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float through = pow(sat(dot(rd, g_sun_dir)), 4.0);
	ALBEDO = u_sand * (sky_light(vec3(0.0, 1.0, 0.0)) + g_sun_col / PI * (0.55 + through * 0.7)) + u_sand * g_glow * 0.10;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
