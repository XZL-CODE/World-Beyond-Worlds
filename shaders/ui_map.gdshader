// The land as a woodblock map: washes by height, three tones of shade, contour lines, and water lines that follow the shore.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D u_height : repeat_disable, filter_linear_mipmap;
uniform sampler2D u_mask : repeat_disable, filter_linear_mipmap;
uniform sampler2D u_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 u_land = vec4(1536.0, 2049.0, -80.0, 160.0);   // span, samples, lowest, range
uniform float u_reach = 640.0;                                 // metres from the middle to the edge of the map
uniform float u_pixels = 860.0;                                // size of the map
uniform float u_water = 1.0;
uniform vec2 u_middle = vec2(0.0);                             // what lies in the middle of the map, in metres
uniform float u_turn = 0.0;                                    // how far the land is turned
uniform float u_loose = 0.0;                                   // 1: it lies over the picture and not on a page
uniform vec3 u_paper : source_color = vec3(0.914, 0.894, 0.847);
uniform vec3 u_ink : source_color = vec3(0.137, 0.149, 0.169);
uniform vec3 u_low : source_color = vec3(0.70, 0.72, 0.56);
uniform vec3 u_high : source_color = vec3(0.70, 0.64, 0.54);
uniform vec3 u_sea : source_color = vec3(0.45, 0.60, 0.65);

vec2 land_uv(vec2 uv) {
	vec2 d = (uv - 0.5) * 2.0 * u_reach;
	float c = cos(u_turn);
	float s = sin(u_turn);
	return (vec2(d.x * c + d.y * s, d.y * c - d.x * s) + u_middle) / u_land.x + 0.5;
}
float metres(vec2 uv, float lod) { return u_land.z + textureLod(u_height, land_uv(uv), lod).r * u_land.w; }

// distance in screen points to the nearest level of f
float line(float f, float grad) { return abs(f) / max(grad, 1e-4); }

void fragment() {
	vec2 q = (UV - 0.5) * u_pixels;
	float r = length(q) / (u_pixels * 0.5);
	float wob = texture(u_noise, q / 330.0).r - 0.5;
	// the leaf of noise lies nine times across the map: a slower one pushes it about, or one sees the same stamp again and again
	vec2 push = vec2(texture(u_noise, q / 710.0 + 0.2).r, texture(u_noise, q / 710.0 + 0.7).r) - 0.5;
	float grain = texture(u_noise, mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * (q + push * 260.0) / 118.0).g;
	float wood = texture(u_noise, vec2(q.x / 1300.0, q.y / 34.0) + 0.3).r;
	vec2 e = vec2(1.0 / u_pixels, 0.0);
	vec2 uv = UV + (vec2(texture(u_noise, q / 70.0).r, texture(u_noise, q / 70.0 + 0.5).g) - 0.5) * 2.2 / u_pixels;

	float h = metres(uv, 0.7);
	vec2 g = vec2(metres(uv + e.xy, 0.7) - metres(uv - e.xy, 0.7), metres(uv + e.yx, 0.7) - metres(uv - e.yx, 0.7)) * 0.5;
	float gl = length(g);
	float land = u_water > 0.5 ? smoothstep(-0.6, 0.6, h / max(gl, 0.05)) : 1.0;

	// the land
	float up = clamp(h / 95.0, 0.0, 1.0);
	float per = 2.0 * u_reach / u_pixels;
	float lit = dot(normalize(vec3(-g.x, 1.35 * per, -g.y)), normalize(vec3(-0.6, 0.72, -0.62)));
	float shade = smoothstep(0.62, 0.50, lit + wob * 0.10) * 0.5 + smoothstep(0.36, 0.22, lit + wob * 0.12) * 0.5;
	vec4 mask = texture(u_mask, land_uv(uv));
	vec3 ground = mix(u_low, u_high, smoothstep(0.10, 0.45, up + wob * 0.16));
	ground = mix(ground, u_paper, smoothstep(0.35, 1.1, mask.b) * 0.75);
	ground *= 1.0 - shade * vec3(0.46, 0.42, 0.34);
	float path = smoothstep(0.30, 0.52, mask.r);
	ground = mix(ground, u_paper * 1.02, path * 0.85);
	float step_line = line(abs(fract(h / 8.0 - 0.5) - 0.5), gl / 8.0);
	float fifth = line(abs(fract(h / 40.0 - 0.5) - 0.5), gl / 40.0);
	float ink_land = max((1.0 - smoothstep(0.35, 1.25, step_line)) * 0.30, (1.0 - smoothstep(0.5, 1.5, fifth)) * 0.5) * step(2.0, h) * (1.0 - path) * smoothstep(1.4, 0.7, gl);

	// the water: lines that echo the shore, thinning out, over a wash that is darkest at the coast
	float hs = metres(uv, 5.0);
	vec2 gs = vec2(metres(uv + e.xy * 3.0, 5.0) - metres(uv - e.xy * 3.0, 5.0), metres(uv + e.yx * 3.0, 5.0) - metres(uv - e.yx * 3.0, 5.0)) / 6.0;
	float away = clamp(-hs / 26.0, 0.0, 1.0);
	float waves = 0.0;
	float levels[5] = {2.4, 5.4, 9.4, 14.4, 20.0};
	for (int i = 0; i < 5; i++) {
		waves = max(waves, (1.0 - smoothstep(0.3, 1.2, line(hs + levels[i], length(gs)))) * (0.55 - 0.095 * float(i)));
	}
	waves *= smoothstep(0.24, 0.42, grain + 0.12) * smoothstep(0.004, 0.03, length(gs));
	vec3 water = mix(u_sea, mix(u_sea, u_paper, 0.62), smoothstep(0.0, 0.85, away + wob * 0.10));
	// bokashi: the printer wipes the block darker towards the top
	water = mix(water, u_sea * 0.78, smoothstep(0.42, 0.02, UV.y + wob * 0.05) * 0.55);
	water = mix(water, u_ink, waves * 0.8);

	vec3 c = mix(water, mix(ground, u_ink, ink_land), land);
	if (u_water > 0.5) {
		float shore = line(h, gl);
		c = mix(c, u_ink, (1.0 - smoothstep(0.7, 1.9, shore)) * 0.85);
	}
	// how the wood printed
	c = mix(c, u_paper, (0.10 * smoothstep(0.45, 0.75, wood) + 0.16 * smoothstep(0.58, 0.8, grain)) );

	// the glass: a double ring
	float edge = (r - 0.965) * u_pixels * 0.5;
	c = mix(c, u_ink, (1.0 - smoothstep(0.8, 1.9, abs(edge))) * 0.9);
	c = mix(c, u_ink, (1.0 - smoothstep(0.2, 1.0, abs(edge + 7.0))) * 0.55);
	c = mix(c, u_paper, (1.0 - smoothstep(0.0, 1.0, abs(edge + 3.5) - 2.0)) * u_loose);
	COLOR = vec4(c, (1.0 - smoothstep(0.0, 1.4, edge - 1.2)) * COLOR.a);
}
