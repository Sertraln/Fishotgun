// L'éclat du monocle du Don (epilogue.gd). « sweep » : le reflet qui traverse le verre ; sinon une étoile
// à quatre branches, en gros pixels, toujours face à la caméra.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
uniform bool star = true;
// Reflet : d'un bord à l'autre du verre (0 à 1). Étoile : sa taille (0 à 1).
uniform float at = 0.0;
uniform float turn = 0.0;

// Une étoile à quatre branches creusées : 1 au bord.
float rays(vec2 p, float reach) {
	vec2 q = sqrt(abs(p) / max(reach, 0.001));
	return q.x + q.y;
}

void vertex() {
	if (star) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float grid = star ? 54.0 : 20.0;
	vec2 p = (floor(UV * grid) + 0.5) / grid * 2.0 - 1.0;
	if (star) {
		float c = cos(turn);
		float s = sin(turn);
		p = mat2(vec2(c, s), vec2(-s, c)) * p;
		vec2 d = vec2(p.x + p.y, p.x - p.y) * 0.7071;
		float edge = min(rays(p, at), rays(d, at * 0.40));
		float halo = length(p) / max(at, 0.001);
		if (edge < 0.76 || halo < 0.13) {
			ALBEDO = vec3(1.0);
		} else if (edge < 1.0) {
			ALBEDO = vec3(1.0, 0.80, 0.30);
		} else if (halo < 0.42) {
			ALBEDO = vec3(1.0, 0.72, 0.28);
			ALPHA = halo < 0.30 ? 0.45 : 0.22;
		} else {
			discard;
		}
	} else {
		float band = (p.x - p.y) * 0.7071 - mix(-1.6, 1.6, at);
		if (length(p) > 1.0 || !(abs(band) < 0.30 || abs(band + 0.55) < 0.10)) {
			discard;
		}
		ALBEDO = vec3(1.0);
		ALPHA = 0.92;
	}
}
