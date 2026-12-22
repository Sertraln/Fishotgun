// Terrain : herbe sur le plat, roche sur les pentes, sable au bord de l'eau.
// Reprend l'idée du matériau Blender d'Aurélien (mélange selon la pente),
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
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
// Mètres couverts par une répétition de texture.
uniform float tex_size = 5.0;
// Usure de l'herbe et distance à la rive (tools/bake_paths.gd), sur path_span mètres centrés sur l'origine.
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform float path_span = 341.0;
// Mosaïques de polygones : distance au bord, tirage, position du centre.
uniform sampler2D grass_mosaic : filter_nearest, repeat_enable;
uniform sampler2D dirt_mosaic : filter_nearest, repeat_enable;
// Distance à la rive et pente adoucie du sol (tools/bake_shore.gd), même cadrage que path_mask.
uniform sampler2D shore_map : filter_linear, repeat_disable;
// Sens de la descente (rouge = x, vert = z), même cadrage.
uniform sampler2D cliff_map : filter_linear, repeat_disable;
uniform float water_level = -0.333;
// Hauteur (en mètres) sous laquelle on met du sable.
uniform float sand_height = 0.4;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

const float MOSAIC = 5.0;    // mètres couverts par une mosaïque
const float TEXELS = 128.0;  // pixels d'une mosaïque

vec2 trail_at(vec2 px) {
	return texture(path_mask, px * MOSAIC / TEXELS / path_span + 0.5).rg;
}

// Pente du sol autour d'un point. Hors de la carte, celle de la facette.
float steep_at(vec2 px, float slope) {
	vec2 uv = px * MOSAIC / TEXELS / path_span + 0.5;
	vec2 side = abs(uv - 0.5);
	return max(side.x, side.y) > 0.495 ? slope : texture(shore_map, uv).a * 0.5;
}

const float STONE = 1.25;        // écart moyen entre deux pavés, en mètres
const float TIER = 2.7;           // hauteur d'un palier de couleur, en mètres
const float JOINT = 0.18;        // demi-largeur de la marge entre deux pavés, en mètres
const float ROCK_DENSITY = 25.6;  // pixels par mètre, comme l'herbe et la terre

// Tirage de trois nombres entre 0 et 1 pour une case du volume (entiers : identique sur toutes les cartes).
vec3 stone_draw(ivec3 cell) {
	uvec3 v = uvec3(cell + ivec3(4096)) * 1664525u + uvec3(1013904223u);
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	v ^= v >> uvec3(16u);
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	return vec3(v & uvec3(65535u)) / 65535.0;
}

// Centre d'un pavé (xyz, en cases) et sa taille (w).
vec4 stone_at(ivec3 cell) {
	vec3 d = stone_draw(cell);
	return vec4(vec3(cell) + 0.5 + (d - 0.5) * 0.78, 0.34 * fract(d.x * 7.0 + d.y * 13.0));
}

vec3 tier_color(float level) {
	int k = int(mod(level, 5.0));
	if (k == 0) { return vec3(0.536, 0.566, 0.632); }
	if (k == 1) { return vec3(0.582, 0.600, 0.650); }
	if (k == 2) { return vec3(0.542, 0.596, 0.642); }
	if (k == 3) { return vec3(0.568, 0.572, 0.648); }
	return vec3(0.622, 0.645, 0.682);
}

// Roche : pavés polygonaux en aplats, gris bleutés, sans ombre ni reflet.
// Les pierres remplissent un volume et la montagne les coupe : il n'y a pas de texture à projeter,
// donc pas de couture entre deux faces. Chaque pierre emboîte des polygones un peu plus foncés.
vec3 rock_color(vec3 p, vec3 n) {
	vec3 q = (floor(p * ROCK_DENSITY) + 0.5) / ROCK_DENSITY / STONE;
	ivec3 home = ivec3(floor(q));
	vec4 mine = vec4(0.0);
	ivec3 mine_cell = home;
	float best = 1e9;
	for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		ivec3 cell = home + ivec3(x, y, z);
		vec4 s = stone_at(cell);
		float d = dot(q - s.xyz, q - s.xyz) - s.w;
		if (d < best) {
			best = d;
			mine = s;
			mine_cell = cell;
		}
	}
	// Distance à la pierre voisine la plus proche, mesurée le long de la paroi.
	float edge = 9.0;
	for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		ivec3 cell = home + ivec3(x, y, z);
		if (cell == mine_cell) {
			continue;
		}
		vec4 s = stone_at(cell);
		vec3 way = s.xyz - mine.xyz;
		float far = length(way);
		float gap = (dot(q - s.xyz, q - s.xyz) - s.w - best) / (2.0 * far);
		float tilt = dot(way / far, n);
		edge = min(edge, gap / sqrt(max(1.0 - tilt * tilt, 0.12)));
	}
	edge *= STONE;
	vec3 draw = stone_draw(mine_cell + ivec3(57));
	// Paliers selon l'altitude de la pierre entière : la limite suit donc le bord des pavés.
	vec3 heart = mine.xyz * STONE;
	float high = heart.y + 0.5 * sin(heart.x * 0.13) + 0.5 * cos(heart.z * 0.11);
	vec3 col = tier_color(floor(high / TIER) + 50.0) * (0.985 + 0.03 * draw.x);
	float rim = JOINT + 0.07 + 0.05 * draw.y;
	if (edge < JOINT) {
		// Fond uni, le même partout : chaque pavé s'en détache.
		col = vec3(0.482, 0.503, 0.562);
	} else if (edge > rim + 0.10 && draw.z > 0.2) {
		col *= 0.905;
	} else if (edge > rim) {
		col *= 0.952;
	}
	return col;
}

// Sens de la paroi autour d'un point, sans les cassures des triangles.
vec3 wall_normal(vec3 p, vec3 n, float slope) {
	vec2 uv = p.xz / path_span + 0.5;
	vec2 side = abs(uv - 0.5);
	if (max(side.x, side.y) > 0.495) {
		return n;
	}
	float up = 1.0 - steep_at(p.xz / MOSAIC * TEXELS, slope);
	return vec3(normalize(texture(cliff_map, uv).rg - 0.502) * sqrt(max(1.0 - up * up, 0.0)), up).xzy;
}

// Terre battue : petites plaques polygonales disjointes sur un fond uni.
vec3 dirt_color(vec2 px, float worn) {
	// Quatre carrés de 5 m : nu, empreintes de lapin, gros cailloux, gravier.
	vec2 slab = floor(px / TEXELS);
	float draw = fract(sin(dot(slab, vec2(17.3, 59.1))) * 913.7);
	float kind = draw < 0.64 ? 0.0 : draw < 0.78 ? 1.0 : draw < 0.93 ? 2.0 : 3.0;
	vec4 m = texelFetch(dirt_mosaic, ivec2(mod(px, TEXELS) + vec2(kind * TEXELS, 0.0)), 0);
	float edge = m.r * 12.75;
	float pick = m.g;
	vec3 col = mix(vec3(0.60, 0.46, 0.30), vec3(0.72, 0.56, 0.37), smoothstep(0.35, 0.75, worn));
	float mark = floor(m.g * 255.0 + 0.5);
	if (mark > 254.5) {
		return col * 0.72; // empreinte
	} else if (mark > 253.5) {
		return vec3(0.66, 0.61, 0.56);
	} else if (mark > 252.5) {
		return vec3(0.83, 0.79, 0.72);
	} else if (mark > 251.5) {
		return vec3(0.61, 0.60, 0.61);
	} else if (mark > 250.5) {
		return col * 0.66; // ombre du caillou
	}
	float gap = 1.3 + 2.2 * fract(pick * 7.3);
	if (edge > gap) {
		vec3 plate = pick < 0.28 ? vec3(0.88, 0.86, 0.84) : pick < 0.52 ? vec3(1.10, 1.09, 1.06) : pick < 0.70 ? vec3(1.02, 0.92, 0.82) : pick < 0.90 ? vec3(0.95, 0.96, 0.92) : vec3(1.22, 1.21, 1.20);
		col *= plate;
	}
	return col;
}

// Herbe : polygones simples et espacés, à peine plus clairs que le fond. En s'approchant d'un chemin ou du sable, chaque polygone
// rétrécit d'un bloc, le sol apparaît dans les joints, puis il ne reste que des éclats isolés.
vec3 ground_mosaic(vec2 ground, vec3 tint, vec3 rock, float slope, float dist) {
	vec2 px = floor(ground / MOSAIC * TEXELS);
	vec4 m = texelFetch(grass_mosaic, ivec2(mod(px, TEXELS)), 0);
	float edge = m.r * 12.75;
	float pick = m.g;
	vec2 center = px + 0.5 + (m.ba * 255.0 - 128.0) / 4.0;
	vec2 heart = trail_at(center);
	vec2 here = trail_at(px + 0.5);
	float luck = fract(pick * 11.7) - 0.5;

	// Retrait du bord du polygone, en pixels.
	float path_wear = heart.r > 0.01 ? heart.r + luck * 0.50 * smoothstep(0.02, 0.25, heart.r) : 0.0;
	// Sur le chemin même, plus d'un éclat d'herbe sur deux disparaît tout à fait.
	if (heart.r > 0.40 && fract(pick * 23.3) < 0.58) {
		path_wear = 1.0;
	}
	float path_gap = 8.0 * smoothstep(0.14, 0.76, path_wear);
	float beach = 1.0 - clamp((heart.g * 8.0 + luck * 0.8 - 0.5) / 1.9, 0.0, 1.0);
	// Sur les pentes, l'herbe se défait de la même façon et découvre la roche.
	float steep = steep_at(center, slope) + luck * 0.10;
	float rock_gap = 9.0 * smoothstep(0.17, 0.36, steep);
	float gap = 0.05 + max(max(path_gap, 6.5 * beach), rock_gap);

	float show = 1.0 - 0.7 * smoothstep(26.0, 64.0, dist);
	vec3 joint = tint * mix(vec3(1.0), vec3(0.93, 0.965, 0.95), show);
	// Sous l'herbe usée : la terre, ou le sable près de l'eau.
	vec3 under = joint;
	if (steep_at(px + 0.5, slope) + luck * 0.05 > 0.20) {
		under = rock;
	} else if (here.r + luck * 0.16 > 0.16) {
		under = dirt_color(px, here.r);
	} else if (beach > 0.12) {
		under = mix(joint, vec3(0.93, 0.80, 0.55), 0.85);
	}
	if (edge <= gap) {
		// Ombre portée juste autour des polygones détachés.
		bool shade = path_gap > 1.0 && path_gap > 6.5 * beach && path_wear < 0.99 && edge > 0.0 && edge > gap - 1.2 && gap < 6.0;
		return shade ? under * vec3(0.74, 0.76, 0.80) : under;
	}
	vec3 paint = pick < 0.40 ? vec3(1.085, 1.06, 1.00) : pick < 0.68 ? vec3(1.045, 1.065, 1.03) : pick < 0.88 ? vec3(1.13, 1.085, 1.00) : vec3(1.19, 1.12, 0.99);
	return tint * mix(vec3(1.0), paint, show);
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
	vec3 grass = mix(vec3(.21,.55,.41),vec3(.52,.72,.40),.52+.10*meadow);
	// Les pavés demandent plus de calcul que l'herbe : seulement là où la pente peut en montrer.
	vec3 rock = vec3(0.54, 0.56, 0.61);
	if (max(steep_at(world_pos.xz / MOSAIC * TEXELS, slope), slope) > 0.10) {
		rock = rock_color(world_pos, wall_normal(world_pos, n, slope));
	}
	grass = ground_mosaic(world_pos.xz, grass, rock, slope, length(VERTEX));
	// Terre et herbe : couleurs plus franches, ombres un peu plus profondes.
	grass = mix(vec3(dot(grass, vec3(0.299, 0.587, 0.114))), grass, 1.05);
	grass = clamp((grass - 0.5) * 1.12 + 0.485, 0.0, 1.0);
	vec3 sand = mix(vec3(.89,.71,.46),vec3(1.,.92,.68),ds_texture(sand_tex,p/tex_size).r);
	// Sable mouillé contre l'eau : des plaques plus sombres qui rapetissent en montant.
	vec4 damp = texelFetch(dirt_mosaic, ivec2(mod(floor(world_pos.xz / MOSAIC * TEXELS), TEXELS)), 0);
	float dry = smoothstep(0.02, 0.17, world_pos.y - water_level + (fract(damp.g * 7.1) - 0.5) * 0.05);
	if (damp.r * 12.75 > 0.5 + 7.0 * dry || dry < 0.1) {
		sand *= vec3(0.80, 0.79, 0.82);
	}
	float shore = 1.-smoothstep(sand_height-.13,sand_height+.008,world_pos.y);
	vec3 col = mix(grass,sand,shore);
	col = mix(col, rock, step(0.36, steep_at(world_pos.xz / MOSAIC * TEXELS, slope)) * shore);
	float light = .8+.22*max(0.,dot(n,normalize(vec3(.56,1.,.25))));
	// Reflets roses et turquoise sur le parvis du casino.
	vec2 porch = p-marquee;
	porch.x=abs(porch.x);
	float pink=1.-smoothstep(.2,4.6,length(porch-vec2(2.7,.6)));
	float blue=1.-smoothstep(.3,3.8,length(porch-vec2(4.5,1.)));
	vec3 glow=vec3(.54,.075,.14)*pink+vec3(.0,.32,.38)*blue;
	ALBEDO = col*light*day_tint.rgb+glow*night_amount;
}
