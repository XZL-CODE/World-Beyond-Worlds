// Snow falling out there, round those who go by outside the hourglass. Every flake is as large as a house and takes its time.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
#include "lib/air.gdshaderinc"
uniform vec3 u_box = vec3(7600.0, 1500.0, 1200.0);        // metres along their way, up, and across
uniform vec4 u_flame = vec4(0.0, 0.0, 0.0, 1.0);          // the lantern that is nearest
uniform vec2 u_lost = vec2(1e6, 2e6);
uniform float u_here = 1.0;
varying vec3 v_col;
varying float v_seen;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float t = TIME * (0.72 + 0.5 * seed.w);
	vec3 q = vec3(fract(seed.x + t * 0.0030), fract(seed.y - t * 0.036), seed.z);
	q.x += 0.004 * sin(t * 0.55 + seed.w * 40.0);
	vec3 p = (MODEL_MATRIX * vec4((q - vec3(0.5, 0.0, 0.5)) * u_box, 1.0)).xyz;
	float size = mix(7.0, 17.0, fract(seed.w * 7.3));
	vec3 to = u_flame.xyz - p;
	float warm = u_flame.w * u_flame.w / (dot(to, to) + u_flame.w * u_flame.w);
	float bright = 0.24 + 0.95 * luma(g_horizon);
	v_col = vec3(0.80, 0.85, 0.92) * (sky_light(vec3(0.0, 1.0, 0.0)) * 1.5 + g_sun_col * 0.12) + vec3(1.0, 0.58, 0.26) * warm * bright;
	float far = distance(p, CAMERA_POSITION_WORLD);
	v_seen = u_here * smoothstep(0.0, 0.22, q.y) * smoothstep(1.0, 0.75, q.y) * smoothstep(0.5, 0.42, abs(q.x - 0.5)) * smoothstep(u_lost.y, u_lost.x, far) * 0.62;
	VERTEX = p + (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (UV.y - 0.5)) * size * 2.0;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = v_col;
	ALPHA = v_seen * smoothstep(1.0, 0.25, r);
}
