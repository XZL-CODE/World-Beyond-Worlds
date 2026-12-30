// Sand running down the canyon like water. UV: x metres across, y metres up the canyon.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "sandfall_stone.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_along;

void vertex() {
	float slow = 1.0 - 0.45 * pow(abs(abs(UV.x) / 6.4), 2.0);
	VERTEX.y += 0.07 * slow * sin(UV.y * 1.25 + TIME * 3.4 + sin(UV.x * 0.8) * 1.2) + 0.05 * sin(UV.y * 2.9 + TIME * 6.1 + UV.x * 1.3);
	v_pos = VERTEX;
}

float bed(vec2 q) {
	float a = texture(g_noise, vec2(q.x * 0.115, q.y * 0.020 + TIME * 0.105)).r;
	float b = texture(g_noise, vec2(q.x * 0.31 + 0.3, q.y * 0.052 + TIME * 0.29)).g;
	float c = texture(g_noise, vec2(q.x * 0.90, q.y * 0.16 + TIME * 0.86)).r;
	return a * 0.5 + b * 0.32 + c * 0.18;
}

void fragment() {
	vec2 q = UV;
	q.x += (texture(g_noise, q * 0.03).g - 0.5) * 2.0;
	float h = bed(q);
	float e = 0.12;
	float hx = bed(q + vec2(e, 0.0)) - h;
	float hy = bed(q + vec2(0.0, e)) - h;
	vec3 along = normalize(vec3(dFdx(UV.y) * dFdx(v_pos) + dFdy(UV.y) * dFdy(v_pos)) + 1e-6);
	along.y = 0.0;
	along = normalize(along + 1e-6);
	vec3 across = vec3(-along.z, 0.0, along.x);
	float d = distance(CAMERA_POSITION_WORLD, v_pos);
	float k = smoothstep(120.0, 20.0, d);
	vec3 n = normalize(vec3(0.0, 1.0, 0.0) - (across * hx + along * hy) * 5.0 * (0.4 + 0.6 * k));
	float grain = texture(g_noise, vec2(UV.x * 1.7, UV.y * 0.8 + TIME * 3.0)).g;
	vec3 c = mix(g_sand_a, g_sand_b, smoothstep(0.32, 0.66, h)) * (0.86 + 0.26 * grain * k);
	c *= vec3(1.0, 0.90, 0.80);
	float streak = smoothstep(0.60, 0.74, h);
	c = mix(c, vec3(0.86, 0.68, 0.50), streak * 0.45);
	c = redder(c, v_pos.xz) * vec3(1.0, 0.90, 0.82);     // it comes out of the red rock
	ALBEDO = hushed(c, v_pos.xz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float side = smoothstep(6.4, 2.6, abs(UV.x));
	AO = 0.55 + 0.45 * side;
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(n);
	v_rad = sky_light(n) * PI * 0.4;
	EMISSION = c * wave_glow(v_pos) + wall_light(c, land_mask(v_pos.xz).a);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	v_sun = far_sun(v_pos);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
