shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// A ray of light between two points. The mesh is a strip: x -1..1 across, y 0..1 along; it always turns its flat side to the eye.
#include "res://shaders/lib/air.gdshaderinc"

global uniform float g_time;
instance uniform vec4 i_color = vec4(1.0, 0.78, 0.46, 1.0);
instance uniform vec4 i_beam = vec4(10.0, 0.22, 1.0, 0.0);   // length, half width, strength, how open its far end is

varying vec3 v_at;
varying float v_m;          // metres along it: the strip reaches half its width past both ends, so that they can be round

void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz;
	vec3 dir = normalize(MODEL_MATRIX[1].xyz);
	v_m = mix(-i_beam.y, i_beam.x + i_beam.y, UV.y);
	float along = clamp(v_m / max(i_beam.x, 1e-3), 0.0, 1.0);
	vec3 p = a + dir * v_m;
	vec3 side = normalize(cross(dir, CAMERA_POSITION_WORLD - p) + vec3(1e-5));
	p += side * (UV.x * 2.0 - 1.0) * i_beam.y * (1.0 + i_beam.w * along * 2.0);
	// a little nearer to the eye without moving in the picture: a mirror that stands aslant would cut into the flat strip
	vec3 see = CAMERA_POSITION_WORLD - p;
	VERTEX = p + see * min(i_beam.y * 2.0 / max(length(see), 1e-3), 0.5);
	NORMAL = normalize(CAMERA_POSITION_WORLD - p);
	v_at = VERTEX;
}

void fragment() {
	float past = max(max(-v_m, v_m - i_beam.x), 0.0) / i_beam.y;      // two rays that meet on a mirror close there without a notch
	float x = min(length(vec2(UV.x * 2.0 - 1.0, past)), 1.0);
	float body = pow(max(1.0 - x, 0.0), 2.6) + 0.5 * exp(-x * x * 60.0);
	float m = v_m;
	// dust drifting through it
	float dust = 0.82 + 0.18 * sin(m * 2.3 - g_time * 0.7) * sin(m * 0.9 + g_time * 0.45 + UV.x * 3.0);
	float ends = mix(1.0, 1.0 - UV.y * UV.y, step(0.001, i_beam.w));
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_at, 0.0);
	ALBEDO = i_color.rgb * body * dust * ends * i_beam.z * i_color.a * (1.0 - air.a);
}
