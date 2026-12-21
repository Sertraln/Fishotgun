// Textures façon DS : chaque répétition de texture est ramenée à ds_texels × ds_texels
// gros texels, lus au plus proche (valeur moyenne du niveau de mipmap correspondant).
// ds_texels = 0 rend la texture d'origine (rendu DS désactivé dans les réglages).
global uniform float ds_texels;

vec2 ds_snap(vec2 uv) {
	return ds_texels > 0.0 ? (floor(uv * ds_texels) + 0.5) / ds_texels : uv;
}

vec4 ds_texture(sampler2D tex, vec2 uv) {
	if (ds_texels <= 0.0) {
		return texture(tex, uv);
	}
	vec2 size = vec2(textureSize(tex, 0));
	float lod = max(0.0, log2(max(size.x, size.y) / ds_texels));
	return textureLod(tex, ds_snap(uv), lod);
}
