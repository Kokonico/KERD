shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#define FIZZLER_REFRACTION
#include "fizzler_effect.gdshaderinc"
