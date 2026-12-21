shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "res://shaders/curve.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool evergreen = false;

void vertex() {
	POSITION = curved_position(VERTEX, MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	if (evergreen && length(VERTEX) < 5.6) { discard; }
	vec4 c = texture(paint, UV) * tint;
	if (c.a < 0.4) { discard; }
	vec3 pigment = floor(c.rgb * 12.0 + 0.5) / 12.0;
	if (evergreen && pigment.g > pigment.r) {
		pigment *= vec3(0.52, 0.94, 1.08);
	}
	ALBEDO = mix(vec3(0.018, 0.073, 0.13), pigment, 0.97);
	if (!evergreen) {
		ALBEDO = min(ALBEDO * vec3(1.31,1.20,1.14) + vec3(0.03,0.02,0.01), vec3(1.0));
	}
}
#include "res://shaders/print.gdshaderinc"
