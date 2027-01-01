// Rayons derrière un objet qu'on vient d'obtenir : un disque de gros pixels, face à la caméra.
shader_type spatial;
// Il est dessiné par-dessus le décor, jamais par-dessus ce qui est à sa hauteur : l'objet et le lapin restent devant,
// et la boutique derrière ne le coupe pas.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.35, 1.0);
uniform float shown = 1.0;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
// Tout ce qui est à moins de tant de mètres de l'axe de l'objet (lui, et le lapin dessous) reste devant.
uniform float reach = 1.15;

void vertex() {
	// Toujours face à la caméra, mais à la taille de son nœud.
	VERTEX.xy *= length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depth, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	seen /= seen.w;
	vec2 off = (INV_VIEW_MATRIX * seen).xz - MODEL_MATRIX[3].xz;
	if (-seen.z < -VERTEX.z || (length(off) < reach && seen.z > -1000.0)) {
		discard;
	}
	vec2 p = (floor(UV * 56.0) + 0.5) / 56.0 - 0.5;
	float r = length(p) * 2.0;
	float a = atan(p.y, p.x);
	float ray = step(0.12, sin(a * 9.0 + TIME * 1.3)) * 0.62 + step(0.45, sin(a * 5.0 - TIME * 0.9)) * 0.38;
	float glow = 1.0 - smoothstep(0.05, 0.42, r);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.97, 0.80), clamp(glow * 1.4, 0.0, 1.0));
	ALPHA = shown * clamp(glow * 0.85 + ray * 0.62 * (1.0 - smoothstep(0.35, 1.0, r)), 0.0, 1.0);
}
