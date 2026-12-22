// Lueur verte que chaque luciole pose sur le sol ou sur l'eau, juste sous elle.
// Le terrain ne reçoit pas les lampes : on ajoute donc la lumière par-dessus.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never, blend_add;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/firefly_flight.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.50, 0.85, 0.22, 1.0);
uniform float radius = 1.5;
uniform float strength = 0.19;
varying float glow;

void vertex() {
	vec3 fly = flight(INSTANCE_CUSTOM);
	glow = brightness(beat(INSTANCE_CUSTOM));
	// La matrice de l'instance porte la pente du sol : la lueur reste posée dessus en se déplaçant.
	vec3 local = vec3(fly.x, 0.0, fly.z) + VERTEX * radius * INSTANCE_CUSTOM.w;
	vec3 wp = curve_world((MODEL_MATRIX * vec4(local, 1.0)).xyz, INV_VIEW_MATRIX);
	vec3 view = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
	// Légèrement avancée vers la caméra, pour ne pas être coupée par les bosses du terrain.
	vec4 ahead = PROJECTION_MATRIX * vec4(view * (1.0 - 0.3 / max(length(view), 0.6)), 1.0);
	POSITION.z = ahead.z / ahead.w * POSITION.w;
}

void fragment() {
	float edge = max(0.0, 1.0 - length(UV - 0.5) * 2.0);
	ALBEDO = tint.rgb * edge * edge * strength * glow;
}
