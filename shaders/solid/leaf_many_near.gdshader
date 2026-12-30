// The same close by.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#define LEAVES
#define MANY
#define OPEN
#include "../lib/solid.gdshaderinc"
