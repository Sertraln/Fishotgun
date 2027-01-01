// L'image d'une plante lointaine (scripts/flore.gd, tools/bake_flore.gd) : debout, tournée vers la caméra, elle montre celui de
// ses huit côtés qu'on verrait, et prend la lumière comme la vraie grâce à son relief.
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

#include "res://shaders/curve.gdshaderinc"

global uniform vec4 day_tint;
global uniform float outlines;
uniform sampler2D look : source_color, filter_nearest_mipmap, repeat_disable;
// Le relief, vu de face ; transparent là où passe le contour.
uniform sampler2D relief : source_color, filter_nearest_mipmap, repeat_disable;
uniform float rows = 1.0;
// Par plante : bas, hauteur, montrée à partir de, jusqu'à.
uniform vec4 frames[48];
const float SIDES = 8.0;
const float ASPECT = 0.75;

varying flat vec3 side;
varying flat vec3 front;

void vertex() {
	int row = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 size = frames[row];
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 way = INV_VIEW_MATRIX[3].xyz - root;
	way.y = 0.0;
	float far = length(way);
	front = way / max(far, 0.001);
	side = vec3(front.z, 0.0, -front.x);
	vec3 seen = transpose(mat3(MODEL_MATRIX)) * front;
	float turn = floor(mod(atan(seen.x, seen.z) / TAU * SIDES + 0.5, SIDES));
	vec2 at = vec2(VERTEX.x, VERTEX.y + 0.5);
	// Au bout, elle rentre dans le sol au lieu de disparaître d'un coup.
	float grown = far < size.z ? 0.0 : 1.0 - smoothstep(size.w * 0.86, size.w, far);
	float tall = size.y * grown * length(MODEL_MATRIX[1].xyz);
	vec3 wp = root + side * at.x * size.y * ASPECT * grown * length(MODEL_MATRIX[0].xyz) + vec3(0.0, size.x * grown + at.y * tall, 0.0);
	UV = (vec2(turn, float(row)) + vec2(UV.x, UV.y)) / vec2(SIDES, rows);
	POSITION = grown > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(curve_world(wp, INV_VIEW_MATRIX), 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec4 c = texture(look, UV);
	vec4 bump = texture(relief, UV);
	if (c.a < 0.5 || (bump.a < 0.5 && outlines < 0.5)) {
		discard;
	}
	vec3 n = normalize(bump.rgb * 2.0 - 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(side * n.x + vec3(0.0, n.y, 0.0) + front * n.z, 0.0)).xyz);
	ROUGHNESS = 1.0;
	if (bump.a < 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.051, 0.039, 0.047) * day_tint.rgb * day_tint.rgb;
	} else {
		ALBEDO = c.rgb * (0.93 - 0.13 * smoothstep(0.55, 1.0, 1.0 - abs(n.z)));
	}
}

// Les deux tons de toon_object.gdshader.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = LIGHT_IS_DIRECTIONAL ? mix(0.1, 1.0, step(0.16, ndl)) : mix(0.55, 1.0, smoothstep(-0.05, 0.12, ndl)) * ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band / PI;
}
