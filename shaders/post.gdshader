// The print: exposure, a soft film curve, split toning, a little paper. Reads the finished 3D picture.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
#ifdef DIRECT_PICTURE
uniform sampler2D u_screen : repeat_disable, filter_linear;
#else
uniform sampler2D u_screen : hint_screen_texture, repeat_disable, filter_linear;
#endif
uniform sampler2D u_noise : repeat_enable, filter_linear_mipmap;
uniform float u_exposure = 1.0;
uniform float u_saturation = 1.0;
uniform vec3 u_shade = vec3(1.0);
uniform vec3 u_tint = vec3(1.0);
uniform float u_paper = 0.0;      // 0 the world, 1 blank paper: how pictures begin and end
uniform vec3 u_paper_col = vec3(0.914, 0.894, 0.847);
uniform float u_pass = 0.0;       // looking through moving glass
uniform float u_faint = 0.0;      // the flame is going out
uniform float u_ink = 0.0;        // brush and wash instead of light
uniform float u_grain = 0.014;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
// The finished 3D picture. What enlarges it also sharpens it, and shoots below nothing where a darker point lies among dazzling ones: such
// points, or one of their three colours, were black in the middle of the sun's glitter. They become what is around them.
vec3 scene(vec2 uv) {
	vec3 c = textureLod(u_screen, uv, 0.0).rgb;
	float low = min(c.r, min(c.g, c.b)), high = max(c.r, max(c.g, c.b));
	if (low < 0.0 || high > 3.0 && low < high * 0.1) {
		vec2 t = 1.0 / vec2(textureSize(u_screen, 0));
		c = max(textureLod(u_screen, uv + vec2(t.x, 0.0), 0.0).rgb, 0.0) + max(textureLod(u_screen, uv - vec2(t.x, 0.0), 0.0).rgb, 0.0);
		c = (c + max(textureLod(u_screen, uv + vec2(0.0, t.y), 0.0).rgb, 0.0) + max(textureLod(u_screen, uv - vec2(0.0, t.y), 0.0).rgb, 0.0)) * 0.25;
	}
	return min(c, vec3(1.0e4));
}
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
vec3 filmic(vec3 x) {
	const float P = 1.0, a = 1.16, m = 0.19, l = 0.36, c = 1.36;
	float l0 = (P - m) * l / a;
	float S0 = m + l0, S1 = m + a * l0;
	float C2 = a * P / (P - S1);
	vec3 w0 = 1.0 - smoothstep(vec3(0.0), vec3(m), x);
	vec3 w2 = step(vec3(m + l0), x);
	vec3 w1 = 1.0 - w0 - w2;
	vec3 T = m * pow(max(max(x, 0.0) / m, vec3(0.0)), vec3(c));
	vec3 L = m + a * (x - m);
	vec3 S = P - (P - S1) * exp(-C2 * (x - S0) / P);
	return T * w0 + L * w1 + S * w2;
}
vec3 grade(vec3 col, float r2) {
	col = max(col * u_exposure * (1.0 - r2 * 0.52), 0.0);
	vec3 per = filmic(col);
	float L = max(col.r, max(col.g, col.b)) + 1e-5;
	vec3 hue = col / L * filmic(vec3(L)).r;
	vec3 c = mix(per, hue, 0.5 / (1.0 + 0.1 * L * L));
	float y = luma(c);
	c = mix(vec3(y), c, u_saturation);
	c *= mix(u_shade, u_tint, smoothstep(0.02, 0.75, y));
	// printed ink is never black: the paper and the air show through
	return max(c * vec3(0.985, 0.975, 0.95) + vec3(0.0075, 0.0095, 0.0125) * (1.0 - y), 0.0);
}
void fragment() {
	vec2 q = SCREEN_UV - 0.5;
	float r2 = dot(q, q);
	float inner = 1.0 - smoothstep(0.25, 0.5, max(abs(q.x), abs(q.y)));
	vec2 uv = SCREEN_UV + q * u_pass * (0.035 * sin(r2 * 22.0 - u_pass * 7.0) + 0.05) * inner;
	vec3 col = scene(uv);
	float ab = 0.0048 * u_pass * r2 * 4.0;
	if (ab > 0.0001) {
		col.r = scene(uv + q * ab).r;
		col.b = scene(uv - q * ab).b;
	}
	vec3 c = grade(col, r2);
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	if (u_ink > 0.001) {
		// light becomes wash on paper: ink gathers on the dark side of every edge, never as a halo on the light one; pigments stay
		vec2 t = SCREEN_PIXEL_SIZE * 1.8;
		vec3 around = scene(uv + vec2(t.x, t.y * 0.4)) + scene(uv + vec2(-t.x, -t.y * 0.4)) + scene(uv + vec2(-t.x * 0.4, t.y)) + scene(uv + vec2(t.x * 0.4, -t.y));
		float l = luma(col), more = luma(around) * 0.25;
		float pool = clamp((more - l) / (more + l * 0.5 + 0.01), 0.0, 1.0);
		float y = luma(c);
		float grain = textureLod(u_noise, px / 230.0, 0.0).r * 0.5 + textureLod(u_noise, px / 61.0, 0.0).g * 0.5 - 0.5;
		float lit = smoothstep(0.0, 0.74, y * (1.0 + grain * 0.13) - pool * 0.10);
		vec3 paper = u_paper_col * u_paper_col;
		vec3 inked = mix(vec3(0.020, 0.023, 0.030), paper, lit);
		inked *= clamp(mix(vec3(1.0), c / (y + 0.02) * luma(paper) / paper, 0.6), 0.7, 1.3);
		float most = max(c.r, max(c.g, c.b));
		float hue = smoothstep(0.22, 0.55, (most - min(c.r, min(c.g, c.b))) / (most + 0.02));
		c = mix(c, mix(inked, c * (1.0 - 0.3 * pool), hue), u_ink);
	}
	float y = luma(c);
	if (u_faint > 0.001) c = mix(c, vec3(y) * vec3(0.55, 0.58, 0.68) * (1.0 - r2 * 1.5), u_faint * smoothstep(0.02, 0.45, r2 + u_faint * 0.35));
	vec3 g = pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
	float n = hash(px + fract(TIME * 7.13) * 311.0) + hash(px * 1.31 + 71.0 + fract(TIME * 5.77) * 173.0) - 1.0;
	g += n * u_grain * (0.55 + 0.45 * (1.0 - y));
	g *= 1.0 + (textureLod(u_noise, px / 900.0, 0.0).g - 0.5) * 0.018;
	if (u_paper > 0.001) {
		float dev = 1.0 - u_paper;
		dev = smoothstep(0.0, 1.0, dev * 1.7 - 0.7 * (1.0 - y) - 0.25 * textureLod(u_noise, SCREEN_UV * 1.3, 0.0).r + 0.25 * dev);
		g = mix(u_paper_col, g, dev);
	}
	// the canvas is linear and the screen applies the exact sRGB curve, so undo exactly that
	g = max(g, 0.0);
	COLOR = vec4(mix(pow(max((g + 0.055) / 1.055, vec3(0.0)), vec3(2.4)), g / 12.92, lessThan(g, vec3(0.04045))), 1.0);
}
