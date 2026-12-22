// Trame 4 x 4 : seuil du gros pixel (de 0 à 1). Partagée par les sapins qui s'effacent
// devant le lapin et par la carte qui se découvre.
float dither_at(ivec2 cell) {
	ivec2 c = cell % 4;
	int a = c.x ^ c.y;
	return (float(((a & 1) << 3) | ((c.y & 1) << 2) | (a & 2) | ((c.y & 2) >> 1)) + 0.5) / 16.0;
}
