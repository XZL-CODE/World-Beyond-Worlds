// Mist drawn out behind a wing tip: a thread that widens and curls up as it is left behind.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
const int MANY = 36;
uniform vec3 u_way[36];
uniform float u_since = 0.0;        // how far on the way to the next mark
uniform float u_much = 0.0;
varying vec3 v_pos;
varying float v_age;

void vertex() {
	int i = int(CUSTOM0.x + 0.5);
	float age = clamp((float(i) - 1.0 + u_since) / float(MANY - 2), 0.0, 1.0);
	vec3 at = u_way[i];
	vec3 along = normalize(u_way[max(i - 1, 0)] - u_way[min(i + 1, MANY - 1)] + vec3(1e-3, 0.0, 0.0));
	vec3 aside = normalize(cross(along, vec3(0.0, 1.0, 0.0)));
	float w = TIME * 0.6 - float(i) * 0.42;
	at += (aside * cos(w * 2.1 + at.x * 0.05) + vec3(0.0, 1.0, 0.0) * sin(w * 2.1 + at.z * 0.05)) * age * 0.85;
	vec3 wide = normalize(cross(along, CAMERA_POSITION_WORLD - at) + vec3(0.0, 1e-3, 0.0));
	VERTEX = at + wide * (UV.x - 0.5) * (0.16 + 3.0 * age);
	v_pos = VERTEX;
	v_age = age;
}

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float a = texture(g_noise, vec2(UV.y * 2.6 - TIME * 0.10, UV.x * 0.30 + UV.y * 0.7)).r;
	float b = texture(g_noise, vec2(UV.y * 7.0 - TIME * 0.22, UV.x * 0.9)).g;
	float curl = 0.55 * sin(UV.y * 26.0 + a * 5.0) * v_age;
	float body = exp(-pow(abs((x - curl) / (0.28 + 0.25 * v_age)), 2.0)) * smoothstep(0.24, 0.66, a * 0.7 + b * 0.4) * smoothstep(1.0, 0.7, abs(x));
	float k = body * u_much * smoothstep(0.0, 0.10, v_age) * smoothstep(1.0, 0.35, v_age) * smoothstep(2.0, 9.0, distance(CAMERA_POSITION_WORLD, v_pos));
	k = sat(k * 0.42);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	vec3 lit = vec3(0.80, 0.83, 0.84) * (sky_light(vec3(0.0, 0.8, 0.0)) * 1.1 + g_sun_col * far_sun(v_pos) / PI * 0.5);
	ALBEDO = mix(lit, air.rgb, air.a) * k;
	ALPHA = k;
	PREMUL_ALPHA_FACTOR = 1.0;
}
