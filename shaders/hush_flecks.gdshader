// Flecks like burnt paper that rise wherever the Hush lies. One mesh of quads, kept around the eye by wrapping.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_time;
global uniform vec3 g_eye;
const vec3 ROOM = vec3(22.0, 9.0, 22.0);
varying vec4 v_kind;
varying float v_show;
varying vec3 v_at;

void vertex() {
	vec4 r = COLOR;
	float t = g_time;
	vec3 p = r.rgb * ROOM + vec3(sin(t * 0.31 + r.a * 40.0) * 0.6, t * (0.16 + 0.22 * r.a), cos(t * 0.27 + r.g * 40.0) * 0.6);
	vec3 rel = mod(p - g_eye, ROOM) - ROOM * vec3(0.5, 0.35, 0.5);
	vec3 at = g_eye + rel;
	float d = length(rel);
	v_show = hush_at(at.xz) * smoothstep(0.7, 2.2, d) * smoothstep(11.0, 7.0, d) * smoothstep(0.0, 1.0, ROOM.y * 0.65 - rel.y);
	float a = t * (0.5 + r.r * 1.6) + r.b * 30.0;
	vec3 x = vec3(cos(a), sin(a * 0.7) * 0.5, sin(a));
	vec3 y = normalize(cross(x, vec3(sin(a * 0.4), 0.6, cos(a * 0.6))));
	float size = mix(0.010, 0.052, r.a * r.a * r.a) * step(0.01, v_show);
	at += (normalize(x) * UV.x + y * UV.y * 0.7) * size;
	VERTEX = at;
	v_at = at;
	v_kind = r;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float torn = texture(g_noise, UV * 0.16 + v_kind.rg * 7.0).r;
	float shape = smoothstep(0.02, 0.14, 1.0 - length(UV) - torn * 0.62);
	float pale = step(0.82, fract(v_kind.b * 17.0));
	vec3 light = sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	ALBEDO = mix(vec3(0.012, 0.013, 0.018), vec3(0.46, 0.48, 0.52), pale) * light;
	ALPHA = shape * v_show * mix(0.88, 0.6, pale);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_at, 0.0);
}
