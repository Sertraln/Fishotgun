// Dessus de l'eau pendant le combat : l'onde des tirs et de rares éclats, au-dessus des poissons.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D mosaic : filter_nearest, repeat_enable;
uniform vec2 impact = vec2(-1.0);
uniform float age = 10.0;
uniform vec2 aspect = vec2(1.777,1.);
uniform vec2 drift = vec2(0.);

const float ROWS = 240.0;

void fragment() {
	vec2 uv = (floor(UV * aspect * ROWS) + 0.5) / ROWS;
	// Rares éclats qui glissent un peu avec le viseur : ils donnent la profondeur.
	float grow = fract(TIME / 9.0);
	vec4 m = texelFetch(mosaic, ivec2(mod(floor((uv + drift * 2.0) * ROWS + vec2(41.0, 90.0)) + vec2(floor(TIME / 9.0) * 71.0, 0.0), 256.0) + vec2(256.0, 0.0)), 0);
	float life = 1.0 - abs(grow * 2.0 - 1.0);
	float glint = m.g < 0.10 && m.r * 25.5 > 0.05 + 6.0 * (1.0 - smoothstep(0.0, 0.5, life)) ? 0.38 : 0.0;
	// Deux ondes autour de l'impact.
	float dist = length((uv - impact * aspect) * vec2(1., 1.35));
	float wake = (1. - smoothstep(.003, .007, abs(dist - age * .31))) * max(0., 1. - age * 1.45);
	wake += (1. - smoothstep(.002, .005, abs(dist - age * .22))) * max(0., .72 - age);
	COLOR = vec4(mix(vec3(.62, .85, .93), vec3(.88, .955, .93), step(.01, wake)), clamp(glint + wake, 0., .92));
}
