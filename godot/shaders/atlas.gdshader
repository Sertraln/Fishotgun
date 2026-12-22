// Carte des lacs : grise tant qu'on n'a pas pêché là, puis les couleurs se répandent depuis
// le lac en gros pixels, avec la même trame que les sapins qui s'effacent devant le lapin.
shader_type canvas_item;
#include "res://shaders/dither.gdshaderinc"
uniform sampler2D areas : filter_nearest;
// Par zone (lacs, puis village) : de 0 = inconnue à 1 = découverte, et centre du lac en UV.
uniform float seen[10];
uniform vec2 heart[10];
// Nombre de gros pixels sur la largeur de la carte.
uniform float blocks = 114.0;
// La même chose pour les alentours, dessinés à travers une image « wide » fois plus large.
uniform float wide = 3.52;
// Minimap : chaque gros pixel prend une vraie couleur du terrain, sans mélange.
uniform bool crisp = false;
varying float span;

void vertex() {
	span = COLOR.a < 0.9 ? wide : 1.0;
	COLOR.a = 1.0;
}

void fragment() {
	if (crisp && span < 1.5) {
		// Parmi les 4 pixels de l'atlas sous ce gros pixel, celui qui ressemble le plus à leur moyenne.
		ivec2 size = textureSize(TEXTURE, 0);
		ivec2 at = ivec2(floor(UV * vec2(size) + 0.01));
		vec3 found[4];
		vec3 mean = vec3(0.0);
		for (int i = 0; i < 4; i++) {
			found[i] = texelFetch(TEXTURE, clamp(at + ivec2(i % 2 - 1, i / 2 - 1), ivec2(0), size - 1), 0).rgb;
			mean += found[i] / 4.0;
		}
		vec3 best = found[0];
		for (int i = 0; i < 4; i++) {
			if (distance(found[i], mean) < distance(best, mean)) {
				best = found[i];
			}
		}
		COLOR.rgb = best;
	}
	vec2 cell = floor(((UV - 0.5) * span + 0.5) * blocks);
	vec2 mid = (cell + 0.5) / blocks;
	int id = clamp(int(texture(areas, clamp(mid, 0.001, 0.999)).r * 255.0 / 25.0 + 0.5), 0, 9);
	float far = min(length(mid - heart[id]) * 3.8, 1.0);
	float front = seen[id] * 1.45 - far - 0.42 * dither_at(abs(ivec2(cell)));
	// Loin des lacs, rien n'est secret : le gris se défait en gros pixels et laisse voir le relief.
	vec2 past = max(abs(mid - 0.5) - 0.5, 0.0);
	bool wild = length(past) * 9.0 > 0.05 + dither_at(abs(ivec2(cell)));
	float light = dot(COLOR.rgb, vec3(0.30, 0.55, 0.15));
	if (front <= 0.0 && seen[id] < 1.0 && !wild) {
		COLOR.rgb = mix(vec3(0.33, 0.36, 0.40), vec3(0.62, 0.65, 0.68), smoothstep(0.15, 0.85, light));
		// Zone inconnue : fin damier, comme un papier calque posé sur la carte.
		COLOR.rgb *= mod(abs(cell.x + cell.y), 2.0) < 0.5 ? 1.0 : 0.955;
	} else if (seen[id] < 1.0 && !wild) {
		// Les pixels qui viennent d'apparaître brillent un instant.
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.95, 0.72), 0.8 * (1.0 - smoothstep(0.0, 0.16, front)));
	}
}
