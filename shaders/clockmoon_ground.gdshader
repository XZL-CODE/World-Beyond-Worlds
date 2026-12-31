// The land of Clockmoon Ridge: the shared heightfield, buried in snow. Rock stands out where it is too steep for snow to lie.
// Cover map: r trodden snow, g dry grass, b warm bare ground around the hot springs, a sky seen.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"

global uniform vec3 g_eye;
uniform float u_reach = 56.0;
varying vec3 v_pos;

void vertex() {
	// the same chunks, levels and easing as ground.gdshader
	float side = MODEL_MATRIX[0].x;
	vec2 origin = MODEL_MATRIX[3].xz;
	float skirt = VERTEX.y;
	vec2 at = (VERTEX.xz - origin) / side;
	vec2 g = round(at * UV.x);
	float reach = u_reach * exp2(UV.y);
	float far = distance(g_eye.xz, origin + side * 0.5);
	float morph = smoothstep(reach * 0.70, reach * 0.97, far);
	g -= fract(g * 0.5) * 2.0 * morph;
	vec2 p = origin + g * side / UV.x;
	vec3 n = land_normal(p, 0.0);
	vec3 q = vec3(p.x, land_y(p), p.y);
	// not right before the eye: the camera keeps clear of the ground, not of what is broken out of it
	float crag = smoothstep(0.62, 0.45, n.y) * (1.0 - smoothstep(60.0, 105.0, distance(g_eye, q))) * smoothstep(0.5, 3.0, distance(g_eye, q));
	if (crag > 0.0) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		float c = textureLod(g_rock, q.zy * 0.11, 2.0).g * w.x + textureLod(g_rock, q.xz * 0.11, 2.0).g * w.y + textureLod(g_rock, q.xy * 0.11, 2.0).g * w.z;
		q += n * (c - 0.62) * 1.9 * crag;
	}
	VERTEX = land_skirt(q, n, skirt, at);
	v_pos = mix(q, VERTEX, smoothstep(0.85, 0.6, n.y));
	NORMAL = n;
}

// height of the snow's own small shapes: wind ripples, and feet where people walk
float relief(vec2 p, float trod, float d) {
	float warp = texture(g_noise, p * 0.017).r;
	float wind = texture(g_noise, vec2(dot(p, vec2(0.83, 0.55)) * 0.031, dot(p, vec2(-0.55, 0.83)) * 0.085) + warp * 0.25).g;
	float h = wind * 0.34 * (1.0 - trod);
	if (d < 45.0) {
		float feet = smoothstep(0.42, 0.12, texture(g_noise, p * 0.21).b) + 0.6 * smoothstep(0.35, 0.1, texture(g_noise, p.yx * 0.33 + 0.4).b);
		h -= 0.075 * feet * trod * smoothstep(45.0, 20.0, d);
	}
	return h;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = land_normal(p.xz, d);
	vec4 m = land_mask(p.xz);
	vec3 nn;
	float cav;
	vec3 face = land_face(VERTEX, INV_VIEW_MATRIX);
	vec3 rock = rock_from(p, n, tri_w_on(n, face), d, nn, cav);
	float big = texture(g_noise, p.xz * 0.0113).g;
	float mid = texture(g_noise, p.xz * 0.061).r;
	float fine = texture(g_noise, p.xz * 0.71).g;

	// snow holds on ledges and in the lee of every edge, and slides off what is steeper than about fifty degrees
	float hold = n.y + (normalize(n + nn).y - n.y) * 0.34 + (mid - 0.5) * 0.10 + (cav - 0.55) * 0.10;
	float warm = smoothstep(0.35, 0.62, m.b + (mid - 0.5) * 0.35 + (fine - 0.5) * 0.12);
	float k = smoothstep(0.55, 0.64, hold);
	k = max(k, 0.35 * smoothstep(0.36, 0.54, hold));
	// on a sharp crest the slope already looks over the edge, into the cliff behind: there the drawn triangle says how steep it is.
	// Not near by, where the wall is broken out (see vertex): single triangles of it lie flat, and would hang there like white paper
	float flat_ = n.y;
	float whole = smoothstep(60.0, 105.0, d);
	if (whole > 0.0 && n.y < 0.72 && abs(face.y) > 0.64) {
		float mean = 0.25 * (land_y(p.xz + vec2(1.5, 0.0)) + land_y(p.xz - vec2(1.5, 0.0)) + land_y(p.xz + vec2(0.0, 1.5)) + land_y(p.xz - vec2(0.0, 1.5)));
		flat_ = mix(n.y, max(n.y, abs(face.y) - 0.04), smoothstep(0.10, 0.40, land_y(p.xz) - mean) * whole);
	}
	k = max(k, smoothstep(0.61, 0.66, flat_ + (cav - 0.5) * 0.16 + (mid - 0.5) * 0.08));      // on a mere slope it lies whole: no crumbs of rock in the middle of a snowfield
	k *= smoothstep(0.0, 0.6, g_weather.z) * (1.0 - warm);

	float trod = smoothstep(0.18, 0.72, m.r + (fine - 0.5) * 0.24);
	float e = max(mix(0.45, 0.06, trod), d * 0.006);
	float r0 = relief(p.xz, trod, d);
	vec2 dip = vec2(relief(p.xz + vec2(e, 0.0), trod, d), relief(p.xz + vec2(0.0, e), trod, d)) - r0;
	vec3 sn = normalize(n + vec3(-dip.x, 0.0, -dip.y) / e * smoothstep(160.0, 30.0, d) * 0.8);

	vec3 snow = mix(vec3(0.74, 0.80, 0.90), vec3(0.83, 0.86, 0.91), smoothstep(0.25, 0.75, big));
	snow = mix(snow, vec3(0.55, 0.63, 0.77) * (0.88 + 0.24 * fine), trod * 0.75);
	snow = mix(snow, vec3(0.40, 0.33, 0.22), 0.30 * smoothstep(0.35, 0.7, m.g) * smoothstep(0.5, 0.8, fine) * smoothstep(90.0, 30.0, d));

	vec3 wet = rock * vec3(0.34, 0.36, 0.40);
	vec3 c = mix(mix(rock, wet, warm), snow, k);
	float rough = mix(mix(0.86, 0.28, warm), 0.62, k);
	vec3 s = normalize(mix(normalize(n + nn), sn, k));

	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.3, k);
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = m.a * mix(0.45 + 0.6 * cav, 1.0, k);
	v_irr = sky_light(s);
	v_rad = mix(sky_light(s) * PI * 0.6, sky_seen(reflect(rd, s), 0.4), warm * (1.0 - k));
	float lit = far_sun(p);
	vec3 em = wave_glow(p) * (0.12 + c);
	// light that went into the snow and comes out blue, and crystals that catch it
	em += snow * vec3(0.55, 0.80, 1.15) * g_sun_col * lit * sat(0.35 - dot(s, g_sun_dir) * 0.35) * 0.10 * k;
	if (d < 38.0 && k > 0.3) {
		vec2 cell = floor(p.xz * 26.0);
		vec2 r = hash22(cell);
		vec3 facet = normalize(vec3(r.x - 0.5, 0.55, r.y - 0.5));
		float glint = pow(sat(dot(facet, normalize(g_sun_dir - rd))), 260.0) * step(0.72, hash12(cell + 9.1));
		glint *= smoothstep(0.42, 0.1, length(fract(p.xz * 26.0) - 0.5)) * smoothstep(38.0, 9.0, d);
		em += g_sun_col * glint * lit * k * (1.0 - trod) * 5.0;
	}
	EMISSION = em * (1.0 - 0.9 * hush_at(p.xz));
	FOG = haze_at(eye, p, 0.0);
	// towards the glass the land ends in blown snow, not at a ruler's edge
	FOG.a = mix(FOG.a, 1.0, smoothstep(590.0, 745.0, length(p.xz) + (big - 0.5) * 60.0));
	v_sun = lit;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
