// Eau d'obsidienne : du verre noir violacé, dont les plaques s'irisent tour à tour.
// Partagée par l'étang de la Cœlacave et le fond de sa pêche.
const vec3 OBSIDIAN_DEEP = vec3(.040, .026, .070);
const vec3 OBSIDIAN_MID = vec3(.105, .068, .165);

// s : plaque de la mosaïque de l'eau (distance au bord, tirage, vers son centre) ; time en secondes.
vec3 obsidian(vec3 col, vec4 s, float time) {
	float luck = fract(s.y * 11.7);
	// Un reflet passe sur chaque plaque : violet, sarcelle, un peu d'or.
	vec3 sheen = luck < .50 ? vec3(.440, .270, .700) : luck < .90 ? vec3(.170, .480, .560) : vec3(.800, .560, .330);
	float turn = pow(.5 + .5 * sin(time * .55 + luck * 41.), 3.);
	if (s.x < .6) {
		return col * .72;
	}
	col = mix(col, sheen, .05 + .20 * turn);
	// Cassures en ondes concentriques, comme un éclat d'obsidienne.
	float arc = fract(length(s.zw) * .16 - luck);
	return arc < .12 ? mix(col, sheen * 1.25, .10 + .26 * turn) : col;
}
