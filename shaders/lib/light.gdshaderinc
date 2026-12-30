// One lighting model for every solid thing: soft diffuse, a little light through thin things, a plain highlight.
// fragment() sets v_sun and v_trans, says in v_irr what light of the sky falls on the place and in v_rad what it mirrors of it, and ends
// with BASK; the file ends with WBW_LIGHT. render_mode needs ambient_light_disabled and specular_disabled: the engine's own code for both
// is a third of every lit program, nothing here ever used it, and on a first start each program is compiled while somebody waits.
global uniform sampler2D g_sheen : filter_linear, repeat_disable;   // tools/bake/sheen.gd: x how flat one looks at it, y how rough it is
varying float v_sun;
varying float v_trans;
varying vec3 v_irr;
varying vec3 v_rad;
varying vec3 v_alb;                  // the true colour and how much of it is metal; the engine is told white and none
varying float v_metal;

// what the sky gives a place, reckoned as the engine reckons it
vec3 skylit(vec3 irr, vec3 rad, vec3 alb, float metal, float rough, float spec, float ao, vec3 n, vec3 v) {
	vec3 du = dFdx(n);
	vec3 dv = dFdy(n);
	rough = sqrt(min(1.0, rough * rough + min(0.5 * (dot(du, du) + dot(dv, dv)), 0.18)));
	vec3 amb = irr * ao;
	float lit = min(dot(amb, vec3(0.3, 0.59, 0.11)) * 8.0, 1.0);
	vec3 f0 = mix(vec3(0.16 * spec * spec), alb, metal);
	vec2 k = textureLod(g_sheen, vec2(clamp(dot(n, v), 1e-4, 1.0), rough), 0.0).rg;
	rad *= max(min((1.0 - rough) * metal * lit * 10.0, 1.0), lit);
	rad *= (1.0 + f0 * (1.0 / k.y - 1.0)) * ((clamp(50.0 * f0.g, metal, 1.0) - f0) * k.x + f0 * k.y);
	return amb * alb * (1.0 - metal) + rad;
}
#define BASK { \
	v_alb = ALBEDO; \
	v_metal = METALLIC; \
	EMISSION += skylit(v_irr, v_rad, ALBEDO, METALLIC, ROUGHNESS, SPECULAR, AO, NORMAL, VIEW); \
	ALBEDO = vec3(1.0); \
	METALLIC = 0.0; \
}

// No highlight is brighter than this, far beyond white (which begins at about 4) and beyond what the glow takes in (12). What enlarges the
// picture keeps x / (1 + x) in half precision, and from about 4000 on that is 1. Low sun on still water used to reach 8000.
const float DAZZLE = 60.0;

float ggx_spec(float nh, float nl, float nv, float rough) {
	float a = rough * rough;
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float D = a2 / (3.14159265 * d * d);
	float k = a * 0.5;
	return D * 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k)) * nl;
}
#define WBW_LIGHT void light() { \
	float nl = dot(NORMAL, LIGHT); \
	float vis = ATTENUATION * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0); \
	vec3 e = LIGHT_COLOR / 3.14159265 * vis; \
	DIFFUSE_LIGHT += e * (clamp(nl, 0.0, 1.0) + v_trans * clamp(-nl * 0.8 + 0.15, 0.0, 1.0) * 0.75) * v_alb * (1.0 - v_metal); \
	if (nl > 0.0) { \
		vec3 h = normalize(VIEW + LIGHT); \
		float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0); \
		vec3 f0 = mix(vec3(f), v_alb, v_metal); \
		float spec = ggx_spec(clamp(dot(NORMAL, h), 0.0, 1.0), nl, abs(dot(NORMAL, VIEW)) + 1e-3, max(ROUGHNESS, 0.08)); \
		DIFFUSE_LIGHT += min(LIGHT_COLOR * vis * f0 * SPECULAR_AMOUNT * spec, vec3(DAZZLE)); \
	} \
}
