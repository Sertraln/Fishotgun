// Étincelles et fumée : petits carrés animés dans le shader (UV2.x = graine, UV2.y = 1 pour la fumée).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
uniform float phase = 0.0;
varying float life;
varying float smoke;
void vertex() {
	float t = TIME + phase;
	float s = UV2.x; smoke = UV2.y;
	life = fract(t * mix(0.42, 0.20, smoke) * (0.8 + 0.4 * fract(s * 7.3)) + s);
	float a = s * 39.0;
	vec3 o = vec3(cos(a), 0.0, sin(a)) * mix(0.32, 0.12, smoke) * (0.6 + life);
	o.x += 0.14 * sin(life * 6.0 + s * 20.0) + smoke * life * 0.45;
	o.y = mix(0.6 + life * 1.5, 1.5 + life * 1.5, smoke);
	float size = mix(0.036 * (1.0 - life * 0.6), 0.14 + 0.24 * life, smoke);
	vec3 wp = MODEL_MATRIX[3].xyz + o + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(wp, INV_VIEW_MATRIX), 1.0);
}
void fragment() {
	if (smoke > 0.5) {
		float r = length((floor(UV * 10.0) + 0.5) / 10.0 - 0.5) * 2.0;
		ALBEDO = vec3(0.72, 0.68, 0.70);
		ALPHA = (1.0 - smoothstep(0.45, 1.0, r)) * 0.22 * smoothstep(0.0, 0.2, life) * (1.0 - life);
	} else {
		ALBEDO = mix(vec3(1.0, 0.86, 0.4), vec3(1.0, 0.33, 0.1), life);
		ALPHA = 1.0 - smoothstep(0.6, 1.0, life);
	}
}
