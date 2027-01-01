// Le Désert sans bottes (scripts/canicule.gd) : l'air tremble, les bords rougissent, puis tout devient blanc.
shader_type canvas_item;

uniform sampler2D seen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float heat = 0.0;
uniform float white = 0.0;
uniform float still = 0.0;

void fragment() {
	// Par gros pixels, comme le reste de l'image.
	vec2 grain = SCREEN_PIXEL_SIZE * 3.0;
	float row = floor(SCREEN_UV.y / grain.y);
	float sway = (sin(row * 0.19 - TIME * 7.0) + 0.6 * sin(row * 0.07 + TIME * 4.3)) * (1.0 - still);
	vec3 view = texture(seen, SCREEN_UV + vec2(floor(sway * 3.5 * heat + 0.5) * grain.x, 0.0)).rgb;
	vec2 cell = floor(UV * 90.0) / 90.0 - 0.5;
	float edge = smoothstep(0.62 - 0.42 * heat, 0.80, length(cell) + 0.02 * sin(TIME * 5.0) * (1.0 - still));
	view = mix(view, view * vec3(1.22, 0.96, 0.66), heat);
	view = mix(view, vec3(0.98, 0.36, 0.10), edge * heat * 0.8);
	COLOR = vec4(mix(view, vec3(1.0, 0.95, 0.84), white), 1.0);
}
