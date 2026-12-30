shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
// The paper of the painted world, open on its table in the last one. The land rises from its middle; to both sides the painting goes on flat:
// ranges of pinnacles, one behind another in mist, and the seal that is its sun. UV: metres along and across, from the corner far left.
#include "../lib/scroll.gdshaderinc"
#include "../lib/seal.gdshaderinc"

const vec2 MIDDLE = vec2(0.71, 0.425);
const float LAND = 0.40;
const vec2 SEAL = vec2(-1.42, -0.74);

varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

// how high a range stands at x, 0..1: towers with gaps between them
float range_at(float x, float which) {
	float big = textureLod(g_noise, vec2(x * 0.137 + which * 0.371, which * 0.213 + 0.05), 2.0).r;
	float small = textureLod(g_noise, vec2(x * 0.41 + which * 0.117, which * 0.431 + 0.4), 2.0).g;
	return smoothstep(0.34, 0.66, big) * 0.70 + smoothstep(0.30, 0.70, small) * 0.32;
}

void fragment() {
	vec2 s = (UV - MIDDLE) / LAND;
	vec3 paper = sheet(s);
	vec3 c = paper;
	float side = smoothstep(0.92, 1.30, length(s * vec2(1.0, 0.86)));
	if (side > 0.01) {
		for (int i = 0; i < 4; i++) {
			float k = float(i) / 3.0;
			float foot = mix(-0.42, 1.10, k);
			float below = s.y - (foot - mix(0.38, 0.62, k) * range_at(s.x, float(i) + 1.0));
			float on = smoothstep(0.0, 0.014, below) * side;
			float fade = exp(-max(below, 0.0) * mix(6.0, 4.2, k));
			// what is nearer stands before the mist of what is further
			c = mix(c, paper, on * (0.35 + 0.4 * fade));
			vec3 pigment = mix(AZURITE, MALACHITE, smoothstep(0.04, 0.30, below));
			c *= mix(vec3(1.0), min(pigment * 1.6, vec3(1.0)), on * fade * mix(0.45, 0.9, k));
			vec4 b = texture(u_strokes, vec2(s.x * 1.2 + k * 0.37, below * 1.5 + k * 0.2));
			float line = smoothstep(0.030, 0.006, abs(below - 0.008)) * smoothstep(0.34, 0.5, texture(g_noise, s * 0.9 + k).r);
			c = mix(c, INK, on * max(laid(b.r, sat(0.62 * fade), b.a) * mix(0.35, 0.85, k), line * mix(0.45, 0.9, k)));
		}
	}
	vec2 at = (s - SEAL) / 0.115 * vec2(1.0, -1.0);
	float grit = texture(g_noise, at * 0.31).r * 0.6 + texture(g_noise, at * 1.1).g * 0.4;
	vec2 cut = seal_at(at, grit, max(fwidth(at.x) * 1.2, 0.012));
	c = mix(c, mix(vec3(0.62, 0.045, 0.022) * (0.82 + 0.36 * grit), paper, cut.y), cut.x);
	vec3 n = normalize(v_n);
	if (!FRONT_FACING) n = -n;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	v_irr = sky_light(n);
	v_rad = vec3(0.0);
	EMISSION = c * day(s);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	v_sun = far_sun(v_pos);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
