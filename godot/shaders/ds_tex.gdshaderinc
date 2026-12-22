// Textures en pixels nets : on lit toujours un vrai pixel de l'image, sans mélange avec ses
// voisins ni avec une version réduite. L'uniforme passé ici doit être en filter_nearest.
// ds_texels : finesse du dessin du sol en rendu DS (0 = rendu DS désactivé dans les réglages).
global uniform float ds_texels;

vec2 ds_snap(vec2 uv) {
	return ds_texels > 0.0 ? (floor(uv * ds_texels) + 0.5) / ds_texels : uv;
}

vec4 crisp(sampler2D tex, vec2 uv) {
	return textureLod(tex, uv, 0.0);
}
