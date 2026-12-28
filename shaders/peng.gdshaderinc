// How Peng moves, and how it comes out of the whale. tools/bake/peng.py has the same sums in rig(); creatures/peng.gd sets the numbers.
// The mesh is the bird with its wings spread flat. Skin knows the way back to the whale (its colour), and bends there as the whale does.
#include "whale.gdshaderinc"
uniform vec4 u_wing[6];                             // right, then left: turned at shoulder, elbow, wrist, folded | raised, bent, bent beyond the wrist, load | twist, twist to the tip, flutter, fingers
uniform vec4 u_neck = vec4(0.0);                    // raised, to the side, how level the head is held, crest
uniform vec4 u_tail = vec4(1.0, 0.0, 0.0, 0.0);     // spread, raised, tilted
uniform float u_change = 2.0;                       // 0 whale .. 1 bird; the light has gone out of it by 1.5
uniform vec4 u_rider = vec4(0.0);                   // who must be seen, and how much
const vec3 SHOULDER = vec3(3.3, 1.5, -6.6);
const vec3 ELBOW = vec3(5.6, 0.0, 1.6);             // seen from the shoulder, spread
const vec3 WRIST = vec3(12.6, 0.0, -2.0);
const vec3 TIP = vec3(19.0, 0.0, 0.6);
const vec2 AT = vec2(0.30, 0.66);                   // elbow and wrist, along the arm
const vec3 FAN = vec3(0.0, 1.15, 9.6);
const float LEVEL = -9.6;                           // in front of this the neck begins
const float NECK = 5.4;
const float NAPE = 2.6;
const float SPREAD = 0.9076;
varying float v_light;                              // how much it is still made of light

vec3 way(float s, vec3 e, vec3 w, vec3 t) {
	return s < AT.x ? e * (s / AT.x) : s < AT.y ? mix(e, w, (s - AT.x) / (AT.y - AT.x)) : mix(w, t, (s - AT.y) / (1.0 - AT.y));
}
// where a flight feather points, from outwards to backwards
float towards(float s) {
	return radians(100.0 - 17.0 * clamp(s / AT.y, 0.0, 1.0) - 66.0 * pow(clamp((s - AT.y) / (1.0 - AT.y), 0.0, 1.0), 1.15));
}
vec3 leg(float l, float a, float k) {
	k = abs(k) < 1e-3 ? 1e-3 : k;
	return vec3((sin(a + k * l) - sin(a)) / k, (cos(a) - cos(a + k * l)) / k, a + k * l);
}
// a line that starts at an angle and bends evenly, then differently after x1: place after x metres, and angle there
vec3 arc(float x, float a, float k1, float x1, float k2) {
	vec3 p = leg(clamp(x, 0.0, x1), a, k1);
	vec3 q = leg(max(x - x1, 0.0), p.z, k2);
	return vec3(p.xy + q.xy + min(x, 0.0) * vec2(cos(a), sin(a)), q.z);
}

// vane: 0 for skin, which keeps to its bone, 1 for feathers, which turn on it when the wing folds
void on_wing(inout vec3 p, inout vec3 n, inout vec3 t, float s, float along, float vane) {
	float side = sign(p.x);
	vec3 m = vec3(side, 1.0, 1.0);
	p *= m; n *= m; t *= m;
	int i = side > 0.0 ? 0 : 3;
	vec4 turn = u_wing[i], up = u_wing[i + 1], more = u_wing[i + 2];
	vec3 d = p - SHOULDER - way(s, ELBOW, WRIST, TIP);
	float a = mix(mix(turn.x, turn.y, smoothstep(AT.x - 0.07, AT.x + 0.07, s)), turn.z, smoothstep(AT.y - 0.05, AT.y + 0.05, s));
	a = mix(a, 1.6406 - 0.10 * s - towards(s), turn.w * vane);
	a += more.w * vane * smoothstep(AT.y, 1.0, s) * (s - 0.8) * 1.2;
	mat2 e = spin(turn.x), w = spin(turn.y), h = spin(turn.z);
	vec3 j1 = vec3(0.0), j2, j3;
	j1.xz = e * ELBOW.xz;
	j2 = j1; j2.xz += w * (WRIST - ELBOW).xz;
	j3 = j2; j3.xz += h * (TIP - WRIST).xz;
	mat2 r = spin(a);
	d.xz = r * d.xz; n.xz = r * n.xz; t.xz = r * t.xz;
	vec3 q = way(s, j1, j2, j3) + d;
	q.y += up.w * along * along * 8.0 + turn.w * vane * (0.55 - 0.9 * s);
	q.y += more.z * along * along * sin(TIME * 5.3 + s * 17.0 + along * 2.0) * 0.16;
	mat2 tw = spin(more.x + more.y * s);
	q.z += 1.0;
	q.yz = tw * q.yz; n.yz = tw * n.yz; t.yz = tw * t.yz;
	q.z -= 1.0;
	vec3 l = arc(q.x, up.x, up.y, 11.0, up.z);
	mat2 b = spin(l.z);
	q.xy = l.xy + b * vec2(0.0, q.y);
	n.xy = b * n.xy; t.xy = b * t.xy;
	p = (q + SHOULDER + vec3(1.1, 0.4, 0.0) * turn.w) * m;
	n *= m; t *= m;
}

void on_tail(inout vec3 p, inout vec3 n, inout vec3 t, float s, float along) {
	float k = s * 2.0 - 1.0;
	mat2 r = spin(k * SPREAD * (1.0 - u_tail.x));
	vec3 q = p - FAN;
	q.xz = r * q.xz; n.xz = r * n.xz; t.xz = r * t.xz;
	q.y += along * along * (0.12 * sin(TIME * 1.7 + s * 5.0) - abs(k) * 0.4 * (1.0 - u_tail.x));
	vec3 l = arc(q.z, u_tail.y, 0.0, 3.0, u_tail.y * 0.06);
	mat2 up = spin(-l.z);
	q.yz = l.yx + (up * vec2(q.y, 0.0));
	n.yz = up * n.yz; t.yz = up * t.yz;
	mat2 lean = spin(u_tail.z * smoothstep(0.0, 4.0, q.z));
	q.xy = lean * q.xy; n.xy = lean * n.xy; t.xy = lean * t.xy;
	p = q + FAN;
}

void on_neck(inout vec3 p, inout vec3 n, inout vec3 t) {
	float l = LEVEL - p.z;
	if (l <= 0.0) return;
	vec3 a = arc(l, 0.0, u_neck.y / 8.0, 8.0, 0.0);
	mat2 r = spin(a.z);
	vec2 q = vec2(a.y, -a.x) + r * vec2(p.x, 0.0);
	n.xz = r * n.xz; t.xz = r * t.xz;
	l = -q.y;
	vec3 b = arc(min(l, NECK + NAPE), 0.0, u_neck.x / NECK, NECK, -u_neck.z * u_neck.x / NAPE);
	b.xy += max(l - NECK - NAPE, 0.0) * vec2(cos(b.z), sin(b.z));
	mat2 u = spin(b.z);
	vec2 v = vec2(-b.x, b.y) + vec2(sin(b.z), cos(b.z)) * (p.y - 0.8);
	n.yz = u * n.yz; t.yz = u * t.yz;
	p = vec3(q.x, 0.8 + v.y, LEVEL + v.x);
}

// the middle line of the whale's fin, as whale.py drew it
vec3 fin_line(float s, float side) {
	return vec3(side * (FIN.x - 0.9 + s * 12.28), FIN.y - s * 2.2 - 1.5 * s * s, FIN.z + 1.4 * s + 4.4 * s * s);
}
// when skin turns from one into the other: from the shoulders to nose and tail, and out along the arms
float turned(float z, float s, float is_fin) {
	float from = is_fin > 0.5 ? 0.06 + 0.16 * s : 0.04 + 0.30 * clamp(abs(z + 8.0) / 28.0, 0.0, 1.0);
	return smoothstep(from, from + 0.42 + 0.10 * is_fin, u_change);
}

// light fades as this part has been a bird for a while
float still_light(float from) {
	return smoothstep(from, from + 0.05, u_change) * (1.0 - smoothstep(from + 0.16, from + 0.62, u_change));
}

// The rider is never hidden: what comes between thins out.
bool in_the_way(vec3 p, vec3 eye, vec2 frag) {
	vec3 d = u_rider.xyz - eye;
	float k = dot(p - eye, d) / dot(d, d);
	float off = length(p - eye - d * k);
	float thin = u_rider.w * smoothstep(2.6, 0.9, off) * step(0.0, k) * smoothstep(0.96, 0.88, k);
	thin = max(thin, smoothstep(5.0, 2.0, distance(p, eye)));
	return thin * 0.94 > fract(52.9829189 * fract(dot(floor(frag), vec2(0.06711056, 0.00583715))));
}
