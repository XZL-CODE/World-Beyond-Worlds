// Everything built or grown. Many kinds share one program and the material says which of them it is (core/mats.gd), because on a first
// start every lit program is compiled while somebody waits, and nearly all of it is the light, which is the same for all. A file sets
//   LEAVES   leaves alone            SHEETS   cloth and paper: thin, seen from both sides            nothing   all the rest
//   MANY     only what grows, for copies by the thousand: no values of their own per copy, of which there is only room for a few thousand
// Vertex colour: rgb = square root of the albedo, a = how open the place is. CUSTOM0: wear, glow, sway, phase (see tools/bake/kit.py).
#ifdef MANY
#define instance
#endif
#include "air.gdshaderinc"
#include "light.gdshaderinc"
#include "rock.gdshaderinc"
#include "wet.gdshaderinc"
global uniform sampler2D g_wood : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float g_lamps;        // evening lights, 0..1
instance uniform vec4 i_tint : source_color = vec4(1.0);
instance uniform float i_lit = 1.0;  // for lamps that must first be kindled
instance uniform float i_still = 0.0; // 1 for what stands in a glass: no wind blows there, and no snow falls but its own
#ifndef SHEETS
instance uniform float i_low = 0.0;  // 1 for plants one walks through
global uniform vec4 g_feet;          // where the traveller stands
global uniform vec3 g_eye;           // where the picture is taken from
#endif
#ifdef OPEN
#include "open.gdshaderinc"
#endif
#ifndef LEAVES
uniform int u_kind = 0;              // one of these numbers, see core/mats.gd
#ifdef MANY
#include "land.gdshaderinc"
#endif
#endif
const int WOOD = 0;
const int STONE = 1;
const int ROCK = 2;
const int PLASTER = 3;
const int TILE = 4;
const int METAL = 5;
const int ROPE = 6;
const int PAINT = 7;
const int GLOW = 8;
const int BARK = 9;
const int CLOTH = 10;
const int PAPER = 11;
const int GROUNDED = 12;             // rock that is set against the land
const int SNOW = 13;                 // heaped snow on boughs, caps and sills

varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying vec4 v_aux;
varying flat vec3 v_seat;            // where the thing stands, to set copies apart

vec3 gust(vec3 p, float t) {
	float a = sin(p.x * 0.11 + p.z * 0.07 + t * 1.3) + 0.6 * sin(p.x * 0.27 - p.z * 0.19 + t * 2.1);
	return vec3(a * 0.8 + 0.5, 0.0, a * 0.35 + 0.15);
}

void vertex() {
	v_aux = CUSTOM0;
	v_seat = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
#ifndef SHEETS
#ifndef LEAVES
	if (u_kind == BARK)
#endif
	{
		// the whole tree leans with the wind, then every leaf trembles on its own
		float h = max(p.y - v_seat.y, 0.0);
		vec3 g = gust(v_seat, TIME * 0.7);
		p += g * g_weather.x * (1.0 - i_still) * min(h * h * 0.0011, 0.6);
		if (i_low > 0.5) {
			// it parts round the traveller's legs, and bows when it stands between the eye and the traveller
			vec2 off = v_seat.xz - g_feet.xz;
			float press = smoothstep(1.5, 0.2, length(off)) * smoothstep(2.5, 1.0, abs(v_seat.y - g_feet.y));
			p.xz += normalize(off + 1e-3) * press * h * 0.55;
			vec2 to = g_feet.xz - g_eye.xz;
			vec2 at = v_seat.xz - g_eye.xz;
			float k = dot(at, to) / max(dot(to, to), 0.01);
			float bow = smoothstep(1.7, 0.8, length(at - to * clamp(k, 0.0, 1.0))) * smoothstep(1.02, 0.8, k) * smoothstep(12.0, 9.0, length(to));
			p.y -= h * 0.86 * max(bow, press * 0.3);
		}
#ifdef LEAVES
		float a = TIME * (2.4 + 3.0 * v_aux.w) + v_aux.w * 50.0;
		p += (gust(p, TIME) * 0.035 + vec3(sin(a), cos(a * 1.3), sin(a * 0.8 + 1.0)) * 0.03 * v_aux.x) * v_aux.z * (0.15 + g_weather.x) * (1.0 - i_still);
#endif
	}
#endif
#ifdef SHEETS
	if (u_kind == CLOTH) {
		float w = TIME * 2.6 + v_aux.w * 40.0 - p.y * 1.6;
		p += (gust(p, TIME * 1.4) * 0.16 + NORMAL * sin(w) * 0.05) * v_aux.z * (0.2 + 1.3 * g_weather.x) * (1.0 - i_still);
	}
#endif
	VERTEX = p;
	v_pos = p;
	v_n = NORMAL;
	v_t = TANGENT;
}

float saw(float x) { return x - floor(x); }

void fragment() {
	vec3 p = v_pos;
#ifdef OPEN
	if (cut_open(p, v_aux.w, FRAGCOORD.xy)) discard;
#endif
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
#ifdef SHEETS
	if (!FRONT_FACING) n = -n;
#endif
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	vec3 face = n;
	vec3 c = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	float ao = COLOR.a;
	float wear = v_aux.x;
	float rough = 0.85;
	float metal = 0.0;
	float trans = 0.0;
	vec3 glow = vec3(0.0);
	vec2 uv = UV + v_aux.w * vec2(3.7, 1.9);
	float grime = texture(g_noise, vec2(uv.x * 0.23, uv.y * 0.05)).r;
	float dry = 1.0;

#if defined(LEAVES)
	trans = v_aux.y;
	rough = 0.66;
	dry = 0.0;
	float sn = g_weather.z * (1.0 - i_still) * smoothstep(0.30, 0.9, wear + (v_aux.w - 0.5) * 0.4 + n.y * 0.25) * 0.85;
	c = mix(c, vec3(0.80, 0.84, 0.90), sn);
#elif defined(SHEETS)
	if (u_kind == CLOTH) {
		float weave = texture(g_noise, uv * vec2(9.0, 9.0)).r;
		c *= 0.82 + 0.3 * weave * smoothstep(12.0, 3.0, d) + 0.12 * grime;
		trans = 0.55;
		rough = 0.92;
	} else {
		// oiled paper over ribs, a small flame inside
		float fibre = texture(g_noise, uv * vec2(1.3, 5.0)).r;
		c *= 0.8 + 0.35 * fibre;
		trans = 0.6;
		float on = v_aux.y * i_lit;
		glow = c * vec3(3.0, 1.45, 0.52) * on * (0.55 + 0.6 * fibre) * (0.92 + 0.08 * sin(TIME * 7.0 + v_seat.x * 3.0) * sin(TIME * 4.3 + v_seat.z)) * mix(0.35, 1.0, g_lamps);
		rough = 0.8;
	}
#else
	if (u_kind == ROCK || u_kind == GROUNDED) {
		vec3 nn;
		float cav;
		c *= rock_surf(p, n, d, nn, cav);
		n = normalize(n + nn);
		ao *= 0.45 + 0.6 * cav;
#ifdef MANY
		if (u_kind == GROUNDED) ao *= land_mask(p.xz).a;             // what is set against a wall sees as little of the sky as the wall
#endif
		rough = 0.84;
	} else if (u_kind == BARK) {
		float ridge = texture(g_noise, vec2(uv.y * 1.3, uv.x * 0.30)).r;
		float crack = texture(g_noise, vec2(uv.y * 3.4 + ridge * 0.3, uv.x * 0.62)).b;
		c *= 0.42 + 0.75 * ridge * (0.5 + 0.8 * crack);
		n = normalize(n + (bt * (ridge - 0.5) * 1.1 + t * (crack - 0.5) * 0.3) * smoothstep(30.0, 6.0, d));
		rough = 0.92;
		float moss = smoothstep(0.55, 0.75, texture(g_noise, p.xz * 0.4 + p.y * 0.2).g);
		c = mix(c, vec3(0.075, 0.088, 0.042), 0.45 * moss * sat(n.y * 0.5 + 0.6) * g_rock_mix.y);
		ao *= 0.8;
	}
#ifndef MANY
	else if (u_kind == WOOD) {
		vec4 w = texture(g_wood, uv * vec2(0.625, 2.5));
		c *= 0.45 + w.r * 0.95;
		rough = clamp(0.62 + 0.4 * w.g, 0.2, 1.0);
		n = normalize(n - (t * (w.b * 2.0 - 1.0) + bt * (w.a * 2.0 - 1.0)) * 0.55 * smoothstep(40.0, 8.0, d));
		// wood that stands in the tide: a ring of dark weed, and shells in the weed
		float line = p.y - g_sky.w + (grime - 0.5) * 0.55;
		float tide = smoothstep(0.62, 0.12, line) * smoothstep(-3.0, -0.2, p.y - g_sky.w) * g_rock_mix.z;
		c = mix(c, vec3(0.040, 0.052, 0.026) * (0.5 + w.r), tide * 0.82);
		float shell = texture(g_noise, uv * 1.7).b + 0.35 * texture(g_noise, uv * 5.3).b;
		shell = smoothstep(0.34, 0.2, shell) * smoothstep(0.42, 0.1, line) * smoothstep(-1.2, -0.1, p.y - g_sky.w) * g_rock_mix.z;
		c = mix(c, vec3(0.46, 0.44, 0.38), shell * 0.75);
	}
	else if (u_kind == STONE) {
		// dressed blocks: joints where wear asks for them, pitted faces everywhere
		vec4 k = texture(g_rock, uv * 0.42);
		vec4 k2 = texture(g_rock, uv * 1.7 + 0.31);
		c *= (0.55 + 0.6 * k.r) * (0.62 + 0.55 * k2.g);
		n = normalize(n + (t * (k.b * 2.0 - 1.0 + k2.b - 0.5) + bt * (k.a * 2.0 - 1.0 + k2.a - 0.5)) * 0.7 * smoothstep(50.0, 10.0, d));
		if (wear > 0.02) {
			vec2 b = uv * vec2(1.15, 2.3);
			b.x += 0.5 * mod(floor(b.y), 2.0) + 0.15 * hash12(vec2(floor(b.y), 3.0));
			vec2 f = abs(fract(b) - 0.5);
			float soft = clamp(fwidth(b.y) * 1.5, 0.02, 0.3);
			float joint = smoothstep(0.5, 0.455 - soft, max(f.x * 1.04, f.y));
			c *= mix(1.0, (0.80 + 0.34 * hash12(floor(b))) * mix(0.42, 1.0, joint), wear * smoothstep(1.2, 0.3, fwidth(b.y)));
		}
		float moss = smoothstep(0.52, 0.72, texture(g_noise, p.xz * 0.31 + p.y * 0.23).g + (1.0 - ao) * 0.12) * smoothstep(-0.3, 0.7, n.y);
		c = mix(c, vec3(0.055, 0.072, 0.026) * (0.6 + k2.g), moss * 0.55 * g_rock_mix.y);
		rough = 0.9;
	}
	else if (u_kind == PLASTER) {
		// limewash over stone: faint courses, rain stains under every edge, a grey foot
		if (wear > 0.01) {
			vec2 b = uv * vec2(1.35, 2.6);
			b.x += 0.5 * mod(floor(b.y), 2.0);
			vec2 f = abs(fract(b) - 0.5);
			float joint = smoothstep(0.5, 0.46, max(f.x, f.y));
			c *= mix(1.0, (0.93 + 0.1 * hash12(floor(b))) * mix(0.8, 1.0, joint), wear);
		}
		float streak = texture(g_noise, vec2(uv.x * 0.9, p.y * 0.045)).r;
		c *= 0.70 + 0.42 * grime;
		c = mix(c, c * vec3(0.62, 0.60, 0.55), smoothstep(0.50, 0.78, streak) * 0.55 * (1.0 - 0.85 * i_still) * (1.0 - abs(n.y)) * smoothstep(0.7, 0.9, length(t.xz)));      // on walls, not on bones, whose u runs upward
		n = normalize(n + (texture(g_noise, uv * 0.9).rgb - 0.5) * 0.12);
		rough = 0.88;
	}
	else if (u_kind == TILE) {
		// barrel tiles: u runs down the slope, v across it
		float across = fract(uv.y / 0.21);
		float course = fract(uv.x / 0.30);
		float far_k = smoothstep(0.9, 0.25, fwidth(uv.y) / 0.21);
		float hump = sin(across * PI);
		float slope_t = cos(across * PI);
		c *= mix(0.72, (0.42 + 0.72 * hump) * (0.72 + 0.34 * smoothstep(0.0, 0.14, course)) * (0.82 + 0.34 * hash12(floor(uv / vec2(0.30, 0.21)))), far_k);
		n = normalize(n - bt * slope_t * 0.85 * far_k + t * (smoothstep(0.10, 0.0, course) * 0.6) * far_k);
		float lichen = smoothstep(0.58, 0.74, texture(g_noise, p.xz * 0.27 + p.y * 0.1).g);
		c = mix(c, vec3(0.16, 0.17, 0.11), lichen * 0.45 * g_rock_mix.y);
		ao *= mix(1.0, 0.55 + 0.45 * hump, far_k);
		rough = 0.66;
	}
	else if (u_kind == METAL) {
		metal = 1.0;
		float patina = texture(g_noise, p.xz * 0.7 + p.y * 0.4).r;
		rough = clamp(0.18 + wear * 0.7 + (patina - 0.5) * 0.25, 0.12, 1.0);
		c *= 0.75 + 0.4 * patina;
		metal = mix(1.0, 0.35, smoothstep(0.45, 0.75, patina) * wear);
	}
	else if (u_kind == ROPE) {
		float fib = texture(g_noise, vec2(uv.x * 14.0, uv.y * 9.0 + uv.x * 46.0)).r;
		float lay = 0.5 + 0.5 * sin((uv.x * 26.0 + uv.y * 90.0));
		c *= 0.5 + 0.8 * fib * (0.5 + 0.6 * mix(0.6, lay, smoothstep(9.0, 2.0, d)));
		rough = 0.95;
	}
	else if (u_kind == PAINT) {
		// lacquer, faces, hulls. wear roughens and chips it
		rough = mix(0.32, 0.9, wear);
		c *= mix(1.0, 0.74 + 0.42 * grime, wear);
	}
	else if (u_kind == GLOW) {
		float on = v_aux.y * i_lit * mix(0.25, 1.0, g_lamps);
		glow = c * (1.0 + 0.7 * grime) * on * 2.4;
		c *= 0.15;
		rough = 0.25;
	}
#endif
#endif

#ifndef LEAVES
	float wet = max(g_weather.y * 0.6 * (1.0 - i_still), smoothstep(0.55, -0.1, p.y - g_sky.w + (grime - 0.5) * 0.4) * g_rock_mix.z) * dry;
	c *= 1.0 - 0.45 * wet;
	rough = mix(rough, 0.22, wet * 0.8);
	c = snow_on(c, n, face, p, -9.0 * i_still, rough);
#endif
	float hush = hush_at(p.xz);
	c = mix(c, vec3(luma(c)) * vec3(0.50, 0.53, 0.60), hush * 0.96);
	ao = ao / (1.0 - 0.55 * luma(c) * (1.0 - ao));
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(n);
	vec3 r = reflect(rd, n);
#ifdef LEAVES
	vec3 env = mix(g_amb_down * 0.3, sky_glimpsed(r, rough), smoothstep(-0.3, 0.15, r.y));
#else
	vec3 env = rough > 0.7 ? sky_light(r) * PI * 0.55 : mix(g_amb_down * 0.3, sky_seen(r, rough), smoothstep(-0.3, 0.15, r.y));
#endif
	v_rad = env;
	vec3 em = glow * (1.0 - hush);
	em += c * (wave_glow(p) + water_light(p, n) * ao / PI) + wave_glow(p) * 0.12;
	EMISSION = em;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p) * under_light(p);
	v_trans = trans;
	BASK
}
WBW_LIGHT
