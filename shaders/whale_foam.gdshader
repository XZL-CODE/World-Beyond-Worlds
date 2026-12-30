// Where the whale breaks the surface: lace along its sides, rings that run outward, a slick over a back that lies just below.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/swell.gdshaderinc"
global uniform float g_time;
global uniform vec4 g_sea;
uniform mat4 u_into;              // from the world into the whale's own space
uniform vec4 u_hull[24];          // half width, top, underside, widest height, every two metres from z -23
uniform vec4 u_stroke;
uniform vec4 u_pose;
uniform float u_stir = 0.0;       // how much it moves the water
varying vec3 v_at;

void vertex() {
	vec2 p = VERTEX.xz;
	float bed = land_y(p) - g_sky.w;
	float y = g_sky.w + swell(p, g_time).x * mix(0.16, 1.0, smoothstep(-0.2, -5.5, bed)) * g_sea.w;
	v_at = vec3(p.x, y + 0.05 + 0.0035 * distance(CAMERA_POSITION_WORLD, vec3(p.x, y, p.y)), p.y);
	VERTEX = v_at;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

vec2 spine(float z) {
	float k = clamp((z + 10.0) / 33.0, 0.0, 1.0);
	float h = min(z + 4.0, 0.0);
	float b = z * z * 0.01;
	return vec2(u_pose.x * b * (z > 0.0 ? 1.0 : 0.45), u_stroke.y * (0.06 + 0.94 * k * k) * sin(u_stroke.x - z * 0.105) + u_pose.y * b + u_pose.z * h * h * 0.01);
}

// metres from the whale's side along the water, less than 0 inside. y: how deep its back lies under the surface here
vec2 off_side(vec3 w) {
	vec3 q = (u_into * vec4(w, 1.0)).xyz;
	float z = clamp(q.z, -22.9, 22.9);
	q.xy -= spine(z);
	float i = (z + 23.0) * 0.5;
	vec4 h = mix(u_hull[int(i)], u_hull[min(int(i) + 1, 23)], fract(i));
	float half_y = q.y > h.w ? h.y - h.w : h.w - h.z;
	float k = clamp((q.y - h.w) / max(half_y, 0.05), -1.0, 1.0);
	float wide = h.x * sqrt(max(1.0 - k * k, 0.0));
	float past = length(vec2(max(abs(q.x) - wide, 0.0), q.z - z));
	return vec2(past > 0.0 ? past : abs(q.x) - wide, q.y - h.y);
}

void fragment() {
	vec2 p = v_at.xz;
	vec2 o = off_side(v_at);
	float over = max(o.y, 0.0);
	float s = o.x + over * 0.8;
	float lace = texture(g_noise, p * 0.21 + g_time * 0.014).b;
	float fine = texture(g_noise, p * 0.80 - g_time * 0.022).r;
	float drift = texture(g_noise, p * 0.05 + g_time * 0.004).r;
	float web = lace * 0.60 + fine * 0.42;
	float close = exp(-max(s, 0.0) * mix(1.5, 0.42, u_stir)) * smoothstep(5.0, 0.5, over);
	// rings, as a printer cuts them: thin, broken, further apart the further they are
	float run = sqrt(max(s, 0.0) + 0.3) * 3.1 - g_time * 0.55 + drift * 1.8;
	float ring = smoothstep(0.80, 0.97, sin(run * TAU * 0.5) * 0.5 + 0.5) * exp(-max(s, 0.0) * 0.13) * smoothstep(0.4, 1.6, s) * smoothstep(7.0, 1.0, over);
	ring *= smoothstep(0.34, 0.60, drift * 0.6 + lace * 0.4) * (0.35 + 0.65 * u_stir);
	float much = close * (0.40 + 0.75 * u_stir);
	float foam = smoothstep(0.82 - 0.66 * much, 1.0 - 0.46 * much, web) * smoothstep(0.03, 0.22, much);
	vec3 light = g_sun_col * far_sun(v_at) * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	ALBEDO = vec3(0.80, 0.83, 0.82) * light / PI;
	ALPHA = sat(max(foam * 0.88, ring * 0.40)) * smoothstep(-1.5, -0.2, o.x + 1.0);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_at, 0.0);
}
