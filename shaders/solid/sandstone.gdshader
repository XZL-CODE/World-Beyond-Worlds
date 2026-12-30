// Boulders, arches and pinnacles of the Sandfall, in the same layers as its cliffs. Vertex colour as in solid.gdshaderinc.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
#include "../lib/wet.gdshaderinc"
#include "../lib/land.gdshaderinc"
#include "../sandfall_stone.gdshaderinc"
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
	vec3 n = normalize(v_n);
	vec3 nn;
	float cav;
	vec3 c = sandstone(p, n, d, nn, cav) * COLOR.rgb * COLOR.rgb;
	vec3 s = normalize(n + nn);
	// blown sand lies on every ledge and against every foot
	float land = land_y(p.xz);
	float grain = texture(g_noise, p.xz * 0.43).g;
	float lies = smoothstep(0.66, 0.90, n.y + (cav - 0.5) * -0.3 + (grain - 0.5) * 0.3) * 0.75;
	lies = max(lies, smoothstep(0.7, 0.0, p.y - land + (grain - 0.5) * 0.8) * smoothstep(-0.3, 0.5, n.y));
	c = mix(c, redder(mix(g_sand_a, g_sand_b, grain), p.xz), lies);
	s = normalize(mix(s, n, lies * 0.7));
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = 0.92;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = COLOR.a * mix(0.45 + 0.6 * cav, 1.0, lies);
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(s);
	v_rad = sky_light(s) * PI * 0.4;
	EMISSION = c * wave_glow(p) + wave_glow(p) * 0.12 + wall_light_on(c, p, land) * COLOR.a;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
