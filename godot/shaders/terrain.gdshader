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
uniform sampler2D rock_mosaic : filter_nearest, repeat_enable;
uniform float water_level = -0.333;
// Hauteur (en mètres) sous laquelle on met du sable.
uniform float sand_height = 0.4;

varying vec3 world_pos;
// Replat ou paroi, pareil pour tout le triangle : pas de scintillement entre les deux.
// Le sens des normales d'origine est incohérent, mais pas leur direction.
varying flat float ledge;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ledge = abs(normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL).y);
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

const float ROCK_TEXELS = 256.0;
const float ROCK_DENSITY = 25.6; // pixels par mètre, comme l'herbe et la terre

// Roche : pavés polygonaux en aplats, gris légèrement bleutés, sans ombre ni reflet.
// Chaque pierre emboîte deux ou trois polygones, de plus en plus foncés vers son centre.
// Ils sont posés à plat sur chaque paroi, dans le sens donné par cliff_map et arrondi à huit
// directions, pour que les pierres ne changent pas de sens sur chaque bosse.
vec3 rock_color(vec3 p, vec3 n, float flatness) {
	vec2 uv = p.xz / path_span + 0.5;
	vec2 side = abs(uv - 0.5);
	vec2 fall = max(side.x, side.y) > 0.495 ? n.xz : texture(cliff_map, uv).rg - 0.502;
	float turn = floor(atan(fall.y, fall.x) / (PI / 4.0) + 0.5);
	vec2 down = vec2(cos(turn * PI / 4.0), sin(turn * PI / 4.0));
	// Sur les replats, la hauteur ne varie plus : on suit la descente à plat.
	float along = flatness > 0.71 ? dot(p.xz, down) : -p.y;
	vec2 px = floor(vec2(dot(p.xz, vec2(-down.y, down.x)), along) * ROCK_DENSITY);
	vec4 m = texelFetch(rock_mosaic, ivec2(mod(px, ROCK_TEXELS)), 0);
	float edge = m.r * 25.5;
	float pick = m.g;
	vec3 col = vec3(0.415, 0.440, 0.500);
	if (edge > 0.05) {
		// Du bord (0) au centre (1) de la pierre.
		float depth = edge / (m.b * 25.5);
		float rim = 0.34 + 0.12 * fract(pick * 5.1);
		bool plain = m.b * 25.5 < 5.0 || fract(pick * 9.7) < 0.25;
		col = depth < rim ? vec3(0.590, 0.615, 0.670) : depth < rim + 0.30 || plain ? vec3(0.530, 0.555, 0.615) : vec3(0.475, 0.500, 0.565);
		col *= 0.97 + 0.06 * fract(pick * 3.3);
	}
	return col;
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
	vec3 rock = rock_color(world_pos, n, ledge);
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
