// Ice that grew as it fell: clear blue in its depth, white where it is thin, with the sky on its skin.
shader_type spatial;
render_mode cull_back, world_vertex_coords;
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
	vec3 c = mix(COLOR.rgb * COLOR.rgb * (0.55 + 0.6 * veins), vec3(0.78, 0.85, 0.90), 0.55 * thin + 0.25 * smoothstep(0.55, 0.85, ribs));
	float rough = 0.18;
	c = snow_on(c, n, normalize(v_n), p, -0.05, rough);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = COLOR.a;
	IRRADIANCE = vec4(sky_light(n), 1.0);
	RADIANCE = vec4(sky_seen(reflect(rd, n), 0.2), 1.0);
	EMISSION = wave_glow(p) * (0.12 + c) + c * (g_amb_up + g_sun_col * 0.5) * 0.5;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.8;
}
WBW_LIGHT
