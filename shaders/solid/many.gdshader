// Bark, rock and snow by the thousand: without values of their own per copy.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#define MANY
#include "../lib/solid.gdshaderinc"
