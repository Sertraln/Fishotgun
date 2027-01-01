// Monde "en rouleau" façon Animal Crossing DS : le sol s'enroule vers l'horizon,
// comme si le village était posé sur un tronc. Effet purement visuel (la physique reste plate).
// Usage dans vertex() : POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);

// Force de la courbure (réglée dans les paramètres globaux du projet, 0 = monde plat).
global uniform float world_curve;

// Le lac miroir (scripts/mirror_lake.gd) a ses propres yeux, sous l'eau : un par colonne, et le cinquième dans la
// dernière ligne. Hauteur de son eau, vérifiée par tests/pays_run.gd.
global uniform mat4 mirror_eyes;
const float MIRROR_LEVEL = 4.666667;

bool in_mirror(mat4 inv_view) {
	vec3 cam = inv_view[3].xyz;
	if (cam.y >= MIRROR_LEVEL) {
		return false;
	}
	float near = distance(cam, vec3(mirror_eyes[0].w, mirror_eyes[1].w, mirror_eyes[2].w));
	for (int i = 0; i < 4; i++) {
		near = min(near, distance(cam, mirror_eyes[i].xyz));
	}
	return near < 0.01;
}

// Profondeur vue du miroir, pour un point à cette hauteur du monde enroulé : tout ce qui est sous l'eau tombe devant le
// plan proche, et ne cache pas le reflet.
float mirror_depth(float w, float height) {
	return w - 1.2 * (height - MIRROR_LEVEL);
}

vec3 curve_world(vec3 wp, mat4 inv_view) {
	vec3 cam = inv_view[3].xyz;
	vec2 fwd = -inv_view[2].xz;
	float l = length(fwd);
	fwd = l > 0.001 ? fwd / l : vec2(0.0, -1.0);
	// Distance devant la caméra, à plat : plus c'est loin, plus ça descend.
	float d = max(dot(wp.xz - cam.xz, fwd)-17.,0.);
	// Dans le miroir, ce qui est proche s'enroule à l'envers, pour coller au lac ; le lointain plonge sous l'horizon, comme en vrai.
	wp.y -= d * d * world_curve * (in_mirror(inv_view) ? 2.0 * smoothstep(40.0, 100.0, d) - 1.0 : 1.0);
	return wp;
}

vec4 curved_position(vec3 local, mat4 model, mat4 view, mat4 inv_view, mat4 proj) {
	vec3 wp = (model * vec4(local, 1.0)).xyz;
	if (IN_SHADOW_PASS) {
		// Vu du soleil, le monde reste plat : c'est aussi à plat que les ombres sont relues.
		return proj * view * vec4(wp, 1.0);
	}
	wp = curve_world(wp, inv_view);
	vec4 at = proj * view * vec4(wp, 1.0);
	if (in_mirror(inv_view)) {
		at.z = mirror_depth(at.w, wp.y);
	}
	return at;
}
