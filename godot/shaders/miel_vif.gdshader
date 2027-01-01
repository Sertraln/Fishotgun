// Le miel de Byzzance (tools/byzzance.py, matière « miel ») : on voit au travers, il descend sans fin, et il goutte.
// COLOR.r : 0 ce qui coule, 0.5 ce qui dort (bocaux, flaques), 1 une goutte. Pour une goutte, COLOR.g : son rayon (x 0,5 m) ;
// COLOR.b : la hauteur de sa chute (x 16 m). UV : en mètres, autour et vers le bas.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_always;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
global uniform vec4 day_tint;
varying flat float kind;
varying vec3 at;

void vertex() {
	kind = COLOR.r;
	at = VERTEX;
	if (kind > 0.75) {
		float r = COLOR.g * 0.5;
		float fall = COLOR.b * 16.0;
		vec3 heart = VERTEX - NORMAL * r;
		// Chacune à son heure, d'après sa place.
		float luck = bruit_hash(floor(heart * 3.0) + floor(MODEL_MATRIX[3].xyz));
		float drop = sqrt(2.0 * fall / 7.0);
		float hang = 1.9 + 1.6 * luck;
		float t = fract(TIME / (hang + drop + 0.5) + luck) * (hang + drop + 0.5);
		vec3 size = vec3(1.0);
		float low = 0.0;
		if (t < hang) {
			// Elle enfle au bout de la coulure, puis s'étire.
			float k = t / hang;
			size = vec3(smoothstep(0.0, 0.8, k)) * vec3(1.0, 1.0 + 0.5 * smoothstep(0.7, 1.0, k), 1.0);
			low = r * 0.9 * k * k;
		} else if (t < hang + drop) {
			float s = t - hang;
			size = vec3(0.86, 1.35, 0.86);
			low = min(fall, r * 0.9 + 3.5 * s * s);
		} else {
			// Elle s'écrase, et disparaît dans le sol.
			float k = (t - hang - drop) / 0.5;
			size = vec3(1.0 + 1.2 * k, 0.35, 1.0 + 1.2 * k) * (1.0 - k * k);
			low = fall;
		}
		VERTEX = heart + NORMAL * r * size - vec3(0.0, low, 0.0);
	} else if (kind < 0.25) {
		// Des renflements glissent vers le bas.
		float wave = sin(UV.y * 5.2 - TIME * 1.5 + UV.x * 2.0) * 0.5 + 0.5;
		VERTEX += NORMAL * 0.022 * wave * wave;
	}
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float face = abs(dot(n, normalize(VIEW)));
	bool pool = kind > 0.25 && kind < 0.75 && (INV_VIEW_MATRIX * vec4(n, 0.0)).y > 0.55;
	// Du bord vers le milieu : un cerne brun, l'ambre, puis le clair où l'on voit au travers.
	vec3 col = face < 0.30 ? vec3(0.76, 0.38, 0.05) : face < 0.62 ? vec3(0.98, 0.62, 0.10) : vec3(1.0, 0.78, 0.22);
	float thick = face < 0.30 ? 0.94 : face < 0.62 ? 0.82 : 0.68;
	if (pool) {
		// Une flaque reste dorée, même rasante : son cerne vient de sa pente, pas du regard.
		float edge = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
		col = edge < 0.80 ? vec3(0.86, 0.53, 0.05) : edge < 0.95 ? vec3(1.0, 0.75, 0.15) : vec3(1.0, 0.86, 0.33);
		thick = edge < 0.80 ? 0.96 : edge < 0.95 ? 0.84 : 0.66;
	}
	if (kind < 0.75) {
		// De longues veines claires qui descendent, en gros pixels comme les autres matières.
		vec2 q = floor(UV * 34.0) / 34.0;
		float speed = kind < 0.25 ? 0.42 : 0.03;
		float vein = pool ? bruit(vec3(q * vec2(1.1, 1.5), TIME * 0.10)) : bruit(vec3(q.x * 7.0, q.y * 1.7 - TIME * speed, 3.0));
		if (vein > 0.64) {
			col = mix(col, vec3(1.0, 0.86, 0.42), 0.75);
			thick = min(1.0, thick + 0.12);
		} else if (vein < 0.26 && !pool) {
			col *= vec3(0.93, 0.84, 0.72);
			thick = min(1.0, thick + 0.08);
		}
		// Des bulles prises dedans : elles descendent avec lui, ou remontent dans un bocal.
		vec2 b = UV * 5.0 + vec2(0.0, kind < 0.25 ? -TIME * speed * 2.6 : TIME * 0.22);
		float luck = bruit_hash(vec3(floor(b), 5.0));
		float r = length(fract(b) - 0.5) / (0.10 + 0.16 * fract(luck * 31.0));
		if (luck > (pool ? 0.93 : 0.74) && r < 1.0) {
			col = r > 0.62 ? vec3(0.86, 0.46, 0.06) : vec3(1.0, 0.90, 0.56);
			thick = 0.88;
		}
		// Le ciel s'y couche en quelques larges reflets ronds.
		if (pool && bruit(vec3(q * 1.1, 8.0 + TIME * 0.08)) > 0.86) {
			col = vec3(1.0, 0.96, 0.74);
			thick = 0.92;
		}
	}
	// Un seul reflet franc, en haut à gauche de l'image.
	float shine = dot(n, normalize(vec3(-0.48, 0.52, 0.70)));
	if (shine > 0.955) {
		col = vec3(1.0, 0.98, 0.86);
		thick = 0.95;
	}
	// Écrites comme à l'écran, les teintes repassent en lumière.
	ALBEDO = pow(col, vec3(2.2)) * mix(vec3(1.0), day_tint.rgb, 0.75);
	ALPHA = thick;
}
