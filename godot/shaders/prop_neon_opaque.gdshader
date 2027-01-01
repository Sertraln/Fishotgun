// Variante opaque de prop_neon (pas de tri de transparence).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform vec4 albedo_col : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
// Un dessin en gros pixels, comme les carreaux des terriers (burrow.gd) ; blanc par défaut.
uniform sampler2D albedo_tex : source_color, filter_nearest, hint_default_white;

// Ce que la lave éclairait à Scarabourg s'éteint tant que le Croque-Magma la boit (scripts/cendres.gd).
global uniform float soot;
uniform float cold = 0.0;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	ALBEDO = albedo_col.rgb * texture(albedo_tex, UV).rgb * (use_vertex_color ? COLOR.rgb : vec3(1.0));
	ALBEDO *= mix(vec3(1.0), vec3(0.36, 0.27, 0.30), soot * cold);
}
