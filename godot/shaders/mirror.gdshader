// Le Papier Alu : un vrai miroir. L'image vient de l'œil de scripts/mirror_lake.gd, posé sous l'eau, à l'envers du nôtre.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/curve.gdshaderinc"

global uniform vec4 day_tint;

// Une image par vue (écran partagé), et d'où elle est prise : chacune ne sert qu'à sa caméra.
uniform sampler2D view_0 : source_color, filter_nearest, repeat_disable;
uniform sampler2D view_1 : source_color, filter_nearest, repeat_disable;
uniform sampler2D view_2 : source_color, filter_nearest, repeat_disable;
uniform sampler2D view_3 : source_color, filter_nearest, repeat_disable;
uniform sampler2D view_4 : source_color, filter_nearest, repeat_disable;
uniform vec3 eyes[5];

uniform sampler2D shore_map : filter_linear, repeat_disable;
uniform float shore_span = 681.0;
uniform vec3 silver = vec3(0.70, 0.79, 0.86);
uniform vec3 rim = vec3(0.95, 0.98, 1.0);
// Au-delà, plus de reflet : on ne voit que le métal.
uniform float reach = 90.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Le miroir ne se voit pas lui-même.
	POSITION = in_mirror(INV_VIEW_MATRIX) ? vec4(2.0, 2.0, 2.0, 1.0) : curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	int mine = -1;
	for (int i = 0; i < 5; i++) {
		if (distance(eyes[i], CAMERA_POSITION_WORLD) < 0.3) {
			mine = i;
		}
	}
	vec3 metal = silver * day_tint.rgb;
	vec3 seen = mine == 0 ? texture(view_0, uv).rgb : mine == 1 ? texture(view_1, uv).rgb : mine == 2 ? texture(view_2, uv).rgb
		: mine == 3 ? texture(view_3, uv).rgb : mine == 4 ? texture(view_4, uv).rgb : metal;
	// Presque rien du métal : de quoi savoir que c'est une surface.
	vec3 col = mix(seen, metal, 0.05 + 0.95 * smoothstep(0.75, 0.98, distance(world_pos, CAMERA_POSITION_WORLD) / reach));
	float shore = texture(shore_map, world_pos.xz / shore_span + 0.5).r * 12.0;
	ALBEDO = mix(col, rim * day_tint.rgb, shore < 0.16 ? 0.8 : 0.0);
}
