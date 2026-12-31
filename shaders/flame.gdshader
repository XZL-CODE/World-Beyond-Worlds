// A painted fire: paper-thin tongues laid one over another, vermilion behind, orange, yolk, and a pale heart in front.
// Every card of the mesh carries in CUSTOM0: x to the side, height, width, layer (0 back .. 1 heart, -1 the halo).
// UV2: its own beat, and how many tongues it paints: 0 for one that sways alone, more for the body of a great fire.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_lamps;
instance uniform vec4 i_flame = vec4(1.0, 0.0, 0.0, 0.0);   // how far it burns, beat, lean x z
varying vec3 v_pos;
varying flat vec4 v_card;
varying flat float v_beat;
varying flat float v_wide;
varying flat float v_many;

void vertex() {
	v_card = CUSTOM0;
	v_beat = UV2.x + i_flame.y;
	v_many = UV2.y;
	float size = length(MODEL_MATRIX[1].xyz);
	float on = i_flame.x;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 back = INV_VIEW_MATRIX[2].xyz;
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.3));
	vec3 p = MODEL_MATRIX[3].xyz;
	vec2 q = UV - vec2(0.5, 0.0);
	if (CUSTOM0.w < 0.0) {
		float breath = 0.94 + 0.06 * sin(TIME * 7.3 + v_beat) * sin(TIME * 4.1 + v_beat * 2.0);
		p += (right * q.x + INV_VIEW_MATRIX[1].xyz * (UV.y - 0.5)) * CUSTOM0.z * size * (0.35 + 0.65 * on) * breath + vec3(0.0, 0.4, 0.0) * size * on;
		v_wide = 1.0;
	} else {
		float leap = 0.9 + 0.12 * sin(TIME * (3.1 + v_beat * 0.13) + v_beat * 9.0) + 0.06 * sin(TIME * 7.7 + v_beat * 5.0);
		float tall = CUSTOM0.y * pow(max(on, 0.0), 0.75) * leap;
		float wide = CUSTOM0.z * mix(0.45, 1.0, on);
		p += size * (right * (q.x * wide + CUSTOM0.x * mix(0.6, 1.0, on)) + up * (UV.y * tall) + back * (CUSTOM0.w - 0.5) * 0.12);
		p.xz += i_flame.zw * UV.y * UV.y * tall * size;
		v_wide = tall / max(wide, 0.01);
	}
	VERTEX = p;
	v_pos = p;
}

void fragment() {
	float on = i_flame.x;
	float layer = v_card.w;
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	float dim = mix(1.0, 0.52, g_lamps);
	if (layer < 0.0) {
		float r = length(UV - 0.5) * 2.0;
		float g = pow(max(1.0 - r, 0.0), 2.6);
		ALBEDO = vec3(1.0, 0.34, 0.09) * g * 0.34 * on * dim * (1.0 - air.a);
		ALPHA = 0.0;
		PREMUL_ALPHA_FACTOR = 1.0;
	} else {
		float t = TIME * (0.85 + 0.1 * fract(v_beat * 1.7));
		float y = UV.y;
		// the tongue sways like a ribbon and its tip curls over
		float sway = sin(y * 4.2 - t * 5.0 + v_beat * 3.0) * 0.085 + sin(y * 8.5 - t * 8.3 + v_beat) * 0.045;
		float x = UV.x - 0.5 - sway * smoothstep(0.05, 0.9, y) * (0.6 + 0.6 * y);
		float lick = textureLod(g_noise, vec2(UV.x * 0.22 + v_beat * 0.37, y * 0.20 * min(v_wide, 2.5) - t * 0.42), 1.0).r - 0.5;
		// finer licks, quicker than the body: they tear the upper part open, so that its tips come off and go out
		vec2 fine = vec2(UV.x * 0.9 + v_beat * 0.61, y * 0.55 * min(v_wide, 2.5) - t * 1.15);
		float torn = textureLod(g_noise, fine, 1.0).r * 0.65 + textureLod(g_noise, fine * vec2(2.3, 1.9) + vec2(0.0, -t * 0.4), 0.0).r * 0.35 - 0.5;
		float high = smoothstep(0.25, 1.0, y);
		float e;
		if (v_many > 0.5) {
			// a body of fire: pointed tongues side by side that rise, fall and wander
			float open_x = x / mix(0.5, 1.0, smoothstep(0.0, 0.4, y));        // narrow where it leaves the bowl
			float u = (x + 0.10 * sin(y * 5.0 - t * 3.3 + v_beat) * y) * v_many + v_beat * 3.7 + t * 0.12;
			float cell = floor(u);
			float beat = hash12(vec2(cell, 3.0));
			float tip = 1.0 - abs(fract(u) * 2.0 - 1.0);
			float leap = 0.5 + 0.5 * sin(t * (2.6 + 2.0 * beat) + beat * 40.0);
			float env = pow(max(1.0 - pow(max(abs(open_x) * 2.0, 0.0), 2.4), 0.0), 0.7);
			float top = env * (0.36 + 0.14 * hash12(vec2(cell, 9.0)) + (0.16 + 0.34 * leap) * pow(max(tip, 0.0), 1.25));
			e = (top - y + lick * 0.16 * env + torn * (0.05 + 0.30 * high)) * 0.55 * smoothstep(0.0, 0.10, env);
		} else {
			float half_w = 0.47 * pow(sat(y * 1.35 + 0.05), 0.42) * pow(max(1.0 - y, 0.0), 0.82);
			e = half_w - abs(x) + lick * 0.34 * smoothstep(0.08, 0.7, y) * half_w * 2.2 + torn * (0.03 + 0.34 * high) * (0.35 + half_w);
		}
		float edge = max(fwidth(e) * 1.2, mix(0.02, 0.10, high));
		float a = smoothstep(0.0, edge, e) * smoothstep(0.0, 0.10, y) * (1.0 - 0.36 * high);
		// colours are laid flat with a soft wipe towards the rim, the way bokashi is printed
		float deep = smoothstep(0.0, 0.17, e) * (1.0 - 0.75 * y);
		vec3 rim = layer < 0.3 ? vec3(0.72, 0.028, 0.008) : (layer < 0.65 ? vec3(1.35, 0.20, 0.022) : vec3(1.75, 0.62, 0.090));
		vec3 heart = layer < 0.3 ? vec3(1.15, 0.12, 0.016) : (layer < 0.65 ? vec3(1.80, 0.62, 0.085) : vec3(2.35, 1.72, 0.86));
		vec3 c = mix(rim, heart, deep);
		c = mix(c * vec3(0.75, 0.32, 0.2), c, smoothstep(0.1, 0.5, on));
		a *= 0.95;
		ALBEDO = mix(c * dim, air.rgb, air.a) * a;
		ALPHA = a;
		PREMUL_ALPHA_FACTOR = 1.0;
	}
}
