// Fond des vignettes de poissons et d'articles (les armes ont le leur, rack.gdshader) : rayons et dégradé tramés, en gros pixels.
shader_type canvas_item;
#include "res://shaders/dither.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.4, 0.6, 0.7, 1.0);
uniform vec2 side = vec2(100.0);
uniform float grain = 3.0;
uniform bool locked = false;

void fragment() {
	vec2 cell = floor(UV * side / grain);
	vec2 grid = floor(side / grain);
	vec2 p = (cell + 0.5) / grid;
	vec2 q = (p - vec2(0.5, 0.56)) * vec2(side.x / side.y, 1.0);
	float ray = sin(atan(q.y, q.x) * 12.0 + TIME * 0.35) > 0.0 ? 0.13 : 0.0;
	float glow = 1.0 - length(q) * 1.25 + ray;
	// Quatre tons, mélangés à la trame.
	float tone = clamp(floor(clamp(glow, 0.0, 0.999) * 4.0 + dither_at(ivec2(cell)) - 0.5) / 3.0, 0.0, 1.0);
	vec3 deep = mix(vec3(0.09, 0.10, 0.17), tint.rgb, 0.28);
	vec3 o = mix(deep, mix(tint.rgb, vec3(1.0, 0.98, 0.90), 0.55), tone);
	if (locked) {
		o = vec3(dot(o, vec3(0.30, 0.55, 0.15))) * vec3(0.62, 0.66, 0.74);
	}
	// Coins rabotés et liseré intérieur.
	vec2 edge = min(cell, grid - 1.0 - cell);
	if (edge.x + edge.y < 2.0) {
		discard;
	}
	float rim = min(edge.x, edge.y);
	o = rim < 1.0 ? vec3(0.05, 0.04, 0.05) : rim < 2.0 ? mix(o, vec3(1.0, 0.97, 0.86), 0.55) : o;
	COLOR = vec4(o, 1.0);
}
