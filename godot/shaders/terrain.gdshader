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
// Chemins : usure de l'herbe (outil tools/bake_paths.gd) sur toute la carte, et terre battue.
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap, repeat_enable;
// Côté de la carte couvert par path_mask, en mètres, centré sur l'origine.
uniform float path_span = 341.0;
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

float path_hash(vec2 c) {
	return fract(sin(dot(c, vec2(41.7, 289.3))) * 7341.3);
}

float path_patches(vec2 c) {
	vec2 i = floor(c);
	vec2 f = smoothstep(0.0, 1.0, fract(c));
	return mix(mix(path_hash(i), path_hash(i + vec2(1.0, 0.0)), f.x),
			mix(path_hash(i + vec2(0.0, 1.0)), path_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Herbe usée puis terre visible. Les bords sont découpés sur la grille de 64 texels du décor.
vec3 add_path(vec3 grass, vec2 ground, float dist) {
	vec2 cell = floor(ground / tex_size * 64.0);
	vec2 q = (cell + 0.5) / 64.0 * tex_size;
	float worn = texture(path_mask, q / path_span + 0.5).r;
	if (worn < 0.02) {
		return grass;
	}
	// Au loin, les bords se lissent pour ne pas scintiller.
	float near = 1.0 - smoothstep(16.0, 34.0, dist);
	worn += (path_patches(q * 1.35) - 0.5) * 0.5 + (path_hash(cell) - 0.5) * 0.16 * near;
	float soft = mix(0.09, 0.004, near);
	vec3 dry = mix(grass, vec3(0.74, 0.74, 0.40), 0.62);
	vec3 col = mix(grass, dry, smoothstep(0.17 - soft, 0.17 + soft, worn));
	vec3 dirt = ds_texture(path_tex, ground / tex_size).rgb;
	// Liseré sombre : l'épaisseur de l'herbe au bord de la terre.
	dirt *= mix(0.80, 1.0, smoothstep(0.52 - soft, 0.52 + soft, worn));
	return mix(col, dirt, smoothstep(0.46 - soft, 0.46 + soft, worn));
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
	vec3 grass = mix(vec3(.33,.66,.42),vec3(.69,.82,.39),.52+.19*meadow);
	// Feuilles par groupes de trois sur une maille décalée, à l'échelle du lapin.
	vec2 cell = p*1.14;
	cell.x+=.5*mod(floor(cell.y),2.);
	float seed = fract(sin(dot(floor(cell),vec2(57.34,13.66)))*4263.7);
	vec2 local = fract(cell)-.5 + .54*(vec2(seed,fract(seed*7.))-.5);
	float angle = seed*6.28;
	local = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*local;
	local.x = abs(local.x);
	float leaf = length(vec2((local.x-.066)*1.8,local.y+.09-local.x*.93));
	float dot_leaf = length((local-vec2(0.,-.13))*vec2(2.,1.));
	float mask = (1.-smoothstep(.05,.074,min(leaf,dot_leaf)))*smoothstep(.38,.43,seed);
	grass += vec3(.092,.086,.04)*mask*(1.-smoothstep(15.,29.,length(VERTEX)));
	grass = add_path(grass, world_pos.xz, length(VERTEX));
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
