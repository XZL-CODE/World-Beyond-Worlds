// People and what they wear. Fill c, n, ao, rough, trans, glow in fragment(), then call seen(); lit like solid.gdshaderinc.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/wet.gdshaderinc"
global uniform float g_lamps;

// felt and cotton catch the light at their edges: this lifts a small figure off the ground behind it
vec3 fuzz(vec3 c, vec3 n, vec3 rd) {
	return (c * 0.7 + 0.06) * sky_light(n) * PI * pow(1.0 - sat(abs(dot(n, rd))), 2.5) * 0.55;
}
