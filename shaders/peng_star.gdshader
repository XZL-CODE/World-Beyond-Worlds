// Water that falls from the great bird and turns into stars on the way down.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;
#include "lib/air.gdshaderinc"
varying flat vec2 v_seed;
varying flat float v_age;
varying float v_veil;

void vertex() {
	v_seed = hash22(vec2(float(INSTANCE_ID) * 1.37, 3.1));
	v_age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	vec3 at = MODEL_MATRIX[3].xyz;
	float far = distance(CAMERA_POSITION_WORLD, at);
	float size = max(length(MODEL_MATRIX[0].xyz) * (0.35 + 0.65 * smoothstep(0.0, 0.25, v_age)), far * 0.0035);
	vec2 q = UV - 0.5;
	// a drop is drawn out by its fall, a star is round
	vec3 along = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, smoothstep(0.0, 0.3, v_age)));
	vec3 side = normalize(cross(along, normalize(CAMERA_POSITION_WORLD - at)) + vec3(1e-4));
	VERTEX = at + (side * q.x + along * q.y * mix(3.5, 1.0, smoothstep(0.0, 0.3, v_age))) * size;
	v_veil = 1.0 - haze_at(CAMERA_POSITION_WORLD, at, 0.0).a;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float ray = exp(-abs(q.x) * 14.0) * exp(-abs(q.y) * 3.0) + exp(-abs(q.y) * 14.0) * exp(-abs(q.x) * 3.0);
	float core = exp(-r * r * 26.0) * 1.6 + exp(-r * 5.0) * 0.16 + ray * 0.35 * smoothstep(0.2, 0.5, v_age) * step(0.6, v_seed.y);
	core *= smoothstep(1.0, 0.7, r);
	float beat = 0.65 + 0.35 * sin(TIME * (1.5 + 3.0 * v_seed.x) + v_seed.y * 30.0);
	vec3 c = mix(vec3(0.50, 0.76, 1.0), vec3(1.0, 0.80, 0.48), step(0.62, v_seed.x) * smoothstep(0.1, 0.4, v_age));
	ALBEDO = c * core * beat * smoothstep(1.0, 0.55, v_age) * smoothstep(0.0, 0.04, v_age) * v_veil * COLOR.a * 1.5;
}
