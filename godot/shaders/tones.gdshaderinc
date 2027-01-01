// Les arènes des autres boss (scripts/boss/arenes.gd) reprennent la lave, repeinte en trois tons : glace, miel, piment, huile.
uniform bool dyed = false;
uniform vec3 dye_low : source_color = vec3(0.0);
uniform vec3 dye_mid : source_color = vec3(0.5);
uniform vec3 dye_high : source_color = vec3(1.0);

vec3 dye(vec3 c) {
	float l = dot(c, vec3(0.5, 0.4, 0.1));
	return !dyed ? c : l < 0.5 ? mix(dye_low, dye_mid, smoothstep(0.08, 0.5, l)) : mix(dye_mid, dye_high, smoothstep(0.5, 0.92, l));
}
