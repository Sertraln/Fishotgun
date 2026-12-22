// Lucioles : on ne voit que leur lumière, un point clair entouré d'un halo,
// dessinés en gros pixels et en paliers de lumière, comme un sprite.
// La lumière s'ajoute au décor et n'en masque qu'une petite part, pour rester verte au-dessus de l'eau bleue.
// Une instance = une luciole.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/firefly_flight.gdshaderinc"
uniform vec4 core_tint : source_color = vec4(0.93, 1.0, 0.80, 1.0);
uniform vec4 halo_tint : source_color = vec4(0.62, 0.95, 0.26, 1.0);
// Rayon du halo, en mètres.
uniform float radius = 0.55;
uniform float halo_strength = 0.5;
// Nombre de gros pixels sur la largeur du halo (impair, pour garder un pixel au centre).
uniform float grain = 23.0;
// Nombre de paliers de lumière du halo.
uniform float levels = 8.0;
varying float glow;

void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz + flight(INSTANCE_CUSTOM);
	float b = beat(INSTANCE_CUSTOM);
	glow = brightness(b);
	float size = radius * INSTANCE_CUSTOM.w * mix(0.8, 1.0, b);
	wp = curve_world(wp, INV_VIEW_MATRIX);
	vec3 view = (VIEW_MATRIX * vec4(wp, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
	// Profondeur avancée d'un rayon : le halo n'est pas coupé net par le sol ou l'herbe.
	vec4 ahead = PROJECTION_MATRIX * vec4(view * (1.0 - size / max(length(view), size * 2.0)), 1.0);
	POSITION.z = ahead.z / ahead.w * POSITION.w;
}

void fragment() {
	vec2 cell = floor(UV * grain) - floor(grain * 0.5);
	float r = length(cell) / (grain * 0.5);
	float edge = max(0.0, 1.0 - r);
	// Paliers calculés après le clignotement : les anneaux s'élargissent et se resserrent.
	float halo = round(edge * edge * glow * levels) / levels * halo_strength;
	// Coeur : un pixel clair, une croix puis des coins de plus en plus doux.
	float off = length(cell);
	float core = (off < 0.5 ? 1.0 : off < 1.2 ? 0.7 : off < 1.5 ? 0.3 : 0.0) * glow;
	ALBEDO = halo_tint.rgb * halo + core_tint.rgb * core * 0.7;
	ALPHA = clamp(halo * 0.9 + core * 0.3, 0.0, 1.0);
}
