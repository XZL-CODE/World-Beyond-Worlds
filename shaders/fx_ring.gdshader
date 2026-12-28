// A ring of light running over the ground: found from the finished picture's depth, so it follows land, steps and planks alike.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, depth_test_disabled, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
float bell(float x) { return exp(-x * x); }
global uniform float g_lamps;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
instance uniform vec4 i_color = vec4(1.0, 0.72, 0.36, 1.0);  // colour, strength
instance uniform vec4 i_ring = vec4(5.0, 0.0, 0.0, 0.0);     // full radius, how far it has run 0..1, beat

void fragment() {
	float z = textureLod(u_depth, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	if (p.y < g_sky.w && eye.y > g_sky.w) p = mix(eye, p, (eye.y - g_sky.w) / (eye.y - p.y));   // it runs over water, not under it
	vec3 c = NODE_POSITION_WORLD;
	float k = i_ring.y;
	float r = length(p.xz - c.xz);
	float front = i_ring.x * (1.0 - pow(max(1.0 - k, 0.0), 2.2));
	float ang = atan(p.x - c.x, p.z - c.z);
	float grain = textureLod(g_noise, p.xz * 0.16 + i_ring.z, 0.0).r;
	float strands = textureLod(g_noise, vec2(ang * 0.9 + i_ring.z, r * 0.02), 0.0).g;
	r += (grain - 0.5) * 0.09 * i_ring.x * (0.25 + k * 0.5);
	float wide = (0.06 + i_ring.x * 0.06) * (0.5 + strands);
	float line = bell((r - front) / (r > front ? wide * 0.45 : wide));
	float wake = smoothstep(front * 0.25, front, r) * step(r, front) * (0.5 + 0.5 * strands);
	float g = (line * (0.35 + 0.75 * grain) + wake * mix(0.42, 0.16, smoothstep(6.0, 30.0, i_ring.x))) * pow(max(1.0 - k, 0.0), 1.1) * smoothstep(0.0, 0.08, k);
	g *= 1.0 - smoothstep(0.35, 0.6, abs(p.y - c.y) / (i_ring.x + 1.0));
	vec4 air = haze_at(eye, p, 0.0);
	vec3 col = mix(i_color.rgb, vec3(1.0, 0.92, 0.76), sat(line - 0.55));
	ALBEDO = col * g * i_color.a * mix(0.95, 0.36, g_lamps) * (1.0 - air.a);
	ALPHA = sat(g * i_color.a) * 0.22;
	PREMUL_ALPHA_FACTOR = 1.0;
}
