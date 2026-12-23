// Dessus de l'eau pendant le combat : éclats de lumière et onde des tirs. Les poissons passent dessous.
shader_type canvas_item;
render_mode unshaded;
global uniform vec4 day_tint;
uniform sampler2D mosaic : filter_nearest, repeat_enable;
uniform float seed = 0.;
uniform vec2 impact = vec2(-1.0);
uniform float age = 10.0;
uniform vec2 aspect = vec2(1.777,1.);
uniform vec2 drift = vec2(0.);
uniform vec3 shine_col = vec3(.56, .80, .90);

const float ROWS = 240.0;

void fragment() {
	vec2 p = UV * aspect;
	// L'impact d'un tir pousse les éclats en anneau, comme le fond.
	vec2 d = (UV - impact) * aspect;
	float ring = length(d * vec2(1., 1.4)) - age * .48;
	p += d * sin(ring * 105.) * exp(-abs(ring) * 19.) * .09 * max(0., 1. - age);
	// Un léger glissement avec le viseur donne la profondeur.
	vec2 px = floor((p + drift) * ROWS);
	vec2 flow = vec2(cos(seed * 1.9), .45 * sin(seed * 1.9));
	float shine = 0.;
	for (int i = 0; i < 3; i++) {
		float turn = float(i) / 3.;
		float grow = fract(TIME / 7. + turn);
		vec2 at = floor(px - flow * 34. * (grow - .5) + (turn + seed) * vec2(97., 151.));
		vec4 g = texelFetch(mosaic, ivec2(mod(at, 256.) + vec2(256., 0.)), 0);
		float life = 1. - abs(grow * 2. - 1.);
		float luck = fract(g.g * 17.3);
		if (luck < .42 && g.r * 25.5 > .05 + 6. * (1. - smoothstep(0., .55, life - luck * .25))) {
			shine = max(shine, luck < .12 ? .66 : .36);
		}
	}
	// Deux ondes autour de l'impact.
	vec2 uv = (floor(UV * aspect * ROWS) + 0.5) / ROWS;
	float dist = length((uv - impact * aspect) * vec2(1., 1.35));
	float wake = (1. - smoothstep(.003, .007, abs(dist - age * .31))) * max(0., 1. - age * 1.45);
	wake += (1. - smoothstep(.002, .005, abs(dist - age * .22))) * max(0., .72 - age);
	vec3 light = shine_col * mix(day_tint.rgb, vec3(1.), .36);
	COLOR = vec4(mix(light, vec3(.88, .955, .93), step(.01, wake)), clamp(max(shine, wake), 0., .92));
}
