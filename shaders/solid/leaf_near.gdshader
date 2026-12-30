// Close by: the lens looks through, see lib/open.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#define LEAVES
#define OPEN
#include "../lib/solid.gdshaderinc"
