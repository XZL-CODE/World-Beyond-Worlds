// The light in a sign of the sundial once the shadow has found it: an oval of ember round the bronze, laid over the floor.
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, shadows_disabled, world_vertex_coords;
#include "lib/air.gdshaderinc"
instance uniform float i_on = 0.0;
varying vec3 v_pos;

void vertex() { v_pos = VERTEX; }

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, 1.0);
	float r = length(p);
	float n = texture(g_noise, v_pos.xz * 0.35 + TIME * 0.03).r;
	float rim = exp(-pow(abs((r - 0.80) / 0.045), 2.0));
	float bed = smoothstep(0.85, 0.2, r) * (0.55 + 0.6 * n);
	float halo = smoothstep(1.0, 0.8, r) * smoothstep(0.7, 0.85, r) * 0.35;
	float day = 0.35 + 0.65 * luma(sky_light(vec3(0.0, 1.0, 0.0)) + g_sun_col * 0.18);
	ALBEDO = vec3(1.0, 0.50, 0.17) * (rim * 1.5 + bed * 0.55 + halo) * i_on * day * 1.3;
	FOG = vec4(0.0, 0.0, 0.0, haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0).a);
}
