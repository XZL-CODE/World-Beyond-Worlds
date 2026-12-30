// Streams, falls and the pool of Inkcloud Heights: blank paper with thin lines that run with the water. UV: across, metres along; UV2.x: 1 where it falls.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, blend_mix, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/inkcloud_brush.gdshaderinc"
global uniform float g_time;
uniform sampler2D u_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 v_pos;
varying float v_fall;
varying float v_sun;

void vertex() {
	v_pos = VERTEX;
	v_fall = UV2.x;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float run = mix(0.9, 7.5, v_fall);
	float a = texture(g_noise, vec2(UV.x * 0.55, UV.y * mix(0.05, 0.016, v_fall) - g_time * run * 0.016)).r;
	float b = texture(g_noise, vec2(UV.x * 1.9 + 0.3, UV.y * mix(0.13, 0.026, v_fall) - g_time * run * 0.024)).g;
	float z = texture(u_depth, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float behind = -q.z / q.w + VERTEX.z;
	// water is what the brush leaves out: thin lines run with it, and a pale wash where it is deep
	float hair = clamp(fwidth(a), 0.0012, 0.015);
	float line = smoothstep(2.4, 0.7, abs(a - 0.5) / hair) * smoothstep(0.42, 0.56, b);
	float shore = (1.0 - v_fall) * smoothstep(0.5, 0.05, behind);
	float wash = (1.0 - v_fall) * (0.12 + 0.14 * smoothstep(0.50, 0.58, b * 0.5 + a * 0.5)) * (1.0 - shore);
	float edge;
	float colour = pigment_at(v_pos.xz, edge);
	vec3 pigment = mix(vec3(0.10, 0.32, 0.44), vec3(0.62, 0.74, 0.74), max(v_fall, shore));
	float hem = smoothstep(0.0, 0.22, UV.x + (b - 0.5) * 0.2) * smoothstep(0.0, 0.22, 1.0 - UV.x + (a - 0.5) * 0.2);
	ALBEDO = painted(pigment, colour, wash, line * mix(0.45, 0.30, v_fall));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	FOG = ink_haze(eye, v_pos);
	ALPHA = mix(1.0, hem * smoothstep(-4.0, 26.0, v_pos.y - g_sky.w), v_fall);
	v_sun = far_sun(v_pos);
	EMISSION += g_horizon * (1.0 - SHADOW * 0.5) * ALBEDO;
}
INK_LIGHT
