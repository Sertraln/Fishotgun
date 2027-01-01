// Ce qui laisse voir le lapin : les sapins, les fleurs de la Ruche et leur contour s'effacent en trame entre la caméra et lui.
// Une colonne par joueur ; les absents attendent très loin sous la carte.
global uniform mat4 player_focus;

bool veiled(vec3 at, mat4 view, vec2 pixel) {
	// Ce qui frôle la caméra boucherait la moitié de l'écran : il s'efface aussi.
	float near = smoothstep(1.6, 4.0, length(at));
	if (near < 1.0 && dither_at(ivec2(pixel)) > max(near, 0.10)) {
		return true;
	}
	for (int i = 0; i < 4; i++) {
		vec3 rabbit = (view * player_focus[i]).xyz;
		float t = dot(at, rabbit) / dot(rabbit, rabbit);
		if (t > 0.0 && t < 0.95) {
			float solid = smoothstep(1.0, 2.1, length(at / t - rabbit));
			// Trame à la taille des gros pixels de l'écran.
			if (dither_at(ivec2(pixel)) > max(solid, 0.16)) {
				return true;
			}
		}
	}
	return false;
}

// Les hautes herbes : le vent les couche un peu, et elles s'écartent devant un lapin. « at » dans le repère du modèle.
vec3 parted(vec3 at, mat4 model, float clock) {
	vec3 root = model[3].xyz;
	float high = max(at.y, 0.0);
	vec2 lean = vec2(0.045, 0.028) * sin(clock * 1.5 + root.x * 0.31 + root.z * 0.23) * high;
	for (int i = 0; i < 4; i++) {
		vec2 off = root.xz - player_focus[i].xz;
		float far = length(off);
		lean += off / max(far, 0.05) * (1.0 - smoothstep(0.25, 1.35, far)) * 0.42 * high;
	}
	return at + transpose(mat3(model)) * vec3(lean.x, -0.25 * length(lean), lean.y) / dot(model[0].xyz, model[0].xyz);
}
