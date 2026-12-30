// Wet ink left in the air by mane and tail: ribbons that spread, curl and thin out like ink in water.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "lib/air.gdshaderinc"
const int LONG = 32;
uniform vec4 u_trail[128];       // four ribbons of LONG places each, the youngest first; w: age 0..1
uniform float u_much = 1.0;
varying vec3 v_pos;
varying float v_age;

vec4 place(int ribbon, float k) {
	int i = clamp(int(floor(k)), 0, LONG - 2);
	float w = k - float(i);
	vec4 a = u_trail[ribbon * LONG + max(i - 1, 0)], b = u_trail[ribbon * LONG + i], c = u_trail[ribbon * LONG + i + 1], d = u_trail[ribbon * LONG + min(i + 2, LONG - 1)];
	vec4 p = 0.5 * (2.0 * b + (c - a) * w + (2.0 * a - 5.0 * b + 4.0 * c - d) * w * w + (3.0 * b - a - 3.0 * c + d) * w * w * w);
	float r = float(ribbon) * 1.7;
	p.xyz += vec3(sin(p.y * 0.21 + p.z * 0.17 + r), sin(p.x * 0.19 + p.z * 0.13 + r * 2.0), sin(p.y * 0.16 + p.x * 0.23 + r)) * p.w * 1.5;
	return p;
}

void vertex() {
	int ribbon = clamp(int(VERTEX.z + 0.5), 0, 3);      // Kiln draws it on a corner that belongs to none
	vec4 p = place(ribbon, VERTEX.y);
	vec3 along = place(ribbon, VERTEX.y + 0.2).xyz - place(ribbon, VERTEX.y - 0.2).xyz;
	vec3 side = normalize(cross(along + 1e-4, CAMERA_POSITION_WORLD - p.xyz));
	VERTEX = p.xyz + side * VERTEX.x * (0.16 + 1.5 * p.w);
	v_pos = VERTEX;
	v_age = p.w;
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	vec2 q = vec2(UV.x * 0.32 + floor(UV2.x + 0.5) * 0.37, UV.y * 0.050);
	float thread = texture(g_noise, q).r * 0.6 + texture(g_noise, q * vec2(2.6, 2.1) + 0.3).g * 0.4;
	float a = smoothstep(0.22 + 0.42 * v_age, 0.50 + 0.42 * v_age, thread + 0.16 * (1.0 - across)) * smoothstep(1.0, 0.35, across);
	a *= (1.0 - smoothstep(0.35, 1.0, v_age)) * smoothstep(0.0, 0.05, v_age) * u_much;
	a *= smoothstep(1.5, 7.0, distance(CAMERA_POSITION_WORLD, v_pos));
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 c = mix(vec3(0.010, 0.012, 0.018), vec3(0.075, 0.080, 0.095), v_age) * (0.3 + luma(sky_light(vec3(0.0, 1.0, 0.0))) * PI);
	ALBEDO = mix(c, air.rgb, air.a);
	ALPHA = sat(a * 0.88);
}
