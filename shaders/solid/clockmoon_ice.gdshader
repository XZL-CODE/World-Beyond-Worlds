// Ice that grew as it fell: blue in its depth, white where it is thin or full of air. Like snow it has only the light that reaches it.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	float ribs = texture(g_noise, vec2(p.x * 0.21 + p.z * 0.17, p.y * 0.55)).r;
	float veins = texture(g_noise, vec2((p.x + p.z) * 1.1, p.y * 0.16)).g;
	n = normalize(n + vec3(0.0, (ribs - 0.5) * 0.7, 0.0));
	float thin = pow(max(1.0 - abs(dot(n, rd)), 0.0), 1.6);
	vec3 c = mix(COLOR.rgb * COLOR.rgb * (0.55 + 0.6 * veins), vec3(0.74, 0.81, 0.87), 0.50 * thin + 0.40 * smoothstep(0.45, 0.85, ribs * 0.6 + veins * 0.4));
	float rough = 0.30;
	c = snow_on(c, n, normalize(v_n), p, -0.05, rough);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = COLOR.a;
	v_irr = sky_light(n);
	v_rad = sky_seen(reflect(rd, n), 0.3);
	EMISSION = wave_glow(p) * (0.12 + c) + c * g_amb_up * 0.24 * COLOR.a;      // a little of the sky comes through
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.8;
	BASK
}
WBW_LIGHT
