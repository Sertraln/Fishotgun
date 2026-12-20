// Transition "cartoon" : un cercle noir qui se referme puis se rouvre.
shader_type canvas_item;

// 1 = écran entièrement visible, 0 = écran noir.
uniform float radius : hint_range(0.0, 1.0) = 1.0;
// Centre du cercle, en coordonnées écran (0 à 1).
uniform vec2 center = vec2(0.5, 0.5);

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - center) * size / size.y;   // corrige le ratio : le cercle reste rond
	float max_r = length(size / size.y) * 0.5 + 0.05; // assez grand pour découvrir les coins
	float r = radius * max_r;
	COLOR = vec4(0.0, 0.0, 0.0, step(r, length(p)));
}
