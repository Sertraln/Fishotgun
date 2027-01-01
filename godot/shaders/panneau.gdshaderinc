// Un dessin à plat qui regarde toujours la caméra, à la taille de son objet (même tenu au-dessus de la tête ou réduit).
// upright : il reste debout le long de l'objet ; sinon, il suit l'image.
vec3 panneau(vec2 at, mat4 model, mat4 inv_view, bool upright, bool ortho) {
	vec3 root = model[3].xyz;
	if (!upright) {
		return root + inv_view[0].xyz * at.x * length(model[0].xyz) + inv_view[1].xyz * at.y * length(model[1].xyz);
	}
	vec3 up = normalize(model[1].xyz);
	vec3 way = ortho ? inv_view[2].xyz : inv_view[3].xyz - root;
	vec3 side = cross(up, way);
	side = length(side) > 0.001 ? normalize(side) : inv_view[0].xyz;
	return root + side * at.x * length(model[0].xyz) + model[1].xyz * at.y;
}
