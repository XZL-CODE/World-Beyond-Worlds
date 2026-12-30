// A ring of light in the air, with glints that wander along it and fly off when someone has passed.
// Tube: UV2 = 0, place round the ring; NORMAL looks out of the tube. Glints: UV2.x = 1, UV = corner, COLOR = random.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_time;
instance uniform vec4 i_ring = vec4(0.0, 0.0, 1.0, 2.4);   // how bright 0..1, burst 0..1, time left 0..1, radius
varying vec2 v_uv;
varying flat float v_kind;
varying float v_round;
varying float v_show;
varying vec3 v_out;
varying vec3 v_at;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	mat3 m = mat3(MODEL_MATRIX);
	v_kind = UV2.x;
	v_round = UV2.y;
	v_uv = UV;
	float a = UV2.y * 6.2832;
	float near = distance(mid, CAMERA_POSITION_WORLD);
	float R = i_ring.w * (1.0 + 0.35 * i_ring.y) * (1.0 + 0.012 * sin(g_time * 1.7 + mid.x));
	if (v_kind < 0.5) {
		vec3 rim = vec3(sin(a), cos(a), 0.0);
		float b = UV.x * 6.2832;                // round the tube. Not from VERTEX: that is already a place in the world here
		vec3 n = rim * cos(b) + vec3(0.0, 0.0, 1.0) * sin(b);
		float thick = max(0.15, near * 0.0065) * (0.75 + 0.35 * i_ring.x);
		VERTEX = mid + m * (rim * R + n * thick);
		v_out = m * n;
		v_show = 1.0;
	} else {
		vec4 r = COLOR;
		a += g_time * (0.25 + 0.5 * r.y) * (r.x < 0.3 ? -1.0 : 1.0);
		vec3 rim = vec3(sin(a), cos(a), 0.0);
		float t = i_ring.y;
		float go = 1.0 - pow(max(1.0 - t, 0.0), 3.0);
		vec3 off = rim * ((r.z - 0.5) * 0.24 + go * (0.3 + 1.9 * r.w)) + vec3(0.0, 0.0, (r.x - 0.5) * 0.24 + (r.z - 0.5) * go * 2.6);
		vec3 at = mid + m * (rim * i_ring.w + off) + vec3(0.0, sin(g_time * 1.3 + r.w * 30.0) * 0.05 + go * (r.y - 0.2) * 1.1 - t * t * 0.7, 0.0);
		float size = (0.05 + 0.06 * r.w * r.w) * (1.0 + 0.9 * sin(t * PI)) * (1.0 + near * 0.02);
		VERTEX = at + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * size;
		v_show = (0.35 + 0.65 * sin(g_time * (2.0 + 3.0 * r.y) + r.z * 40.0)) * mix(0.35 + 0.65 * i_ring.x, 1.0, step(0.001, t));
	}
	v_at = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 see = normalize(CAMERA_POSITION_WORLD - v_at);
	vec3 gold = mix(vec3(0.80, 0.86, 0.95), vec3(1.0, 0.70, 0.30), smoothstep(0.1, 0.8, i_ring.x + i_ring.y));
	float dim = mix(0.42, 1.0, smoothstep(0.05, 0.6, luma(g_amb_up)));   // the eye opens at night
	float a;
	if (v_kind < 0.5) {
		float f = abs(dot(normalize(v_out), see));
		// drawn in one stroke of a brush: thick where it was set down, thin where it was lifted
		float press = 0.5 + 0.5 * cos((v_round - 0.62) * 6.2832);
		float dry = texture(g_noise, vec2(v_round * 3.0, f * 0.35)).r;
		float s = sqrt(max(1.0 - f * f, 0.0));
		float wide = mix(0.10, 0.27, press * press) * mix(0.75, 1.0, i_ring.x);
		float core = smoothstep(wide, wide * 0.55, s) * mix(1.0, smoothstep(0.15, 0.5, dry + press * 0.5), 0.6);
		float soft = pow(max(f, 0.0), 4.0) * mix(0.10, 0.30, i_ring.x);
		// what is lit of it is the time that is left
		float left = smoothstep(i_ring.z + 0.004, i_ring.z - 0.004, v_round);
		float run = pow(max(0.5 + 0.5 * sin(v_round * 12.566 - g_time * 2.2), 0.0), 8.0) * i_ring.x;
		a = max(core * mix(0.34, 0.96, i_ring.x), soft * (1.0 + run)) * mix(0.16, 1.0, left) * (1.0 - smoothstep(0.0, 0.45, i_ring.y));
		ALBEDO = mix(gold, vec3(1.0, 0.93, 0.78), core * (0.45 + 0.5 * run)) * mix(0.8, 1.25, i_ring.x) * dim;
	} else {
		float d = length(v_uv);
		a = (smoothstep(0.42, 0.05, d) + 0.30 * smoothstep(1.0, 0.1, d)) * clamp(v_show, 0.0, 1.0) * (1.0 - smoothstep(0.45, 1.0, i_ring.y));
		ALBEDO = mix(gold, vec3(1.0, 0.96, 0.86), smoothstep(0.5, 0.0, d)) * 1.3 * dim;
	}
	ALPHA = clamp(a, 0.0, 1.0);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_at, 0.0);
	FOG = vec4(air.rgb, air.a * 0.7);
}
