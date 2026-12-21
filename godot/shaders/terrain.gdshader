// Terrain : herbe sur le plat, roche sur les pentes, sable au bord de l'eau.
// Reprend l'idée du matériau Blender d'Aurélien (mélange selon la normale),
// sans avoir besoin d'une texture "bakée".
shader_type spatial;
// Le maillage d'origine a des normales incohérentes (environ un quart pointent vers le bas) :
// on recalcule une normale par facette, toujours orientée vers le ciel. Bonus : rendu "low poly".
render_mode cull_disabled, unshaded;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"

global uniform vec4 day_tint;
global uniform float night_amount;
uniform vec2 marquee = vec2(-12.,-23.);
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
// Mètres couverts par une répétition de texture.
uniform float tex_size = 5.0;
// Pente (0 = plat, 1 = vertical) à partir de laquelle la roche apparaît.
uniform float rock_slope = 0.45;
// Plan de pose des tuiles de chemin (tools/bake_paths.gd), lu au pixel près puis lissé, et les 24 tuiles.
uniform sampler2D path_plan : filter_nearest, repeat_disable;
uniform sampler2D path_corners : filter_linear, repeat_disable;
uniform sampler2D path_tiles : source_color, filter_nearest, repeat_disable;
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
	vec3 x = ds_texture(tex, p.zy / tex_size).rgb;
	vec3 y = ds_texture(tex, p.xz / tex_size).rgb;
	vec3 z = ds_texture(tex, p.xy / tex_size).rgb;
	return x * w.x + y * w.y + z * w.z;
}

const float TILE = 2.5;     // mètres
const float TEXELS = 64.0;  // pixels par tuile
const float CELLS = 140.0;  // tuiles sur un côté du plan

float grass_dice(vec2 c, float salt) {
	// Le tirage se répète tous les 16 motifs (10 m), comme une grande tuile.
	c = mod(c, 16.0);
	return fract(sin(dot(c, vec2(12.71, 78.23)) + salt * 37.7) * 4375.85);
}

// Herbe en écailles de poisson, en quinconce sur des cases de 16 pixels. Chacune a sa taille, sa teinte
// et un léger décalage. Elles rapetissent, deviennent de petits carrés puis disparaissent vers la terre,
// le sable et la roche, pendant que l'herbe jaunit au bord des chemins.
vec3 grass_scales(vec2 ground, vec3 tint, float slope, float dist) {
	vec2 px = floor(ground / TILE * TEXELS);
	vec4 here = texture(path_corners, ((px + 0.5) / TEXELS + CELLS * 0.5 + 0.5) / CELLS);
	// Herbe usée : trois paliers, bords mouchetés.
	float grain = fract(sin(dot(px, vec2(41.7, 289.3))) * 7341.3);
	float worn = floor(clamp(here.g * 4.6 - 0.5 + (grain - 0.5) * 0.8, 0.0, 2.99)) / 2.0;
	tint = mix(tint, vec3(0.74, 0.74, 0.40), worn * 0.42);

	float row = floor(px.y / 16.0);
	float shift = mod(row, 2.0) * 8.0;
	float column = floor((px.x + shift) / 16.0);
	vec2 id = vec2(column, row);
	vec2 center = vec2(column * 16.0 + 8.0 - shift, row * 16.0 + 8.0);
	vec4 around = texture(path_corners, (center / TEXELS + CELLS * 0.5 + 0.5) / CELLS);
	center += floor(vec2(grass_dice(id, 1.0), grass_dice(id, 2.0)) * 5.0) - 2.0;
	float room = clamp((0.68 - around.g) / 0.62, 0.0, 1.0);
	room = min(room, clamp((around.b - 0.08) / 0.45, 0.0, 1.0));
	room = min(room, 1.0 - smoothstep(0.10, 0.30, slope));
	float pick = grass_dice(id, 3.0);
	float size = floor(room * (4.9 + 2.2 * pick) + 0.4);
	vec2 l = px + 0.5 - center;
	vec2 a = abs(l);
	bool inside = max(a.x, a.y) < size && (size < 3.0 || dot(a, a) < size * size + 1.0);
	bool belly = inside && size >= 3.0 && dot(l + vec2(0.0, 2.0), l + vec2(0.0, 2.0)) > size * size;
	bool back = inside && size >= 4.0 && dot(l - vec2(0.0, 2.0), l - vec2(0.0, 2.0)) > size * size;

	vec3 col = tint * (0.95 + 0.035 * step(0.7, grain));
	// Quatre teintes d'écailles : vert tendre, vert frais, vert bleuté, jaune-vert.
	float hue = grass_dice(id, 4.0);
	vec3 paint = hue < 0.4 ? vec3(1.07, 1.05, 1.00) : hue < 0.65 ? vec3(1.00, 1.03, 0.97) : hue < 0.85 ? vec3(0.88, 0.95, 1.00) : vec3(1.20, 1.11, 0.98);
	if (inside) {
		col = tint * paint;
	}
	if (belly) {
		col = tint * paint * vec3(1.12, 1.09, 1.02);
	}
	if (back) {
		col = tint * paint * vec3(0.90, 0.94, 0.95);
	}
	return mix(tint, col, 1.0 - 0.8 * smoothstep(24.0, 60.0, dist));
}

// Pose la tuile de chemin, tournée par quarts de tour.
vec3 add_path(vec3 grass, vec2 ground) {
	vec2 at = ground / TILE + CELLS * 0.5;
	ivec2 cell = ivec2(floor(at));
	if (cell.x < 0 || cell.y < 0 || cell.x >= int(CELLS) || cell.y >= int(CELLS)) {
		return grass;
	}
	int code = int(texelFetch(path_plan, cell, 0).r * 255.0 + 0.5);
	if (code == 0) {
		return grass;
	}
	vec2 uv = (floor(fract(at) * TEXELS) + 0.5) / TEXELS;
	for (int i = 0; i < code % 4; i++) {
		uv = vec2(uv.y, 1.0 - uv.x);
	}
	int tile = code / 4 - 1;
	vec4 dirt = texelFetch(path_tiles, ivec2((vec2(float(tile % 8), float(tile / 8)) + uv) * TEXELS), 0);
	return dirt.a > 0.5 ? dirt.rgb : grass;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	if (n.y < 0.0) {
		n = -n;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	// Rendu DS : les motifs procéduraux de l'herbe suivent la même grille de gros texels.
	vec2 p = ds_snap(world_pos.xz / tex_size) * tex_size;
	float meadow = sin(p.x*.43) + cos(p.y*.54+sin(p.x*.58)) + sin(p.y*.92+p.x*.78)*.42;
	vec3 grass = mix(vec3(.33,.66,.42),vec3(.69,.82,.39),.52+.10*meadow);
	grass = grass_scales(world_pos.xz, grass, slope, length(VERTEX));
	grass = add_path(grass, world_pos.xz);
	vec3 rock = mix(vec3(.38,.39,.45), vec3(.73,.67,.59), triplanar(rock_tex,world_pos,n).r);
	vec3 sand = mix(vec3(.89,.71,.46),vec3(1.,.92,.68),ds_texture(sand_tex,p/tex_size).r);
	float shore = 1.-smoothstep(sand_height-.13,sand_height+.008,world_pos.y);
	vec3 col = mix(grass,sand,shore);
	col=mix(col,rock,smoothstep(rock_slope-.18,rock_slope+.06,slope));
	float light = .8+.22*max(0.,dot(n,normalize(vec3(.56,1.,.25))));
	// Reflets roses et turquoise sur le parvis du casino.
	vec2 porch = p-marquee;
	porch.x=abs(porch.x);
	float pink=1.-smoothstep(.2,4.6,length(porch-vec2(2.7,.6)));
	float blue=1.-smoothstep(.3,3.8,length(porch-vec2(4.5,1.)));
	vec3 glow=vec3(.54,.075,.14)*pink+vec3(.0,.32,.38)*blue;
	ALBEDO = col*light*day_tint.rgb+glow*night_amount;
}
