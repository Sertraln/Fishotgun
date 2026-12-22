// Houle : l'eau monte et descend doucement. Partagé par l'eau, les poissons et le sable mouillé.

const float SWELL = 0.09;         // demi-hauteur, en mètres
const float SWELL_PERIOD = 6.0;   // secondes entre deux vagues (diviseur de 3600, où TIME repart de zéro)

// Avancée de la vague en un point, en tours. Elle traverse le village au lieu de monter partout à la fois.
float swell_turn(vec2 at) {
	return TIME / SWELL_PERIOD - at.x * 0.0105 - at.y * 0.0075;
}

float swell_at(vec2 at) {
	return SWELL * sin(TAU * swell_turn(at));
}

// Pour un sol à cette hauteur au-dessus de l'eau calme : 0 = l'eau vient de le quitter, 1 = la suivante arrive.
float since_wave(vec2 at, float height) {
	float leave = 0.5 - asin(clamp(height / SWELL, -0.99, 0.99)) / TAU;
	return fract(swell_turn(at) - leave);
}
