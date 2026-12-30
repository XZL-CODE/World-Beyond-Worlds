// The sandstone of the Sandfall. Its layers lie level under the whole land, so a cliff, a boulder and an arch agree.
// Include after air, rock and land.
const vec3 STONE_RED = vec3(0.430, 0.128, 0.062);
const vec3 STONE_DEEP = vec3(0.225, 0.066, 0.046);
const vec3 STONE_OCHRE = vec3(0.560, 0.290, 0.115);
const vec3 STONE_CREAM = vec3(0.680, 0.500, 0.330);

vec3 sandstone_from(vec3 p, vec3 n, vec3 w, float d, out vec3 nn, out float cav) {
	vec3 c = rock_from(p, n, w, d, nn, cav);
	nn *= 0.65;                    // sandstone breaks softer than World 1's granite
	cav = mix(0.62, cav, 0.7);
	float tone = luma(c) / luma(mix(g_rock_cool, g_rock_warm, 0.6));
	float dip = p.y + p.x * 0.012 + 3.4 * texture(g_noise, p.xz * 0.0041).r + 0.55 * texture(g_noise, p.xz * 0.047 + p.y * 0.01).g;
	float thick = texture(g_noise, vec2(dip * 0.0123, 0.37)).g;
	float beds = texture(g_noise, vec2(dip * 0.061, 0.71)).r;
	float fine = texture(g_noise, vec2(dip * 0.29 + p.x * 0.004, 0.13 + p.z * 0.003)).r;
	vec3 s = mix(STONE_DEEP, STONE_RED, smoothstep(0.22, 0.50, thick * 0.6 + beds * 0.4));
	s = mix(s, STONE_OCHRE, smoothstep(0.50, 0.68, beds));
	s = mix(s, STONE_CREAM, smoothstep(0.62, 0.74, thick) * 0.8 + 0.45 * smoothstep(0.70, 0.78, beds));
	s *= 0.80 + 0.40 * fine;
	// dark varnish runs down the walls where rain once ran
	float wall = 1.0 - smoothstep(0.25, 0.6, abs(n.y));
	float run = texture(g_noise, vec2(p.x + p.z, p.x - p.z) * 0.052 + p.y * 0.002).r * 0.6 + texture(g_noise, vec2(p.x + p.z, p.x - p.z) * 0.19).g * 0.4;
	s = mix(s, s * vec3(0.40, 0.36, 0.46), wall * smoothstep(0.52, 0.72, run) * 0.75);
	nn.y -= clamp((texture(g_noise, vec2(dip * 0.29 + 0.03, 0.13)).r - fine) * 3.0, -0.4, 0.4) * wall;
	return s * mix(1.0, tone, 0.50);
}

vec3 sandstone(vec3 p, vec3 n, float d, out vec3 nn, out float cav) { return sandstone_from(p, n, tri_w(n), d, nn, cav); }

// light thrown from wall to wall in narrow places: the deeper, the redder
vec3 wall_light(vec3 c, float open) {
	float shut = smoothstep(0.75, 0.15, open);
	return c * vec3(1.25, 0.80, 0.62) * g_sun_col * sat(g_sun_dir.y * 2.0) * shut * 0.16;
}

// how much of it a face gets that looks towards s: it comes from the wall across, which the sun shines on, and from the sand at its foot
float wall_light_to(vec3 s, float cav) {
	vec3 from = normalize(vec3(-g_sun_dir.x, -0.35, -g_sun_dir.z) + vec3(1e-4, 0.0, 0.0));
	return (0.50 + 0.85 * sat(0.12 + 0.88 * dot(s, from))) * (0.55 + 0.70 * cav);
}

// the same for what stands on the ground there; what rises out of the narrow place gets less of it
vec3 wall_light_on(vec3 c, vec3 p, float land) {
	return wall_light(c, land_mask(p.xz).a) * smoothstep(16.0, 5.0, p.y - land);
}

// blown sand: in the east, under the red rocks, it is redder
vec3 redder(vec3 c, vec2 p) {
	return mix(c, c * vec3(1.02, 0.80, 0.66), smoothstep(120.0, 420.0, p.x + (texture(g_noise, p * 0.0052).g - 0.5) * 260.0) * 0.8);
}
