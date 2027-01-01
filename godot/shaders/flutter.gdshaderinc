// Ce qui flotte (la plume, la moitié d'écharpe, le cuir) : les points ondulent selon l'opacité de leur couleur
// (tools/objets.py, weigh). Le même mouvement pour la matière (toon_object) et son contour (line).
// De combien de mètres ; 0 : rien ne bouge.
uniform float flutter = 0.0;

vec3 fluttered(vec3 v, float loose, float time) {
	float wave = v.x * 6.0 + v.y * 4.0;
	v.z += flutter * loose * (sin(wave - time * 3.4) + 0.35 * sin(wave * 2.3 - time * 5.9));
	v.y += flutter * loose * 0.8 * sin(wave * 0.8 - time * 2.7 + 1.0);
	return v;
}
