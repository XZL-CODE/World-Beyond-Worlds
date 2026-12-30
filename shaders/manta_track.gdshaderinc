// Where the manta has been: the last places, oldest last, written by creatures/manta.gd. The first is where it is now.
const int KEPT = 48;
uniform vec4 u_track[48];          // place, and seconds since it was there
uniform vec4 u_turn[48];           // how it lay, a quaternion
uniform vec4 u_did[48];            // phase and reach of the wings; how hard it ploughed the sand; how much it shed

vec3 turned(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
