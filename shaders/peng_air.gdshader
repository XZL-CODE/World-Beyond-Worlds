// The air that rolls off the tips of the wings: two long veils laid where the tips have been, curling in on themselves as they age.
// UV.x across -1..1, UV.y which place; the first 40 places are the right wing's.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "lib/air.gdshaderinc"
uniform vec4 u_path[80];          // where a tip was, how hard it pressed on the air
uniform float u_since = 0.0;      // how far the newest stretch has come, 0..1
varying vec3 v_pos;
varying vec3 v_uv;                // across, seconds old, along
varying float v_much;

void vertex() {
	int i = int(UV.y + 0.5), first = i < 40 ? 0 : 40;
	int k = i - first;
	vec4 a = u_path[i];
	vec3 along = u_path[max(i - 1, first)].xyz - u_path[min(i + 1, first + 39)].xyz;
	float fast = length(along);
	along = fast > 0.05 ? along / fast : vec3(0.0, 0.0, 1.0);
	float old = max(float(k) - 1.0 + u_since, 0.0) * 0.12;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - a.xyz);
	vec3 side = normalize(cross(along, to_eye) + vec3(0.0, 1e-4, 0.0));
	vec3 other = cross(side, along);
	float hand = first == 0 ? 1.0 : -1.0;
	float w = 0.25 + 2.6 * (1.0 - exp(-old * 0.9));
	float roll = UV.x * (0.4 + 2.6 * (1.0 - exp(-old * 0.7))) * hand;
	vec3 p = a.xyz + (side * sin(roll) + other * (1.0 - cos(roll)) * hand) * w - vec3(0.0, 0.7 * old, 0.0);
	VERTEX = p;
	v_pos = p;
	v_uv = vec3(UV.x, old, float(k));
	v_much = a.w * smoothstep(0.0, 0.25, old) * smoothstep(4.5, 1.2, old) * smoothstep(0.3, 1.5, fast);
}

void fragment() {
	float n = texture(g_noise, vec2(v_uv.x * 0.22 + v_uv.y * 0.05, dot(v_pos, vec3(0.022, 0.03, 0.025)))).r;
	float m = texture(g_noise, vec2(v_uv.x * 0.9, dot(v_pos, vec3(0.06, 0.05, 0.07)))).g;
	float veil = smoothstep(0.30, 0.75, n * 0.6 + m * 0.4) * (1.0 - v_uv.x * v_uv.x);
	float a = sat(veil * v_much * 0.34) * smoothstep(3.0, 14.0, distance(CAMERA_POSITION_WORLD, v_pos));
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 lit = vec3(0.80, 0.84, 0.86) * (sky_light(vec3(0.0, 1.0, 0.0)) * 1.3 + g_sun_col / PI * (0.4 + 0.8 * pow(sat(dot(rd, g_sun_dir)), 4.0)));
	ALBEDO = mix(lit, air.rgb, air.a) * a;
	ALPHA = a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
