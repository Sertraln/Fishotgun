// Étoile à quatre branches, toujours face à la caméra (éclats des prises mutantes).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float thin = 0.0;

void vertex() {
	mat4 face = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	face = face * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	vec2 p = abs(floor(UV * 15.0) - 7.0) / 7.0;
	float star = sqrt(p.x) + sqrt(p.y);
	float reach = mix(1.0, 0.86, thin);
	if (star > reach) {
		discard;
	}
	ALBEDO = mix(tint, vec3(1.0), step(star, 0.62));
}
