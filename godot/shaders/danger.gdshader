// Là où ça va tomber (scripts/boss/fight.gd) : un rond rouge au sol, qui se remplit jusqu'au choc.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://shaders/curve.gdshaderinc"

uniform float fill = 0.0;
uniform float grain = 30.0;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 p = (floor(UV * grain) + 0.5) / grain * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float rim = step(0.84, r);
	// Un trait sur deux au bord : on le voit aussi sans distinguer le rouge.
	float dash = step(0.0, sin(atan(p.y, p.x) * 8.0 + TIME * 3.0));
	float inside = step(r, fill * 0.84);
	ALBEDO = mix(vec3(0.95, 0.20, 0.12), vec3(1.0, 0.80, 0.30), max(rim * dash, inside * step(fill * 0.84 - 0.12, r)));
	ALPHA = max(rim, 0.22 + 0.45 * inside);
}
