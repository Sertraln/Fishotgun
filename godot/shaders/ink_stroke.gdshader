// Croix du Lapinodex tracée par la plume du Don : chaque pixel d'encre n'apparaît
// qu'au passage de la pointe. drawn : 0 rien, 1 premier trait fini, 2 les deux.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
global uniform vec4 day_tint;
uniform sampler2D ink : source_color, filter_nearest;
uniform float drawn = 0.0;
// Départ (xy) et arrivée (zw) de chaque trait, dans l'image (0 à 1, y vers le bas).
uniform vec4 first;
uniform vec4 second;

vec2 along(vec2 p, vec4 line) {
	vec2 way = line.zw - line.xy;
	float t = clamp(dot(p - line.xy, way) / dot(way, way), 0.0, 1.0);
	return vec2(t, length(p - line.xy - way * t));
}

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 px = vec2(textureSize(ink, 0));
	vec2 at = (floor(UV * px) + 0.5) / px;
	vec4 c = texture(ink, at);
	vec2 a = along(at * px, first * px.xyxy);
	vec2 b = along(at * px, second * px.xyxy);
	float when = a.y < b.y || a.y < 6.0 ? a.x : 1.0 + b.x;
	if (c.a < 0.5 || when >= drawn) {
		discard;
	}
	// L'encre brille un instant derrière la plume.
	ALBEDO = mix(c.rgb, vec3(1.0, 0.55, 0.45), 0.35 * (1.0 - smoothstep(0.0, 0.22, drawn - when))) * day_tint.rgb;
}
