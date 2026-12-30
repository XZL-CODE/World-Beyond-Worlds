// The sand in the hourglass: dry, in fine layers, never snowed on, and with some of the desert's own daylight in it.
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
	vec3 n = normalize(v_n);
	float bend = texture(g_noise, p.xz * 0.9).r;
	float layer = texture(g_noise, vec2(0.37, p.y * 2.6 + bend * 0.35)).g;
	float grain = texture(g_noise, (p.xz + p.y * vec2(1.3, 0.7)) * 11.0).b;
	vec3 c = COLOR.rgb * COLOR.rgb * (0.72 + 0.42 * layer) * (0.86 + 0.28 * grain);
	c = mix(c, c * vec3(1.02, 0.80, 0.66), smoothstep(0.52, 0.66, layer) * 0.7);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = COLOR.a;
	v_irr = sky_light(n);
	v_rad = vec3(0.0);
	EMISSION = wave_glow(p) * (0.12 + c) + c * 0.35 * (0.5 + 0.5 * sat(n.y));
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
