// Leaves, needles and petals by the thousand: without values of their own per copy.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#define LEAVES
#define MANY
#include "../lib/solid.gdshaderinc"
