shader_type spatial;
// Junk under the finger. It is drawn before everything else in the pile, so that buried
// pieces show as solid as the rest. It also marks where it is on the screen, so the line and
// the halo can stay outside the whole group instead of drawing over it.
stencil_mode write, 1;
#define IN_FRONT
#include "toy.gdshaderinc"
