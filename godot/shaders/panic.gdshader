// La panique (scripts/geyser.gd) : des traits de bande dessinée qui jaillissent derrière le lapin, fins et pâles,
// redessinés cinq fois par seconde. Même place et même règle de profondeur que rays.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
uniform float shown = 1.0;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform float reach = 1.15;
// 0 : l'image ne bouge pas (mouvements réduits).
uniform float beat = 10.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depth, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	seen /= seen.w;
	vec2 off = (INV_VIEW_MATRIX * seen).xz - MODEL_MATRIX[3].xz;
	if (-seen.z < -VERTEX.z || (length(off) < reach && seen.z > -1000.0)) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = (atan(p.y, p.x) / TAU + 0.5) * 16.0;
	float id = floor(turn);
	float tick = floor(TIME * beat);
	// Chacun s'élargit vers le dehors. En haut, ils partent de plus loin : le cri s'écrit là.
	float from = mix(0.40, 0.56, hash(vec2(id, tick))) + 0.36 * smoothstep(0.45, 0.80, -p.y / max(r, 0.01));
	float to = mix(0.80, 1.0, hash(vec2(id + 40.0, tick))) * shown;
	float t = (r - from) / max(to - from, 0.01);
	float wide = 0.10 * smoothstep(0.0, 1.0, t) * (1.0 - smoothstep(0.86, 1.0, t)) * mix(0.55, 1.0, hash(vec2(id, tick + 7.0)));
	float gap = (wide - abs(fract(turn) - 0.5)) * r;
	if (gap <= 0.0) {
		discard;
	}
	ALBEDO = int(id) % 3 == 0 ? vec3(1.0, 0.90, 0.62) : vec3(1.0, 0.98, 0.94);
	ALPHA = 0.55;
}
