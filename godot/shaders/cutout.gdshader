shader_type canvas_item;
// Image découpée posée sur le papier du carnet.
// look 0 : autocollant (bord blanc, liseré et ombre) ; 1 : ombre portée ; 2 : silhouette imprimée à l'encre.
uniform int look = 0;
uniform float side = 100.0; // côté affiché, en pixels d'interface
uniform float pad = 1.0;    // marge ajoutée autour de l'image pour que le bord ne soit pas coupé
uniform float border = 4.0;
uniform vec4 paper : source_color = vec4(1.0, 0.995, 0.97, 1.0);
uniform vec4 rim : source_color = vec4(0.62, 0.48, 0.32, 1.0);
uniform vec4 shadow : source_color = vec4(0.24, 0.15, 0.09, 0.42);
uniform vec4 print_ink : source_color = vec4(0.45, 0.33, 0.2, 0.62);

vec2 spot(vec2 px) {
	return (px / side - 0.5) * pad + 0.5;
}

float inside(vec2 uv) {
	return step(0.0, min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)));
}

void fragment() {
	vec2 px = UV * side;
	vec2 uv = spot(px);
	vec4 image = textureLod(TEXTURE, uv, 0.0);
	float here = step(0.4, image.a) * inside(uv);
	vec4 result = vec4(0.0);
	if (look == 2) {
		result = vec4(print_ink.rgb, print_ink.a * here);
	} else if (here > 0.5) {
		result = vec4(image.rgb, 1.0);
	} else if (look == 1) {
		uv = spot(px - vec2(4.0, 5.0));
		result = vec4(shadow.rgb, shadow.a * step(0.4, textureLod(TEXTURE, uv, 0.0).a) * inside(uv));
	} else {
		// Silhouette élargie : on cherche l'image tout autour du pixel, à trois distances.
		vec3 found = vec3(0.0);
		for (int i = 0; i < 32; i++) {
			float a = float(i) * TAU / 16.0;
			vec2 dir = vec2(cos(a), sin(a)) * (i < 16 ? 1.0 : 0.5);
			vec2 near = spot(px + dir * border);
			vec2 far = spot(px + dir * (border + 1.3));
			vec2 below = spot(px - vec2(2.0, 3.0) + dir * border);
			found = max(found, vec3(
				textureLod(TEXTURE, near, 0.0).a * inside(near),
				textureLod(TEXTURE, far, 0.0).a * inside(far),
				textureLod(TEXTURE, below, 0.0).a * inside(below)));
		}
		if (found.x > 0.4) {
			result = paper;
		} else if (found.y > 0.4) {
			result = rim;
		} else {
			result = vec4(shadow.rgb, shadow.a * step(0.4, found.z));
		}
	}
	COLOR = result;
}
