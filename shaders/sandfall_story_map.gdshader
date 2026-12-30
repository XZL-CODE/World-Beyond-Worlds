// A map of the Sandfall, drawn with a stick in the sand: the real land, in lines. The wind takes it from one side.
shader_type spatial;
render_mode blend_mix, depth_draw_never, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
uniform float u_gone = 0.0;           // 0 fresh, 1 rubbed out
uniform float u_reach = 455.0;        // metres of the land from its middle to its rim
varying vec3 v_pos;

void vertex() { v_pos = VERTEX; }

float line_at(vec2 q) {               // 1 in a groove
	vec2 g = q * u_reach;
	float y = textureLod(g_height, land_uv(g), 3.2).r * g_land.w + g_land.z;
	float a = y / 13.0;
	float f = abs(fract(a) - 0.5);
	float w = fwidth(a) + 0.02;
	float c = smoothstep(w * 1.5, w * 0.5, 0.5 - f);
	c *= smoothstep(0.42, 0.20, w);
	float path = smoothstep(0.25, 0.6, textureLod(g_mask, g / g_land.x + 0.5, 1.6).r);
	return max(c * 0.85, path * step(0.35, fract((q.x + q.y * 1.7) * 26.0)));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float n = texture(g_noise, v_pos.xz * 0.55).r;
	float fine = texture(g_noise, v_pos.xz * 2.7).g;
	vec2 w = q + (vec2(n, fine) - 0.5) * 0.025;
	float g = line_at(w);
	float rim = smoothstep(0.022, 0.010, abs(r - 0.93));
	float thread = smoothstep(0.055, 0.030, r) ;
	float groove = max(max(g * step(r, 0.92), rim), thread);
	float kept = 1.0 - smoothstep(-0.25, 0.10, u_gone * 2.7 - 1.35 - q.x * 0.9 + (n - 0.5) * 0.7);
	groove *= kept;
	float gx = dFdx(groove), gy = dFdy(groove);
	vec3 px = dFdx(v_pos), py = dFdy(v_pos);
	vec3 slope = (gx * px / max(dot(px, px), 1e-7) + gy * py / max(dot(py, py), 1e-7)) * 0.012;
	vec3 s = normalize(vec3(0.0, 1.0, 0.0) + slope * min(1.0, 3.0 / max(length(slope), 1e-4)));
	vec3 c = mix(g_sand_a, g_sand_b, 0.35 + 0.5 * fine);
	c = mix(c, c * vec3(0.46, 0.40, 0.40), groove);
	ALBEDO = hushed(c, v_pos.xz);
	ALPHA = smoothstep(1.0, 0.95, r + (n - 0.5) * 0.10) * 0.96;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	v_irr = sky_light(s);
	v_rad = sky_light(s) * PI * 0.4;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	v_sun = far_sun(v_pos);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
