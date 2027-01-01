// L'air froid au fond du bocal : une brume qui roule sur elle-même, en trois tons et en gros pixels.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/curve.gdshaderinc"
#include "res://shaders/bruit.gdshaderinc"
#include "res://shaders/panneau.gdshaderinc"
uniform float grain = 40.0;
uniform vec4 pale : source_color = vec4(0.96, 0.99, 1.0, 1.0);
uniform vec4 deep : source_color = vec4(0.52, 0.76, 0.95, 1.0);

void vertex() {
	vec3 wp = panneau(VERTEX.xy, MODEL_MATRIX, INV_VIEW_MATRIX, true, PROJECTION_MATRIX[3][3] > 0.5);
	POSITION = curved_position(wp, mat4(1.0), VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 uv = (floor(UV * grain) + 0.5) / grain;
	vec2 p = uv * 2.0 - 1.0;
	// Le bocal, moins ses coins.
	float inside = 1.0 - pow(abs(p.x), 6.0) - pow(abs(p.y), 5.0);
	float swirl = 1.6 * (1.0 - length(p));
	p = mat2(vec2(cos(swirl), sin(swirl)), vec2(-sin(swirl), cos(swirl))) * p;
	vec3 q = vec3(p * 2.3, TIME * 0.30);
	q.xy += vec2(TIME * 0.22, TIME * 0.16);
	float n = bruit(q + 1.5 * vec3(bruit(q * 1.4 + 5.0), bruit(q * 1.4 + 9.0), 0.0));
	n += 0.30 * smoothstep(0.35, 1.0, uv.y);
	if (inside < 0.12 || n < 0.50) {
		discard;
	}
	ALBEDO = n > 0.80 ? pale.rgb : n > 0.64 ? mix(pale.rgb, deep.rgb, 0.45) : deep.rgb;
	ALPHA = n > 0.80 ? 0.80 : n > 0.64 ? 0.55 : 0.34;
}
