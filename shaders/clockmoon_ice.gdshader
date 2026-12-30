// The frozen lake: dark clear ice with white cracks and frozen bubbles under it, wind-swept snow on top, the clock-moon in its face.
shader_type spatial;
render_mode cull_back, world_vertex_coords, depth_draw_always, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/water.gdshaderinc"

uniform vec3 u_moon = vec3(0.0, 0.5, -0.85);   // towards the clock-moon
uniform float u_moonlight = 1.0;
uniform float u_moon_wide = 0.071;             // radius of its dial, as a tangent
uniform float u_time = 715.0;                  // what it shows, as in clockmoon_moon.gdshader
uniform float u_day = 0.0;                     // the sun may shine in it, the light of the night hours has no face of its own
varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

// sheets of ice and the seams between them: x distance to the nearest seam in metres, y a number for the sheet
vec2 sheets(vec2 p, float size, float seed) {
	// the soft levels only: the sharp noise folds the ice over itself, and the cracks fall apart into rings and dots
	vec2 w = textureLod(g_noise, p * 0.021 + seed, 4.5).rg + 0.045 * textureLod(g_noise, p * 0.17 + seed, 4.0).rg;
	vec2 q = p / size + (w - 0.55) * 1.2;
	vec2 id = floor(q), f = fract(q);
	float a = 9.0, b = 9.0;
	float name = 0.0;
	vec2 pa = vec2(0.0), pb = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + hash22(id + g + seed * 17.0) - f;
			float l = dot(r, r);
			if (l < a) { b = a; pb = pa; a = l; pa = r; name = hash12(id + g + seed); }
			else if (l < b) { b = l; pb = r; }
		}
	}
	return vec2(dot(0.5 * (pa + pb), normalize(pb - pa + 1e-5)) * size, name);
}

float hand(vec2 q, float turn, float len, float wide) {
	vec2 a = vec2(sin(turn), cos(turn));
	float along = dot(q, a), side = abs(dot(q, vec2(a.y, -a.x)));
	return max(side - wide * smoothstep(1.05, 0.5, along / len), max(-0.16 - along, along - len));
}
// the face of the clock-moon in plain strokes: how bright it is at q, 1 at its rim
float dial(vec2 q) {
	float l = length(q);
	float hour = atan(q.x, q.y) / (2.0 * PI) * 12.0;
	float off = abs(hour - round(hour)) / 12.0 * 2.0 * PI * l;
	float ink = 0.75 * smoothstep(0.02, -0.02, max(off - 0.036, abs(l - 0.79) - 0.075));
	ink = max(ink, 0.5 * smoothstep(0.02, -0.02, abs(l - 0.965) - 0.014));
	float h = min(hand(q, u_time / 720.0 * 2.0 * PI, 0.50, 0.085), hand(q, u_time / 60.0 * 2.0 * PI, 0.78, 0.062));
	ink = max(ink, 0.95 * smoothstep(0.02, -0.02, h));
	return smoothstep(1.02, 0.98, l) * (1.0 - ink);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rel = v_pos - eye;
	float d = length(rel);
	vec3 rd = rel / d;
	vec2 p = v_pos.xz;
	vec2 slip = rd.xz / max(-rd.y, 0.16) / 1.31;           // how far the view moves sideways for a metre down into the ice
	float px = d * 0.0016;                                 // about a pixel, in metres

	float big = texture(g_noise, p * 0.0061).r;
	float mid = texture(g_noise, p * 0.043).g;
	float fine = texture(g_noise, p * 0.52).r;
	vec3 deep = mix(vec3(0.004, 0.017, 0.030), vec3(0.012, 0.052, 0.068), smoothstep(0.25, 0.8, big * 0.6 + mid * 0.4));

	// cracks are walls of tiny mirrors that go down: draw them again and again, deeper and fainter
	vec2 a = sheets(p, 17.0, 1.0);
	float white = smoothstep(0.09 + px, 0.0, a.x) * (0.55 + 0.6 * mid);
	white += 0.20 * smoothstep(0.75, 0.0, a.x) * smoothstep(0.35, 0.7, mid) ;
	for (int i = 1; i < 4; i++) {
		float z = float(i) * 0.16;
		white += smoothstep(0.05 + px, 0.0, sheets(p + slip * z, 17.0, 1.0).x) * 0.30 / float(i);
	}
	float near = smoothstep(110.0, 40.0, d);
	if (near > 0.0) {
		vec2 b = sheets(p + slip * 0.05, 4.6, 5.0);
		white += smoothstep(0.022 + px, 0.0, b.x) * 0.42 * smoothstep(0.42, 0.62, mid + 0.25 * a.y) * near;
	}
	// breath from the lake bed, caught on its way up
	float bubbles = 0.0;
	if (d < 45.0) {
		for (int i = 0; i < 4; i++) {
			vec2 q = (p + slip * (0.12 + 0.22 * float(i))) * (1.6 + 0.35 * float(i));
			vec2 id = floor(q);
			vec2 r = hash22(id + float(i) * 31.0);
			float size = 0.05 + 0.30 * r.x * r.x;
			float l = length(fract(q) - 0.5 - (r - 0.5) * 0.35);
			float here = step(0.45, r.y) * smoothstep(0.62, 0.72, texture(g_noise, id * 0.031 + 0.2).r);
			bubbles += 0.80 * smoothstep(size, size * 0.80, l) * here / (1.0 + float(i) * 0.7);      // white discs: rings look like rain on water
		}
		bubbles *= smoothstep(45.0, 18.0, d);
	}

	// long drifts laid down by the wind, thicker along the shore
	vec2 wind = vec2(dot(p, vec2(0.92, 0.39)), dot(p, vec2(-0.39, 0.92)));
	float lay = texture(g_noise, wind * vec2(0.0055, 0.021) + 0.13).r * 0.62 + texture(g_noise, wind * vec2(0.021, 0.085)).g * 0.26 + fine * 0.12;
	float edge = land_y(p + normalize(p - vec2(0.0, -40.0)) * 9.0);
	float drift = smoothstep(0.55, 0.66, lay + 0.30 * smoothstep(0.1, 2.0, edge));
	float dust = 0.16 * smoothstep(0.35, 0.60, lay) + 0.05 * fine;
	// and what the wind could not carry off again lies in the cracks
	float caught = smoothstep(0.16 + px, 0.02, a.x + 0.30 * (fine - 0.5)) * smoothstep(0.30, 0.55, mid + 0.2 * (big - 0.5)) * 0.75;

	float lit = far_sun(v_pos);
	vec3 day = g_sun_col * lit * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 body = deep * day * 2.0 + vec3(0.66, 0.78, 0.86) * day / PI * min(white + bubbles * 0.5, 1.2);

	// the polish: slow waves in the surface, scratches near by. Hardly any, or the lake looks thawed
	vec2 sl = (texture(g_noise, p * 0.09).rg - 0.5) * 0.010 + (texture(g_noise, p * 0.9).rg - 0.5) * 0.006 * smoothstep(60.0, 5.0, d);
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	vec3 r = reflect(rd, n);
	r.y = abs(r.y) + 0.002;
	float look = first_look(FRAGCOORD.xy);
	vec4 seen = mirror(VERTEX, normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz), look, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	seen = calm(with_land(seen, v_pos, r, vec3(0.50, 0.56, 0.66), look), FRAGCOORD.xy);      // the lake lies in a bowl of snow: hardly ever open sky
	vec3 refl = seen.rgb;
	if (seen.a < 1.0) {
		vec3 sky = sky_seen(r, 0.18);
		float m = sat(dot(r, u_moon));
		float face = 0.0;
		if (m > 0.985) {
			vec3 mx = normalize(cross(u_moon, vec3(0.0, 1.0, 0.0)));
			face = dial(vec2(dot(r, mx), dot(r, cross(mx, u_moon))) / (m * u_moon_wide));
		}
		sky += vec3(0.95, 0.90, 0.76) * u_moonlight * (0.75 * face + 0.40 * pow(max(m, 0.0), 420.0) * (0.35 + 0.65 * smoothstep(0.9968, 0.9950, m)) + 0.10 * pow(max(m, 0.0), 40.0));
		refl = mix(sky, seen.rgb, seen.a);
	}
	float nv = max(-dot(n, rd), 0.02);
	float F = 0.03 + 0.85 * pow(max(1.0 - nv, 0.0), 4.2);
	vec3 col = mix(body, refl, F);

	vec3 snow = vec3(0.76, 0.81, 0.89);
	float cover = sat(max(max(drift, dust), caught));
	col *= 1.0 - cover;
	col = mix(col, vec3(luma(col)) * vec3(0.62, 0.66, 0.74), hush_at(p) * 0.92) + wave_glow(v_pos) * 0.4;

	ALBEDO = hushed(snow * cover, p);
	EMISSION = col;
	vec2 bank = vec2(dFdx(lay), dFdy(lay));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz - vec3(bank, 0.0) * 1.5 * drift);
	ROUGHNESS = mix(mix(0.9, 0.22, u_day), 0.85, drift);
	SPECULAR = 0.5;
	v_irr = sky_light(vec3(0.0, 1.0, 0.0));
	v_rad = vec3(0.0);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = lit;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
