// Monde "en rouleau" façon Animal Crossing DS : le sol s'enroule vers l'horizon,
// comme si le village était posé sur un tronc. Effet purement visuel (la physique reste plate).
// Usage dans vertex() : POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);

// Force de la courbure (réglée dans les paramètres globaux du projet, 0 = monde plat).
global uniform float world_curve;

vec3 curve_world(vec3 wp, mat4 inv_view) {
	vec3 cam = inv_view[3].xyz;
	vec2 fwd = -inv_view[2].xz;
	float l = length(fwd);
	fwd = l > 0.001 ? fwd / l : vec2(0.0, -1.0);
	// Distance devant la caméra, à plat : plus c'est loin, plus ça descend.
	float d = max(dot(wp.xz - cam.xz, fwd)-17.,0.);
	wp.y -= d * d * world_curve;
	return wp;
}

vec4 curved_position(vec3 local, mat4 model, mat4 view, mat4 inv_view, mat4 proj) {
	vec3 wp = (model * vec4(local, 1.0)).xyz;
	if (IN_SHADOW_PASS) {
		// Vu du soleil, le monde reste plat : c'est aussi à plat que les ombres sont relues.
		return proj * view * vec4(wp, 1.0);
	}
	return proj * view * vec4(curve_world(wp, inv_view), 1.0);
}
