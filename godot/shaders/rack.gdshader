// Fond des vignettes d'armes, un par arme, du plus humble au plus prestigieux : le potager, le chantier de
// fouilles, les bulles, les abysses, la nacre, puis l'or de la carpe. Tramé, en gros pixels ; le cadre aussi monte en gamme.
shader_type canvas_item;
#include "res://shaders/dither.gdshaderinc"
// Rang de l'arme dans Weapons.LIST.
uniform int rank = 0;
uniform vec2 side = vec2(100.0);
uniform float grain = 3.0;
// Pas encore à nous : le décor s'éteint à moitié derrière l'ombre de l'arme.
uniform bool locked = false;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

// Quatre tons, du plus sombre au plus clair, mélangés à la trame.
vec3 ramp(float v, float d, vec3 a, vec3 b, vec3 c, vec3 e) {
	float k = floor(clamp(v, 0.0, 0.999) * 3.0 + d);
	return k < 1.0 ? a : k < 2.0 ? b : k < 3.0 ? c : e;
}

// Une étincelle en croix, qui s'allume de temps en temps.
float spark(vec2 cell, float each, float t) {
	vec2 box = floor(cell / each);
	vec2 at = floor(vec2(hash(box), hash(box + 7.0)) * (each - 4.0)) + 2.0;
	vec2 off = abs(cell - box * each - at);
	float lit = fract(hash(box + 3.0) + t * 0.45);
	return lit < 0.22 && off.x + off.y < (lit > 0.06 && lit < 0.16 ? 2.5 : 1.5) && min(off.x, off.y) < 0.5 ? 1.0 : 0.0;
}

void fragment() {
	vec2 cell = floor(UV * side / grain);
	vec2 grid = floor(side / grain);
	vec2 p = (cell + 0.5) / grid;
	vec2 q = (p - vec2(0.5, 0.52)) * vec2(side.x / side.y, 1.0);
	float d = dither_at(ivec2(cell));
	float t = floor(TIME * 12.0) / 12.0;
	vec3 o;
	vec3 frame;
	if (rank == 0) {
		// Un bout de potager : ciel pâle, terre en sillons. Rien ne bouge.
		o = ramp(1.0 - p.y * 1.1, d, vec3(0.86, 0.72, 0.47), vec3(0.93, 0.81, 0.57), vec3(0.96, 0.87, 0.67), vec3(0.98, 0.92, 0.76));
		float row = (p.y - 0.70) * 14.0;
		if (row > 0.0) {
			o = fract(row) < 0.45 ? vec3(0.46, 0.29, 0.17) : vec3(0.60, 0.40, 0.23);
		} else if (row > -1.3 && mod(cell.x, 9.0) < 5.0 && abs(mod(cell.x, 9.0) - 2.0) <= 2.0 && row > -0.35 - 0.45 * abs(mod(cell.x, 9.0) - 2.0)) {
			o = vec3(0.42, 0.62, 0.28);
		}
		frame = vec3(0.52, 0.34, 0.20);
	} else if (rank == 1) {
		// Un chantier de fouilles : des couches de terre cuite, et les cousins de l'arc encore pris dedans. Rien ne bouge.
		float fold = p.y * 5.2 + 0.30 * sin(q.x * 3.2) + 0.12 * sin(q.x * 9.0);
		float layer = floor(fold);
		o = ramp(0.20 + 0.60 * hash(vec2(layer, 4.0)) + 0.16 * fract(fold), d, vec3(0.45, 0.24, 0.20), vec3(0.60, 0.34, 0.25), vec3(0.72, 0.45, 0.31), vec3(0.82, 0.57, 0.39));
		o *= fract(fold) < 0.10 ? 0.82 : 1.0;
		o = hash(cell + 9.0) > 0.988 ? vec3(0.88, 0.66, 0.46) : o;
		for (int i = 0; i < 3; i++) {
			// Une tête ronde, une arête, quatre côtes et une queue.
			vec2 at = floor(grid * (i == 0 ? vec2(0.20, 0.24) : i == 1 ? vec2(0.80, 0.80) : vec2(0.84, 0.18)));
			vec2 b = (cell - at) * vec2(i == 1 ? -1.0 : 1.0, 1.0);
			bool bone = length(b - vec2(7.0, 0.0)) < 3.2 && length(b - vec2(8.0, -1.0)) > 0.9;
			bone = bone || (abs(b.y) < 0.5 && b.x > -8.0 && b.x < 6.0);
			bone = bone || (b.x > -6.0 && b.x < 4.0 && mod(b.x + abs(b.y) * 0.5 + 0.25, 3.0) < 1.0 && abs(b.y) < 1.5 + 0.35 * (b.x + 6.0));
			bone = bone || (b.x <= -7.0 && b.x > -11.0 && abs(b.y) < -b.x - 6.0 && abs(b.y) > -b.x - 9.0);
			o = bone ? mix(o, vec3(0.97, 0.86, 0.68), 0.60) : o;
		}
		frame = vec3(0.72, 0.50, 0.30);
	} else if (rank == 2) {
		// Des bulles qui montent dans l'eau claire.
		o = ramp(1.05 - p.y * 0.95, d, vec3(0.12, 0.42, 0.55), vec3(0.20, 0.60, 0.68), vec3(0.42, 0.79, 0.80), vec3(0.74, 0.93, 0.87));
		for (int i = 0; i < 11; i++) {
			float n = float(i);
			float r = 1.6 + floor(hash(vec2(n, 2.0)) * 4.0);
			vec2 at = floor(vec2(hash(vec2(n, 1.0)) * grid.x + 1.5 * sin(t * 1.4 + n), grid.y + 6.0 - mod(t * (3.0 + 4.0 * hash(vec2(n, 3.0))) + hash(vec2(n, 4.0)) * 60.0, grid.y + 12.0)));
			float far = length(cell - at);
			o = far < r - 0.9 ? mix(o, vec3(0.86, 0.98, 0.96), 0.25) : far < r + 0.1 ? vec3(0.90, 0.99, 0.96) : o;
		}
		frame = vec3(0.62, 0.70, 0.72);
	} else if (rank == 3) {
		// Au fond, entre deux mâchoires : la lumière tombe de très haut.
		float shaft = 0.5 + 0.5 * sin((q.x - q.y * 0.35) * 9.0 + 0.7 * sin(t * 0.4));
		o = ramp(0.95 - p.y * 0.85 + 0.28 * shaft * (1.0 - p.y) - 0.35 * abs(q.x) + 0.16, d, vec3(0.03, 0.07, 0.20), vec3(0.07, 0.19, 0.40), vec3(0.17, 0.43, 0.65), vec3(0.62, 0.86, 0.94));
		vec2 dust = vec2(cell.x + floor(t * 1.5), cell.y - floor(t * 2.0));
		o = hash(dust) > 0.988 ? vec3(0.70, 0.90, 0.95) : o;
		float tooth = abs(mod(cell.x, 8.0) - 3.5) / 4.0;
		float bite = 1.0 + floor(grid.y * 0.13);
		float gum = min(cell.y, grid.y - 1.0 - cell.y);
		o = gum < 3.0 ? vec3(0.62, 0.20, 0.28) : gum < 3.0 + bite * (1.0 - tooth) ? vec3(0.94, 0.95, 0.90) : o;
		frame = vec3(0.80, 0.87, 0.92);
	} else if (rank == 4) {
		// L'intérieur d'une coquille : des côtes en éventail, et des reflets qui changent de couleur.
		vec2 fan = (p - vec2(0.5, 1.25)) * vec2(side.x / side.y, 1.0);
		float rib = atan(fan.x, -fan.y) * 13.0;
		float far = length(fan);
		float sheen = fract(far * 0.9 + 0.10 * sin(rib * 0.8) - t * 0.10);
		vec3 hue = sheen < 0.25 ? vec3(1.0, 0.78, 0.88) : sheen < 0.5 ? vec3(0.84, 0.76, 1.0) : sheen < 0.75 ? vec3(0.72, 0.93, 0.95) : vec3(1.0, 0.93, 0.80);
		float curve = 0.5 + 0.5 * cos(rib * 2.0);
		o = ramp(curve * 0.75 + 0.32 - 0.25 * length(q), d, hue * vec3(0.50, 0.42, 0.62), hue * vec3(0.76, 0.70, 0.84), hue, mix(hue, vec3(1.0), 0.65));
		o = mix(o, vec3(1.0), spark(cell, 15.0, t));
		frame = vec3(1.0, 0.90, 0.95);
	} else {
		// Les écailles de la carpe, en or sur rouge, et derrière elle une gloire sombre : l'arme est dorée, le fond non.
		vec2 tile = vec2(14.0, 7.0);
		float ring = 9.0;
		for (int k = 1; k >= 0; k--) {
			float line = floor(cell.y / tile.y) + float(k);
			vec2 mid = vec2((floor((cell.x - mod(line, 2.0) * 7.0) / tile.x) + 0.5) * tile.x + mod(line, 2.0) * 7.0, line * tile.y);
			float r = length(cell + 0.5 - mid);
			ring = r < 7.6 ? r : ring;
		}
		vec3 scale = ring > 6.4 ? vec3(0.95, 0.66, 0.20) : ring > 4.6 ? vec3(0.78, 0.20, 0.12) : vec3(0.55, 0.07, 0.10);
		float ray = sin(atan(q.y, q.x) * 14.0 + t * 0.5) > 0.0 ? 0.30 : 0.0;
		float glory = 1.18 - length(q * vec2(0.85, 1.25)) * 1.75 + ray;
		o = glory > 0.36 + d * 0.22 ? ramp(glory * 0.95 - 0.25, d, vec3(0.24, 0.04, 0.10), vec3(0.38, 0.06, 0.13), vec3(0.58, 0.12, 0.15), vec3(0.80, 0.30, 0.18)) : scale;
		o = mix(o, vec3(1.0, 1.0, 0.92), spark(cell, 13.0, t));
		// Un reflet balaie le cadre.
		frame = fract((cell.x + cell.y) * 0.012 - t * 0.35) > 0.93 ? vec3(1.0, 1.0, 0.90) : vec3(1.0, 0.80, 0.26);
	}
	if (locked) {
		o = mix(o, vec3(dot(o, vec3(0.30, 0.55, 0.15))), 0.35) * vec3(0.80, 0.82, 0.90);
		frame *= 0.72;
	}
	// Coins rabotés, trait noir, et le cadre : il s'épaissit aux deux derniers rangs.
	vec2 edge = min(cell, grid - 1.0 - cell);
	if (edge.x + edge.y < 2.0) {
		discard;
	}
	float rim = min(edge.x, edge.y);
	float thick = rank == 5 ? 4.0 : rank == 4 ? 3.0 : 2.0;
	o = rim < 1.0 ? vec3(0.05, 0.04, 0.05) : rim < thick ? (rank == 5 && rim == 2.0 ? vec3(0.56, 0.12, 0.08) : frame) : o;
	COLOR = vec4(o, 1.0);
}
