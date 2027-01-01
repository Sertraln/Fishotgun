// Un souffle de dessin animé : un ruban d'air qui monte en vrille dans le bocal, s'enroule, se défait et repart.
// La nappe : UV.x le long du ruban, UV.y sa largeur.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
uniform float phase = 0.0;
uniform float radius = 0.22;
uniform float low = -0.32;
uniform float high = 0.16;
uniform float turns = 1.7;
uniform float width = 0.075;
uniform float speed = 0.32;
uniform vec4 pale : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 deep : source_color = vec4(0.55, 0.80, 0.97, 1.0);
varying float along;
varying float life;
varying float across;

void vertex() {
	along = UV.x;
	across = UV.y * 2.0 - 1.0;
	life = fract(TIME * speed + phase);
	// La tête du ruban court devant, la queue la suit.
	float s = mix(-0.55, 1.0, life) + along * 0.55;
	float t = clamp(s, 0.0, 1.0);
	float a = (t * turns + phase * 3.0) * TAU + TIME * 0.6;
	// Il se resserre en bas et sous le col, et ondule.
	float r = radius * (0.35 + 0.65 * sin(PI * clamp(t * 0.92 + 0.10, 0.0, 1.0))) * (1.0 + 0.10 * sin(TIME * 3.0 + t * 9.0));
	float slim = smoothstep(0.0, 0.35, along) * smoothstep(1.0, 0.80, along);
	slim *= smoothstep(0.0, 0.24, s) * smoothstep(1.0, 0.76, s);
	vec3 c = vec3(cos(a) * r, mix(low, high, t) + 0.02 * sin(a * 2.0 + TIME * 2.0), sin(a) * r);
	VERTEX = c + vec3(cos(a) * 0.35, 0.94, sin(a) * 0.35) * across * width * 0.5 * slim;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	// Un filet qui court dedans, l'ombre dessous.
	float stripe = sin(across * 5.5 + along * 16.0 - TIME * 7.0);
	ALBEDO = across < -0.35 ? deep.rgb : stripe > 0.86 ? mix(pale.rgb, deep.rgb, 0.45) : pale.rgb;
}
