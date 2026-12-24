// Un nuage-poisson du ciel (sky_clouds.png), en vrai panneau que la caméra du générique dépasse.
// Il nage : sa queue ondule d'un pixel ou deux.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D clouds : filter_nearest;
uniform vec3 lit : source_color = vec3(0.45, 0.38, 0.68);
uniform vec3 shade : source_color = vec3(0.22, 0.16, 0.44);
// Case de l'image (0 à 3 : les poissons) et décalage du battement.
uniform float cell = 0.0;
uniform float beat = 0.0;
uniform float veil = 0.95;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
}

void fragment() {
	vec2 px = floor(UV * vec2(48.0, 24.0));
	px.y += floor(sin(TIME * 1.5 + beat + px.x * 0.16) * 1.4 + 0.5);
	if (px.y < 0.0 || px.y > 23.0) {
		discard;
	}
	vec4 t = texelFetch(clouds, ivec2(px) + ivec2(int(cell) * 48, 0), 0);
	ALBEDO = mix(shade, lit, t.r);
	ALPHA = t.a * veil;
}
