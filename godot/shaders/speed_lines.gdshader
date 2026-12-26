// Traits de vitesse par-dessus l'image, comme dans un manga (scripts/boss/) : à plat quand la caméra se retourne,
// ou en étoile quand quelque chose surgit.
shader_type canvas_item;

uniform float strength = 0.0;
uniform bool burst = false;
uniform vec2 heart = vec2(0.5);
uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.82, 1.0);

float hash(float n) {
	return fract(sin(n * 91.7) * 43758.5);
}

void fragment() {
	vec2 grid = vec2(320.0, 180.0);
	vec2 p = (floor(UV * grid) + 0.5) / grid;
	float beat = floor(TIME * 20.0);
	float a = 0.0;
	if (burst) {
		vec2 q = (p - heart) * vec2(16.0 / 9.0, 1.0);
		float r = length(q);
		float slot = floor((atan(q.y, q.x) / 6.2832 + 0.5) * 110.0);
		float luck = hash(slot + beat * 7.0);
		// Chaque trait commence plus ou moins loin du centre, et s'élargit vers le bord.
		float wide = fract((atan(q.y, q.x) / 6.2832 + 0.5) * 110.0) - 0.5;
		a = step(0.52, luck) * step(mix(0.80, 0.42, strength) + 0.3 * hash(slot * 3.1 + beat), r) * step(abs(wide), 0.18 + 0.35 * r);
	} else {
		float row = floor(p.y * 60.0);
		float luck = hash(row + beat * 13.0);
		float head = fract(hash(row * 5.3) - TIME * (3.0 + 3.0 * luck));
		float x = fract(p.x - head);
		a = step(1.0 - 0.75 * strength, luck) * step(x, 0.35 + 0.5 * luck);
	}
	COLOR = vec4(tint.rgb, a * clamp(strength * 1.4, 0.0, 1.0) * 0.85);
}
