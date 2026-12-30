shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
// A world made small: land and sea in one skin. Vertex colour: rgb = square root of the albedo, a = above a half where water is.
// It is lit by the light of the world it lies in, and a little by its own.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
instance uniform float i_glow = 0.0;     // its own daylight, 0..1

varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(v_n);
	vec3 c = COLOR.rgb * COLOR.rgb;
	float water = smoothstep(0.50, 0.53, COLOR.a);
	vec3 rip = textureLod(g_noise, v_pos.xz * 9.0 + TIME * 0.006, 0.0).rgb - 0.5;
	n = normalize(mix(n, vec3(rip.x * 0.10, 1.0, rip.y * 0.10), water));
	float nv = sat(-dot(n, rd));
	float rough = mix(0.9, 0.12, water);
	vec3 r = reflect(rd, n);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	v_irr = sky_light(n);
	v_rad = mix(sky_light(r) * PI * 0.5, sky_seen(r, 0.2), water);
	EMISSION = c * i_glow * (0.35 + 0.65 * sat(n.y));
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	v_sun = 1.0;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
