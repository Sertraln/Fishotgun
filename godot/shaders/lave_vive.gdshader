// La lave du brasier de Scarabourg (tools/scarabourg.py, matière « lave ») : des croûtes qui dérivent, des joints brûlants, et
// des bulles qui gonflent puis crèvent. COLOR.r : 0 la nappe, 1 une bulle ; COLOR.g : la graine de la bulle, COLOR.b : son rayon
// (x 0,5 m) ; UV : son pied. La nappe est centrée sur le modèle, à la hauteur LEVEL.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
// Le Croque-Magma la boit : elle faiblit et se fige (scripts/cendres.gd).
global uniform float soot;
const float LEVEL = 0.56;
varying vec3 at;
varying float puff;
varying flat float kind;

void vertex() {
	kind = COLOR.r;
	at = VERTEX;
	puff = 0.0;
	if (kind > 0.5) {
		float t = fract(TIME * (0.26 + 0.16 * COLOR.g) * (1.0 - 0.8 * soot) + COLOR.g * 7.3);
		// Elle gonfle, tremble, s'aplatit d'un coup, puis attend.
		float grow = smoothstep(0.0, 0.62, t);
		float shake = 1.0 + 0.06 * sin(TIME * 21.0) * smoothstep(0.45, 0.62, t);
		float burst = smoothstep(0.66, 0.74, t);
		puff = burst;
		vec3 foot = vec3(UV.x, LEVEL, UV.y);
		vec3 off = VERTEX - foot;
		off *= grow * shake * vec3(1.0 + 0.7 * burst, 1.0 - 0.94 * burst, 1.0 + 0.7 * burst) * (1.0 - smoothstep(0.74, 0.86, t));
		VERTEX = foot + off;
	} else {
		VERTEX.y += (0.045 * sin(at.x * 3.1 + TIME * 1.3) + 0.035 * sin(at.z * 3.7 - TIME * 1.7)) * (1.0 - 0.8 * soot);
	}
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 col;
	float flow = TIME * (1.0 - 0.85 * soot);
	if (kind > 0.5) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		col = puff > 0.3 ? vec3(1.0, 0.90, 0.52) : n.y > 0.80 ? vec3(1.0, 0.86, 0.40) : n.y > 0.42 ? vec3(1.0, 0.66, 0.20) : vec3(0.98, 0.42, 0.12);
		if (dot(normalize(NORMAL), normalize(vec3(-0.45, 0.6, 0.66))) > 0.94) {
			col = vec3(1.0, 0.97, 0.80);
		}
	} else {
		// Tout tourne d'un bloc, lentement : tourner plus vite au milieu étirerait les croûtes sans fin.
		float a = 0.11 * flow;
		vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * at.xz;
		p = floor(p * 30.0) / 30.0;
		p += 0.10 * vec2(bruit(vec3(p * 3.0, flow * 0.25)), bruit(vec3(p * 3.0 + 9.0, flow * 0.25)));
		vec2 cell = floor(p * 2.3);
		float near = 9.0;
		float next = 9.0;
		float luck = 0.0;
		for (int x = -1; x <= 1; x++) {
			for (int y = -1; y <= 1; y++) {
				vec2 c = cell + vec2(float(x), float(y));
				float h = bruit_hash(vec3(c, 1.0));
				vec2 q = c + 0.5 + 0.38 * vec2(sin(flow * 0.5 + h * 6.28), cos(flow * 0.43 + h * 17.0));
				float d = length(q - p * 2.3);
				if (d < near) {
					next = near;
					near = d;
					luck = h;
				} else {
					next = min(next, d);
				}
			}
		}
		float joint = next - near;
		float heat = bruit(vec3(p * 2.2, flow * 0.5));
		// Une croûte sur deux, bordée de rouge ; le reste bout à nu.
		float rim = min(joint - 0.12, 0.62 - near);
		if (luck > 0.50 && rim > 0.0) {
			col = rim < 0.08 ? vec3(0.90, 0.30, 0.10) : rim < 0.17 ? vec3(0.64, 0.19, 0.11) : vec3(0.46, 0.16, 0.13);
		} else {
			col = joint < 0.10 || heat > 0.66 ? vec3(1.0, 0.86, 0.38) : heat > 0.42 ? vec3(1.0, 0.62, 0.18) : vec3(0.96, 0.40, 0.12);
		}
	}
	ALBEDO = pow(col, vec3(2.2)) * mix(vec3(1.0), vec3(0.36, 0.27, 0.30), soot);
}
