// L'écholocation (scripts/echo.gd) : une feuille noire devant chaque caméra. Une onde de son la traverse ; là où elle
// passe, le décor apparaît en noir et blanc, puis il n'en reste que les contours, et plus rien.
// Tout est déduit de l'image et de sa profondeur : n'importe quel décor marche, sans matière spéciale.
// Du moins cher au plus cher : un pixel qu'aucune onde n'éclaire s'arrête après une seule lecture.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D seen : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
// Une onde par case : d'où elle part, et jusqu'où elle est arrivée. Seules les « count » premières comptent.
uniform vec4 waves[8];
uniform int count = 0;
// En mètres derrière le front : ce qui reste du décor, puis des contours. Et la portée du son.
uniform float trail = 5.0;
uniform float linger = 14.0;
uniform float range = 46.0;
// Les puits de jour : leur pied, et de 0 à 1 ce qu'ils éclairent (0 : on ne les voit pas d'ici).
uniform vec4 wells[4];
// Le souffle de chaque joueur, de 0 à 1.
uniform vec4 breath = vec4(1.0);
global uniform float world_curve;
global uniform float night_amount;
global uniform mat4 player_focus;

// Plus faible, on ne le verrait pas.
const float FAINT = 0.012;

// Le point vu par ce pixel, depuis la caméra.
vec3 spot(vec2 uv, float z, mat4 inv_proj) {
	vec4 at = inv_proj * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
	return at.xyz / at.w;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ivec2 px = ivec2(SCREEN_UV * vec2(textureSize(depth, 0)));
	float c = texelFetch(depth, px, 0).r;
	// Rien au loin : le noir.
	if (c > 0.00001) {
		vec3 here = spot(SCREEN_UV, c, INV_PROJECTION_MATRIX);
		vec3 at = (INV_VIEW_MATRIX * vec4(here, 1.0)).xyz;
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		// Le monde, une fois déroulé (curve.gdshaderinc).
		vec2 fwd = normalize(-INV_VIEW_MATRIX[2].xz + vec2(0.0, -0.00001));
		float d = max(dot(at.xz - INV_VIEW_MATRIX[3].xz, fwd) - 17.0, 0.0);
		at.y += d * d * world_curve;

		// Ce que chaque onde donne au plus au décor, aux contours et à son front ; la plus forte pour le décor donne le relief.
		float body = 0.0;
		float line = 0.0;
		float front = 0.0;
		vec3 from = vec3(0.0, 1.0, 0.0);
		for (int i = 0; i < count; i++) {
			vec3 way = waves[i].xyz - at;
			float far = length(way);
			float behind = waves[i].w - far;
			if (behind < 0.0 || far > range) {
				continue;
			}
			float reach = 1.0 - smoothstep(0.55, 1.0, far / range);
			float fill = reach * exp(-behind / trail);
			if (fill > body) {
				body = fill;
				from = way / max(far, 0.001);
			}
			line = max(line, reach * exp(-behind / linger));
			front = max(front, reach * (1.0 - smoothstep(0.2, 1.9, behind)));
		}
		// L'argent luit après l'onde ; le lapin, non.
		float shine = line;
		// Chacun devine son lapin : un trait net quand il est prêt, presque rien tant qu'il reprend son souffle.
		for (int i = 0; i < 4; i++) {
			vec3 gap = at - player_focus[i].xyz;
			if (dot(gap, gap) < 2.89) {
				line = max(line, breath[i] < 1.0 ? 0.045 : 0.55);
				shine = 0.0;
			}
		}
		if (line > FAINT) {
			ivec2 last = textureSize(depth, 0) - 1;
			float l = texelFetch(depth, max(px - ivec2(1, 0), ivec2(0)), 0).r;
			float r = texelFetch(depth, min(px + ivec2(1, 0), last), 0).r;
			float u = texelFetch(depth, max(px - ivec2(0, 1), ivec2(0)), 0).r;
			float b = texelFetch(depth, min(px + ivec2(0, 1), last), 0).r;
			vec2 step_uv = 1.0 / vec2(last + 1);
			// Sur une face plate, la profondeur enregistrée varie tout droit : le moindre pli est une arête.
			vec2 fold = vec2(2.0 * c - l - r, 2.0 * c - u - b) / (c * 2.0 * step_uv.y / abs(PROJECTION_MATRIX[1][1]));
			// Au bord d'un objet, seul son côté porte le trait : jamais ce qui est derrière, sinon il est double.
			fold = mix(fold, min(-fold, 4.0) * step(-4.0, fold), step(fold, vec2(0.0)));
			float lit = max(line * smoothstep(1.0, 2.2, max(fold.x, fold.y)), front * 0.75);
			if (max(body, shine) > FAINT) {
				// Le côté le plus proche de chaque axe : la face ne se mélange pas avec celle de derrière.
				vec2 way_x = abs(r - c) < abs(c - l) ? vec2(1.0, r) : vec2(-1.0, l);
				vec2 way_y = abs(b - c) < abs(c - u) ? vec2(1.0, b) : vec2(-1.0, u);
				vec3 side = spot(SCREEN_UV + vec2(step_uv.x * way_x.x, 0.0), way_x.y, INV_PROJECTION_MATRIX) - here;
				vec3 up = spot(SCREEN_UV + vec2(0.0, step_uv.y * way_y.x), way_y.y, INV_PROJECTION_MATRIX) - here;
				vec3 face = normalize(cross(side, up) + vec3(0.0, 0.0000001, 0.0));
				vec3 toward = mat3(VIEW_MATRIX) * from;
				// La nuit du dehors ne change rien ici.
				float grey = pow(dot(textureLod(seen, SCREEN_UV, 0.0).rgb, vec3(0.30, 0.59, 0.11)) * mix(1.0, 2.6, night_amount) * 1.7, 0.85);
				lit = max(lit, body * grey * (0.55 + 0.75 * abs(dot(face, toward))));
				// L'argent garde l'éclat du son un instant de plus que la pierre.
				lit = max(lit, shine * grey * smoothstep(0.66, 0.90, grey));
			}
			ALBEDO = vec3(min(lit, 1.0));
		}
		for (int i = 0; i < 4; i++) {
			vec4 well = wells[i];
			if (well.w <= 0.0) {
				continue;
			}
			// Ce que le jour touche au pied du puits : ses vraies couleurs, de plus en plus sombres en s'éloignant.
			vec2 off = at.xz - well.xz;
			float gap = length(off);
			if (gap < 11.0) {
				vec3 side = spot(SCREEN_UV + vec2(1.0 / vec2(textureSize(depth, 0)).x, 0.0), texelFetch(depth, px + ivec2(1, 0), 0).r, INV_PROJECTION_MATRIX) - here;
				vec3 up = spot(SCREEN_UV + vec2(0.0, 1.0 / vec2(textureSize(depth, 0)).y), texelFetch(depth, px + ivec2(0, 1), 0).r, INV_PROJECTION_MATRIX) - here;
				vec3 face = normalize(cross(side, up) + vec3(0.0, 0.0000001, 0.0));
				vec3 toward = mat3(VIEW_MATRIX) * normalize(well.xyz + vec3(0.0, 5.0, 0.0) - at);
				float glow = (exp(-gap * gap / 9.0) + 0.42 * exp(-gap / 3.2)) * (0.35 + 0.65 * abs(dot(face, toward)));
				ALBEDO = max(ALBEDO, textureLod(seen, SCREEN_UV, 0.0).rgb * mix(1.0, 2.0, night_amount) * vec3(1.0, 0.94, 0.82) * min(glow, 1.0) * 0.85 * well.w);
			}
			// Le rayon lui-même, dans la poussière : là où le regard passe au plus près du milieu du puits.
			vec2 way = at.xz - eye.xz;
			float t = clamp(dot(well.xz - eye.xz, way) / max(dot(way, way), 0.0001), 0.0, 1.0);
			vec3 near = mix(eye, at, t);
			float rise = near.y - well.y;
			float wide = 1.55 - rise * 0.045;
			float miss = distance(near.xz, well.xz) / wide;
			float beam = exp(-miss * miss * 1.6) * smoothstep(-0.4, 1.0, rise) * mix(0.55, 1.0, smoothstep(0.0, 9.0, rise));
			ALBEDO += vec3(0.86, 0.90, 0.86) * beam * 0.24 * well.w;
		}
	}
}
