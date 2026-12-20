// Terrain : herbe sur le plat, roche sur les pentes, sable au bord de l'eau.
// Reprend l'idée du matériau Blender d'Aurélien (mélange selon la normale),
// sans avoir besoin d'une texture "bakée".
shader_type spatial;
// Le maillage d'origine a des normales incohérentes (environ un quart pointent vers le bas) :
// on recalcule une normale par facette, toujours orientée vers le ciel. Bonus : rendu "low poly".
render_mode cull_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
// Mètres couverts par une répétition de texture.
uniform float tex_size = 5.0;
// Pente (0 = plat, 1 = vertical) à partir de laquelle la roche apparaît.
uniform float rock_slope = 0.45;
// Hauteur (en mètres) sous laquelle on met du sable.
uniform float sand_height = 0.4;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

vec3 triplanar(sampler2D tex, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 x = texture(tex, p.zy / tex_size).rgb;
	vec3 y = texture(tex, p.xz / tex_size).rgb;
	vec3 z = texture(tex, p.xy / tex_size).rgb;
	return x * w.x + y * w.y + z * w.z;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	if (n.y < 0.0) {
		n = -n;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	vec3 grass = triplanar(grass_tex, world_pos, n);
	vec3 rock = triplanar(rock_tex, world_pos, n);
	vec3 sand = triplanar(sand_tex, world_pos, n);
	vec3 col = grass;
	col = mix(col, sand, 1.0 - step(sand_height, world_pos.y));
	col = mix(col, rock, step(rock_slope, slope));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
