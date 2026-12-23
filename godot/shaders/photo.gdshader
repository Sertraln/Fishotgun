shader_type canvas_item;
render_mode unshaded;
// Filtres du mode photo (scripts/photo_mode.gd), posés sur l'image 3D déjà passée en gros pixels :
// tout se calcule sur ces mêmes gros pixels, pour garder le style du jeu.
#include "res://shaders/dither.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
global uniform float ds_block;
// Même ordre que PhotoMode.FILTERS ; 0 : rien.
uniform int look = 0;

vec3 at(ivec2 big, int side) {
	ivec2 p = clamp(big * side + side / 2, ivec2(0), textureSize(screen_tex, 0) - 1);
	return texelFetch(screen_tex, p, 0).rgb;
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

// Choisit entre deux teintes voisines d'une échelle de quatre, en tramant.
vec3 four(float v, float grain, vec3 a, vec3 b, vec3 c, vec3 d) {
	int i = int(clamp(floor(v * 3.0 + grain), 0.0, 3.0));
	return i == 0 ? a : i == 1 ? b : i == 2 ? c : d;
}

void fragment() {
	int side = max(int(ds_block), 1);
	// Les filtres tramés prennent des pixels deux fois plus gros, comme une vieille console.
	int dot_side = look == 3 || look == 4 ? side * 2 : side;
	ivec2 big = ivec2(FRAGCOORD.xy) / dot_side;
	vec3 c = at(big, dot_side);
	float grain = dither_at(big);
	vec2 mid = SCREEN_UV * 2.0 - 1.0;
	float far = dot(mid, mid) * 0.5;
	float v = lum(c);
	if (look == 1) {
		// Heure dorée.
		c = mix(vec3(v), c, 0.7) * vec3(1.2, 0.93, 0.68) + vec3(0.09, 0.02, 0.01);
		c += vec3(0.14, 0.03, -0.02) * smoothstep(0.5, 0.8, v);
		c *= 1.0 - 0.38 * smoothstep(0.35, 1.0, far) * vec3(0.7, 1.0, 1.1);
	} else if (look == 2) {
		// Carte postale : couleurs passées et marge de papier.
		c = mix(vec3(v), c, 0.62) * vec3(1.04, 0.98, 0.84) * 0.86 + vec3(0.13, 0.11, 0.09);
		vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
		vec2 gap = min(FRAGCOORD.xy, size - FRAGCOORD.xy) / size.y;
		float rim = min(gap.x, gap.y);
		c = rim < 0.045 ? vec3(0.985, 0.95, 0.86) : rim < 0.049 ? vec3(0.62, 0.47, 0.34) : c;
	} else if (look == 3) {
		// Encre : quatre encres tramées sur papier, et les arêtes au trait.
		float gx = lum(at(big + ivec2(1, 0), dot_side)) - lum(at(big - ivec2(1, 0), dot_side));
		float gy = lum(at(big + ivec2(0, 1), dot_side)) - lum(at(big - ivec2(0, 1), dot_side));
		c = four(smoothstep(0.08, 0.82, v), grain, vec3(0.14, 0.1, 0.12), vec3(0.42, 0.33, 0.31), vec3(0.79, 0.69, 0.55), vec3(1.0, 0.96, 0.85));
		c = abs(gx) + abs(gy) > 0.42 ? vec3(0.14, 0.1, 0.12) : c;
	} else if (look == 4) {
		// Vieille console : quatre verts.
		c = four(smoothstep(0.1, 0.85, v), grain, vec3(0.06, 0.22, 0.17), vec3(0.19, 0.41, 0.25), vec3(0.55, 0.68, 0.24), vec3(0.88, 0.93, 0.62));
	} else if (look == 5) {
		// Nuit bleue.
		c = mix(vec3(v), c, 0.45) * vec3(0.4, 0.56, 1.0) * 0.92 + vec3(0.015, 0.03, 0.09);
		c += vec3(0.2, 0.3, 0.32) * smoothstep(0.72, 1.0, v);
		c *= 1.0 - 0.6 * smoothstep(0.25, 1.0, far);
	} else if (look == 6) {
		// Rêve : pastels et halo.
		vec3 halo = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854;
			halo += at(big + ivec2(round(vec2(cos(a), sin(a)) * 4.0)), side) / 8.0;
		}
		c = mix(c, max(c, halo), 0.55);
		c = mix(c, vec3(1.0) - (vec3(1.0) - c) * (vec3(1.0) - vec3(0.36, 0.22, 0.34)), 0.75);
		c = mix(c, vec3(1.0, 0.88, 0.95), 0.55 * smoothstep(0.4, 1.0, far));
	} else if (look == 7) {
		// Vieux film : sépia, grain et coins sombres.
		float dust = fract(sin(dot(vec2(big), vec2(12.99, 78.23))) * 43758.5);
		c = mix(vec3(v), c, 0.22) * vec3(1.1, 0.93, 0.7) + (dust - 0.5) * 0.09;
		c *= 1.0 - 0.75 * smoothstep(0.3, 1.0, far);
	}
	COLOR = vec4(c, 1.0);
}
