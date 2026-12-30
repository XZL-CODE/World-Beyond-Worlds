// Where the ground is and what covers it. Shared by the terrain, the grass that grows on it and the water around it.
global uniform sampler2D g_height : repeat_disable, filter_linear_mipmap;
global uniform sampler2D g_mask : repeat_disable, filter_linear_mipmap;  // r worn path, g lushness, b sand or drift, a sky seen
global uniform vec3 g_grass_a;
global uniform vec3 g_grass_b;
global uniform vec3 g_straw;
global uniform vec3 g_path_a;
global uniform vec3 g_path_b;
global uniform vec3 g_sand_a;
global uniform vec3 g_sand_b;
global uniform vec3 g_bed_a;
global uniform vec3 g_bed_b;

float land_y(vec2 p) { return textureLod(g_height, land_uv(p), 0.0).r * g_land.w + g_land.z; }
vec3 land_normal(vec2 p, float d) {
	float cell = g_land.x / (g_land.y - 1.0);
	float e = max(cell, d * 0.0022);
	float lod = log2(e / cell);
	vec2 u = land_uv(p);
	float k = e / g_land.x;
	float x0 = textureLod(g_height, u - vec2(k, 0.0), lod).r, x1 = textureLod(g_height, u + vec2(k, 0.0), lod).r;
	float z0 = textureLod(g_height, u - vec2(0.0, k), lod).r, z1 = textureLod(g_height, u + vec2(0.0, k), lod).r;
	return normalize(vec3((x0 - x1) * g_land.w, 2.0 * e, (z0 - z1) * g_land.w));
}
vec4 land_mask(vec2 p) { return texture(g_mask, p / g_land.x + 0.5); }
// Every square of the land hangs a skirt from its rim, or the sky would show where its neighbour is drawn coarser. drop: its depth, below 0;
// at: 0..1 across the square. On a wall, straight down is along the wall: there it hangs as much deeper as the wall is steep, and it leans
// under the neighbour, so that nobody looks in between the two. What still shows of it there is coloured as the rock it stands in for: v_pos
// goes down with it. On level ground it keeps the colour of the rim.
vec3 land_skirt(vec3 q, vec3 n, float drop, vec2 at) {
	if (drop > -0.1) return q;
	vec2 out_ = step(0.999, at) - step(at, vec2(0.001));
	return q + vec3(0.0, drop / max(n.y, 0.1), 0.0) - vec3(out_.x, 0.0, out_.y) * drop * 0.3 * smoothstep(0.85, 0.6, n.y);
}

// Which way the drawn triangle itself looks: where rock is broken out of a wall, that is another way than the land as a whole.
// v: VERTEX as fragment() has it, back: INV_VIEW_MATRIX
vec3 land_face(vec3 v, mat4 back) { return normalize(mat3(back) * cross(dFdx(v), dFdy(v))); }

// turf colour, the same function for the soil under the blades and the blades themselves
vec3 turf_col(vec2 p, float lush) {
	float big = textureLod(g_noise, p * 0.0113, 0.0).g;
	float mid = textureLod(g_noise, p * 0.061, 0.0).r;
	vec3 c = mix(g_grass_a, g_grass_b, smoothstep(0.2, 0.85, mid * 0.75 + lush * 0.3));
	return mix(c, g_straw, 0.62 * smoothstep(0.50, 0.80, big + (0.5 - lush) * 0.35));
}
