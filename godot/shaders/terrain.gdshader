// Terrain : herbe sur le plat, roche sur les pentes, sable au bord de l'eau.
// Reprend l'idée du matériau Blender d'Aurélien (mélange selon la pente),
// sans avoir besoin d'une texture "bakée".
shader_type spatial;
// Le maillage d'origine a des normales incohérentes (environ un quart pointent vers le bas) :
// on recalcule une normale par facette, toujours orientée vers le ciel. Bonus : rendu "low poly".
render_mode cull_disabled, unshaded;

#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/ds_tex.gdshaderinc"
#include "res://shaders/swell.gdshaderinc"

global uniform vec4 day_tint;
global uniform float night_amount;
uniform vec2 marquee = vec2(-12.,-23.);
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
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
// Pierres de la roche et cases où les trouver (tools/bake_stones.gd).
uniform highp sampler2D stones : filter_nearest, repeat_disable;
uniform highp sampler2D stone_cells : filter_nearest, repeat_disable;
// Pavés, et surfaces à paver (centre et demi-côtés, en mètres).
uniform sampler2D paving_mosaic : filter_nearest, repeat_enable;
uniform vec4 paved[5];
uniform float water_level = -0.333;
// Hauteur (en mètres) sous laquelle on met du sable.
uniform float sand_height = 0.4;

// Plateau volcanique (scripts/volcano.gd) : la couleur des sommets donne la cendre et la lave.
uniform bool volcanic = false;
// Banquise (scripts/glacier.gd) : la couleur des sommets donne la neige et la glace.
uniform bool snowy = false;

// Le volcan va sauter (scripts/boss/antre.gd) : x = force, y = temps ; il se gonfle, se tasse et tremble autour de son sommet.
uniform vec2 throb = vec2(0.0);
uniform vec2 throb_at = vec2(0.0);

varying vec3 world_pos;

void vertex() {
	if (throb.x != 0.0) {
		float near = 1.0 - smoothstep(14.0, 27.0, length(VERTEX.xz - throb_at));
		float tall = max(VERTEX.y - 9.0, 0.0);
		float beat = sin(throb.y * 11.0);
		VERTEX.y += throb.x * near * tall * (0.055 * beat + 0.02 * sin(throb.y * 47.0));
		VERTEX.xz += throb.x * near * ((VERTEX.xz - throb_at) * -0.045 * beat + vec2(sin(throb.y * 53.0), cos(throb.y * 61.0)) * 0.16);
	}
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

const float ROCK_DENSITY = 18.0; // pixels par mètre : des blocs de 0,5 à 4 m
const vec3 ROCK_GREY = vec3(0.515, 0.505, 0.555);
const vec3 ROCK_FAWN = vec3(0.585, 0.545, 0.525);

// Couches de pierre larges et ondulées : gris violet, puis beige.
vec3 rock_layer(vec3 p) {
	return sin(p.y * 0.9 + 1.3 * sin(p.x * 0.11) + 1.1 * cos(p.z * 0.13)) < 0.0 ? ROCK_GREY : ROCK_FAWN;
}

// Roche : gros et petits blocs irréguliers semés sur un fond proche, à peine plus sombre.
// Chacun est posé à plat sur la paroi (tools/bake_stones.gd) : il n'y a pas de texture à projeter,
// donc pas de couture entre deux faces.
vec3 rock_color(vec3 p) {
	ivec2 spot = ivec2(floor(p.xz)) + textureSize(stone_cells, 0) / 2;
	vec4 near = texelFetch(stone_cells, spot, 0);
	for (int i = 0; i < 4; i++) {
		int id = int(near[i] + 0.5) - 1;
		if (id < 0) {
			break;
		}
		int row = textureSize(stones, 0).x / 5;
		ivec2 at = ivec2(id % row * 5, id / row);
		vec4 heart = texelFetch(stones, at, 0);
		vec3 n = texelFetch(stones, at + ivec2(1, 0), 0).xyz;
		vec3 off = p - heart.xyz;
		if (dot(off, off) > 12.0 || abs(dot(off, n)) > 1.0) {
			continue;
		}
		// Position sur le bloc, en gros pixels alignés sur l'horizontale.
		vec3 u = abs(n.y) > 0.9999 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x));
		vec2 q = (floor(vec2(dot(off, u), dot(off, cross(n, u))) * ROCK_DENSITY) + 0.5) / ROCK_DENSITY;
		// Distance au côté le plus proche, et sens de ce côté.
		float edge = 9.0;
		float rise = 0.0;
		for (int k = 2; k < 5; k++) {
			vec4 feet = texelFetch(stones, at + ivec2(k, 0), 0);
			vec2 a = normalize(feet.xy);
			vec2 b = normalize(feet.zw);
			float da = length(feet.xy) - dot(q, a);
			float db = length(feet.zw) - dot(q, b);
			if (da < edge) { edge = da; rise = a.y; }
			if (db < edge) { edge = db; rise = b.y; }
		}
		if (edge < 0.0) {
			continue;
		}
		// La teinte se lit au centre : un bloc n'est jamais coupé par une couche.
		vec3 col = rock_layer(heart.xyz);
		col *= heart.w < 0.3 ? 1.05 : heart.w < 0.6 ? 1.09 : heart.w < 0.85 ? 1.14 : 1.21;
		if (edge < 0.09) {
			col *= rise > 0.25 ? 1.07 : rise < -0.25 ? 0.93 : 1.0;
		}
		return col;
	}
	return rock_layer(p);
}

// Distance au bord de la surface pavée la plus proche, en mètres (positive à l'intérieur).
float paved_at(vec2 at) {
	float best = -99.0;
	for (int i = 0; i < 5; i++) {
		if (paved[i].w == 0.0) {
			best = max(best, paved[i].z - length(at - paved[i].xy));
			continue;
		}
		vec2 d = abs(at - paved[i].xy) - paved[i].zw + 0.8;
		best = max(best, 0.8 - length(max(d, 0.0)) - min(max(d.x, d.y), 0.0));
	}
	return best;
}

// Sols pavés sous les bâtiments : pierres serrées en aplats gris bleuté, faites de polygones
// emboîtés de plus en plus foncés. Au bord, les pavés s'espacent, rapetissent, puis laissent le sol.
vec3 paving(vec2 ground, vec3 under) {
	if (paved_at(ground) < -1.5) {
		return under;
	}
	vec2 px = floor(ground / MOSAIC * TEXELS);
	vec4 m = texelFetch(paving_mosaic, ivec2(mod(px, 256.0)), 0);
	float edge = m.r * 25.5;
	int mark = int(m.g * 255.0 + 0.5);
	float pick = float(mark / 16) / 16.0;
	vec2 center = px + 0.5 + (m.ba * 255.0 - 128.0) / 2.0;
	float inside = paved_at(center * MOSAIC / TEXELS) + (pick - 0.5) * 1.1;
	float gap = 0.05 + 5.0 * (1.0 - smoothstep(-0.1, 0.6, inside));
	if (inside < -0.1 || edge < gap) {
		return inside > 0.45 ? vec3(0.415, 0.440, 0.500) : under;
	}
	// Du bord (0) au centre (1) du pavé.
	float depth = edge / float(mark % 16);
	float rim = 0.34 + 0.12 * fract(pick * 5.1);
	vec3 col = depth < rim ? vec3(0.590, 0.615, 0.670) : depth < rim + 0.30 ? vec3(0.530, 0.555, 0.615) : vec3(0.475, 0.500, 0.565);
	return col * (0.97 + 0.06 * fract(pick * 3.3));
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

// Sol brûlé : plaques de basalte sombres, étirées en colonnes sur les parois. La cendre gagne
// la prairie polygone par polygone, et la lave luit dans les joints des coulées.
vec3 scorched(vec3 p, vec3 n, float ash, float lava, float worn, vec3 meadow, out vec3 glow) {
	vec3 side = abs(n);
	vec2 at = side.y > 0.72 ? p.xz : (side.x > side.z ? p.zy : p.xy) * vec2(1.0, 0.45);
	vec4 m = texelFetch(grass_mosaic, ivec2(mod(floor(at / MOSAIC * TEXELS), TEXELS)), 0);
	float edge = m.r * 12.75;
	float luck = fract(m.g * 11.7);
	glow = vec3(0.0);
	if (luck > ash * 1.3 - 0.15) {
		return meadow;
	}
	vec3 col = mix(vec3(0.235, 0.205, 0.235), vec3(0.33, 0.265, 0.26), luck);
	col *= side.y > 0.72 ? 1.12 : 0.86 + 0.2 * step(0.5, fract(luck * 5.3));
	if (edge < 0.7) {
		col *= 0.68;
	}
	// Le chemin tassé reste lisible sur la cendre.
	col = mix(col, vec3(0.50, 0.41, 0.36) * (0.92 + 0.16 * luck), smoothstep(0.2, 0.5, worn));
	float pulse = 0.5 + 0.5 * sin(TIME * 0.9 + luck * 17.0 + p.y * 0.5);
	if (lava > 0.12 && (edge < 0.7 + 7.0 * lava || lava > 0.9)) {
		float heat = clamp(lava + 0.25 * pulse - 0.04 * edge, 0.0, 1.0);
		glow = heat < 0.42 ? vec3(0.62, 0.12, 0.06) : heat < 0.75 ? vec3(0.95, 0.33, 0.07) : vec3(1.0, 0.68, 0.18);
		col = vec3(0.0);
	}
	return col;
}

// Neige : grandes plaques presque blanches, bleutées dans les joints. Elle gagne la prairie polygone par polygone,
// laisse voir la roche sur les parois raides, et se tasse sur les chemins. Au bord de l'eau : de la glace.
vec3 snowed(vec3 p, vec3 n, float snow, float ice, float worn, vec3 meadow) {
	vec3 side = abs(n);
	vec2 at = side.y > 0.72 ? p.xz : (side.x > side.z ? p.zy : p.xy) * vec2(1.0, 0.8);
	vec4 m = texelFetch(grass_mosaic, ivec2(mod(floor(at / MOSAIC * TEXELS), TEXELS)), 0);
	float edge = m.r * 12.75;
	float luck = fract(m.g * 11.7);
	if (luck > snow * 1.3 - 0.15) {
		return meadow;
	}
	vec3 col = mix(vec3(0.875, 0.925, 0.985), vec3(0.965, 0.985, 1.0), luck);
	if (edge < 0.7) {
		col *= vec3(0.93, 0.96, 0.985);
	}
	// La neige tient sur les replats : plus c'est raide, plus il y a de roche bleue.
	// En haut des montagnes, elle s'accroche à presque tout.
	if (side.y < 0.80 - 0.16 * luck - 0.42 * smoothstep(9.0, 21.0, p.y + 5.0 * luck)) {
		col = mix(vec3(0.40, 0.47, 0.62), vec3(0.52, 0.59, 0.72), fract(luck * 5.3)) * (edge < 0.7 ? 0.80 : 1.0);
	}
	col = mix(col, mix(vec3(0.60, 0.82, 0.92), vec3(0.76, 0.92, 0.97), luck) * (edge < 0.7 ? 0.94 : 1.0), ice);
	return mix(col, vec3(0.70, 0.77, 0.88) * (0.94 + 0.12 * luck), 0.9 * smoothstep(0.22, 0.45, worn));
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
	// Les pierres : seulement là où la pente peut en montrer.
	vec3 rock = ROCK_GREY;
	if (max(steep_at(world_pos.xz / MOSAIC * TEXELS, slope), slope) > 0.10) {
		rock = rock_color(world_pos);
	}
	grass = ground_mosaic(world_pos.xz, grass, rock, slope, length(VERTEX));
	grass = paving(world_pos.xz, grass);
	// Terre et herbe : couleurs plus franches, ombres un peu plus profondes.
	grass = mix(vec3(dot(grass, vec3(0.299, 0.587, 0.114))), grass, 1.05);
	grass = clamp((grass - 0.5) * 1.12 + 0.485, 0.0, 1.0);
	vec3 sand = mix(vec3(.89,.71,.46),vec3(1.,.92,.68),crisp(sand_tex,p/tex_size).r);
	// Sable mouillé : des plaques plus sombres qui rapetissent en montant. Foncées quand la vague
	// vient de les quitter, elles s'éclaircissent d'un rien, une à une, jusqu'à la suivante.
	vec4 damp = texelFetch(dirt_mosaic, ivec2(mod(floor(world_pos.xz / MOSAIC * TEXELS), TEXELS)), 0);
	float dry = smoothstep(SWELL, SWELL + 0.13, world_pos.y - water_level + (fract(damp.g * 7.1) - 0.5) * 0.05);
	if (damp.r * 12.75 > 0.5 + 7.0 * dry || dry < 0.1) {
		float age = since_wave(world_pos.xz, world_pos.y - water_level);
		age = clamp(floor(age * 8.0 + fract(damp.g * 5.3)) / 8.0, 0.0, 1.0);
		sand *= mix(vec3(0.74, 0.73, 0.77), vec3(0.86, 0.85, 0.87), age);
	}
	float shore = 1.-smoothstep(sand_height-.13,sand_height+.008,world_pos.y);
	vec3 col = mix(grass,sand,shore);
	col = mix(col, rock, step(0.36, steep_at(world_pos.xz / MOSAIC * TEXELS, slope)) * shore);
	vec3 fire = vec3(0.0);
	if (volcanic) {
		vec2 trail = texture(path_mask, world_pos.xz / path_span + 0.5).rg;
		bool beach = shore > 0.5 && trail.g * 8.0 < 2.5 && world_pos.y > water_level - 1.3;
		// Sous le niveau du lac d'en haut, tout n'est pas une plage : les falaises gardent leur roche.
		vec3 bare = beach ? sand * mix(vec3(1.0), vec3(0.34, 0.31, 0.36), COLOR.r) : slope > 0.22 ? rock : grass;
		col = beach ? bare : scorched(world_pos, n, COLOR.r, COLOR.g, trail.r, bare, fire);
	}
	if (snowy) {
		col = snowed(world_pos, n, COLOR.r, COLOR.g, texture(path_mask, world_pos.xz / path_span + 0.5).r, slope > 0.22 ? rock : grass);
	}
	float light = .8+.22*max(0.,dot(n,normalize(vec3(.56,1.,.25))));
	// Reflets violets et dorés sur le parvis du casino.
	vec2 porch = p-marquee;
	porch.x=abs(porch.x);
	float pink=1.-smoothstep(.2,4.6,length(porch-vec2(2.7,.6)));
	float blue=1.-smoothstep(.3,3.8,length(porch-vec2(4.5,1.)));
	vec3 glow=vec3(.40,.24,.06)*pink+vec3(.24,.10,.42)*blue;
	ALBEDO = col*light*day_tint.rgb+glow*night_amount+fire;
}
