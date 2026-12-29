// The flame in the lantern of somebody of the next world: from in here a small sun in the haze.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_lamps;
instance uniform float i_width = 400.0;                  // metres across, halo and all
instance uniform vec2 i_lost = vec2(1e6, 2e6);           // as in giant.gdshader
varying vec3 v_pos;

void vertex() {
	v_pos = MODEL_MATRIX[3].xyz;
	VERTEX = v_pos + (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (UV.y - 0.5)) * i_width + normalize(CAMERA_POSITION_WORLD - v_pos) * i_width * 0.2;
}

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	float rim = 1.0 - smoothstep(0.75, 1.0, r);
	float g = 1.5 * exp(-r * r * 190.0) + 0.24 * exp(-r * r * 24.0) + 0.05 * exp(-r * r * 4.0);
	g *= 0.94 + 0.06 * sin(TIME * 1.7) * sin(TIME * 2.9);
	float through = sqrt(max(1.0 - haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0).a, 0.0)) * (1.0 - smoothstep(i_lost.x, i_lost.y, distance(CAMERA_POSITION_WORLD, v_pos)));
	ALBEDO = mix(vec3(1.0, 0.52, 0.20), vec3(1.0, 0.80, 0.52), exp(-r * r * 60.0)) * g * rim * through * mix(0.55, 1.5, g_lamps);
}
