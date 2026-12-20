// Terrain : herbe sur le plat, roche sur les pentes, sable au bord de l'eau.
// Reprend l'idée du matériau Blender d'Aurélien (mélange selon la normale),
// sans avoir besoin d'une texture "bakée".
shader_type spatial;
// Le maillage d'origine a des normales incohérentes (environ un quart pointent vers le bas) :
// on recalcule une normale par facette, toujours orientée vers le ciel. Bonus : rendu "low poly".
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
// Mètres couverts par une répétition de texture.
uniform float tex_size = 6.0;
// Pente (0 = plat, 1 = vertical) à partir de laquelle la roche apparaît.
uniform float rock_slope = 0.45;
// Hauteur (en mètres) sous laquelle on met du sable.
uniform float sand_height = 0.4;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	float tuft = texture(grass_tex, world_pos.xz / 4.0).g;
	float shade = sin(world_pos.x * 0.39) + cos(world_pos.z * 0.41 + sin(world_pos.x * 0.7));
	vec3 grass = mix(vec3(0.39,0.58,0.42), vec3(0.73,0.76,0.39), 0.4 + 0.32 * step(0.0, shade) + 0.22 * tuft);
	grass *= 0.89 + tuft * 0.17;
	vec3 rock = mix(vec3(0.21,0.32,0.45), vec3(0.61,0.73,0.72), triplanar(rock_tex, world_pos, n).r);
	vec3 sand = mix(vec3(0.84,0.55,0.28), vec3(1.0,0.92,0.68), texture(sand_tex, world_pos.xz / tex_size).r);
	vec3 col = grass;
	col = mix(col, sand, 1.0 - step(sand_height, world_pos.y));
	col = mix(col, rock, step(rock_slope, slope));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
#include "res://shaders/print.gdshaderinc"
