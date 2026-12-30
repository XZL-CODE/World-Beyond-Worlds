// The whole body of the sand manta: wings, back, tail and horn fins bent together, and laid over the dunes when it rests or swims.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "manta_bend.gdshaderinc"
global uniform float g_lamps;
global uniform vec4 g_feet;
uniform vec4 u_beat = vec4(0.0);                      // see wing_slope()
uniform vec4 u_pose = vec4(0.0);                      // bent to the side, arched, steering, how far it lies on the land
uniform vec4 u_edge = vec4(0.0);                      // small waves along the rim: phase, height; breath; how deep it lies in the sand
uniform vec4 u_tail = vec4(0.0);                      // curved to the side, curved up, phase, sway
uniform vec4 u_horn = vec4(2.4, 2.4, 0.0, 0.0);       // right and left: rolled up, raised
uniform vec4 u_gaze = vec4(0.0);                      // right and left eye: turned aft, turned up
uniform vec4 u_shiver = vec4(0.0);                    // where a shiver has got to, how strong; eyelids; light in the eyes
uniform vec2 u_sand = vec2(1.0, 0.0);                 // sand lying on it, sand running off
const vec3 HORN = vec3(1.62, -0.02, -3.95);
const float HORN_LONG = 3.0;
const vec3 INWARD = vec3(-0.8, -0.6, 0.0);
const vec3 EYE = vec3(2.02, 0.10, -3.42);

varying vec3 v_rest;
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying vec4 v_aux;

vec3 horn(vec3 p) {
	float side = p.x < 0.0 ? -1.0 : 1.0;
	vec2 how = side > 0.0 ? u_horn.xz : u_horn.yw;
	vec3 q = p * vec3(side, 1.0, 1.0) - HORN;
	float l = max(-q.z, 0.0);
	vec2 at = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		float a = how.x * pow(max((float(i) + 0.5) / 6.0 * l / HORN_LONG, 0.0), 1.45);
		at += l / 6.0 * vec2(cos(a), sin(a));
	}
	float a = how.x * pow(max(l / HORN_LONG, 0.0), 1.45);
	float over = dot(q, INWARD);
	vec3 across = vec3(q.xy - INWARD.xy * over, max(q.z, 0.0));
	vec3 r = across + vec3(0.0, 0.0, -at.x + sin(a) * over) + INWARD * (at.y + cos(a) * over);
	r.yz = spin(how.y) * r.yz;
	r.xz = spin(how.y * 0.35) * r.xz;
	return (r + HORN) * vec3(side, 1.0, 1.0);
}

vec3 bent(vec3 p, float part) {
	if (part > 0.5 && part < 1.5) p = horn(p);
	if (part > 2.5 && part < 3.5) {
		float side = p.x < 0.0 ? -1.0 : 1.0;
		vec2 look = side > 0.0 ? u_gaze.xy : u_gaze.zw;
		vec3 at = EYE * vec3(side, 1.0, 1.0);
		vec3 q = p - at;
		q.xz = spin(-side * look.x) * q.xz;
		q.xy = spin(side * look.y) * q.xy;
		p = at + q;
	}
	float x = abs(p.x);
	if (part < 0.5) {
		float s = (x - ROOT) / (SPAN - ROOT);
		p.y += u_edge.y * smoothstep(0.0, 0.9, s) * sin(u_edge.x - 1.35 * p.z - 0.9 * x);
		float far = x * 0.8 + (p.z + 4.5) * 0.55 - u_shiver.x;
		p.y += u_shiver.y * exp(-far * far) * smoothstep(0.0, 1.5, x);
		p.y *= 1.0 + 0.035 * u_edge.z * exp(-x * x * 0.16);
		p = wing(p, u_beat, u_pose.z);
	}
	if (part > 1.5 && part < 2.5) {
		float k = clamp((p.z - 5.0) / 14.0, 0.0, 1.0);
		p.x += 14.0 * (u_tail.x * k * k * 0.5 + u_tail.w * k * (0.25 + 0.75 * k) * 0.22 * sin(u_tail.z - 4.2 * k));
		p.y += 14.0 * (u_tail.y * k * k * 0.5 + u_tail.w * k * k * 0.10 * sin(u_tail.z * 0.73 - 3.0 * k + 1.0));
	}
	float b = p.z * abs(p.z) * 0.01;
	p.x += u_pose.x * b * sign(p.z);
	p.y += u_pose.y * abs(b);
	return p;
}

// up: metres above the underside at rest. The limp parts sink onto the land, the body is carried there by the script
vec3 laid(mat4 stand, vec3 p, vec3 rest, float up, float part) {
	vec3 w = (stand * vec4(bent(rest, part), 1.0)).xyz;
	if (u_pose.w < 0.001) return w;
	float x = abs(rest.x);
	float limp = part < 0.5 ? smoothstep(1.7, 5.5, x) : (part > 1.5 && part < 2.5 ? smoothstep(5.0, 9.0, rest.z) : 0.0);
	if (limp <= 0.0) return w;
	float still = smoothstep(1.4, 4.0, distance(w, g_feet.xyz));
	float tip = smoothstep(0.62, 1.0, x / SPAN);
	float breath = 0.34 * tip * tip * max(u_edge.z, 0.0) * still * (part < 0.5 ? 1.0 : 0.0);
	float free = w.y - (stand * vec4(rest, 1.0)).y;
	float y = land_y(w.xz) + up - 0.03 - u_edge.w * smoothstep(0.35, 1.0, x / SPAN) + breath + free * 0.45 * smoothstep(0.0, 0.3, u_edge.w);
	w.y = mix(w.y, y, limp * u_pose.w);
	return w;
}
