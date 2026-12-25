// Le sable et la mer de la plage que Mamie imagine (scripts/dream.gd), en gros pixels : une seule nappe, dont la
// couleur ne dépend que de la distance au bord de l'eau.
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;
uniform float motion = 1.0;
varying vec2 at;

float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1, 0)), f.x), mix(dice(i + vec2(0, 1)), dice(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { at = VERTEX.xz; }

void fragment() {
	float t = TIME * motion;
	// Au loin, les pixels s'allongent comme l'eau qu'ils peignent.
	float far = exp2(floor(log2(max(1.0, -at.y / 4.0))));
	vec2 p = floor(at * 26.0 / vec2(far, far * 1.6)) / 26.0 * vec2(far, far * 1.6);
	// Au large : négatif. La côte ondule, la vague va et vient.
	float coast = -1.55 + 0.42 * sin(p.x * 0.55 + 0.8) + 0.13 * sin(p.x * 1.9);
	float lap = 0.20 * sin(t * 0.8) + 0.07 * sin(t * 1.3 + p.x * 1.4) + 0.10 * soft(p * 2.6);
	float d = p.y - coast - lap;
	float deep = -d;
	vec3 col;
	if (d > 0.0) {
		// Le sable : des rides, des grains, et la bande mouillée que la vague vient de lisser.
		float ripple = sin(p.y * 17.0 + 3.0 * soft(p * 1.3) + 1.2 * sin(p.x * 1.1));
		col = vec3(0.945, 0.815, 0.560);
		col = ripple > 0.74 ? vec3(0.900, 0.750, 0.480) : ripple < -0.86 ? vec3(0.975, 0.870, 0.640) : col;
		float grain = dice(floor(p * 26.0));
		col = grain > 0.985 ? vec3(0.80, 0.62, 0.38) : grain < 0.012 ? vec3(1.0, 0.95, 0.80) : col;
		float wet = p.y - coast + 0.05 - 0.34 - 0.10 * soft(p * 2.0);
		col = wet < 0.0 ? col * vec3(0.80, 0.77, 0.76) : col;
		col = d < 0.075 + 0.06 * soft(p * 6.0) ? vec3(1.0) : col;
	} else {
		col = deep < 0.55 ? vec3(0.620, 0.925, 0.860) : deep < 1.7 ? vec3(0.415, 0.850, 0.830) : deep < 4.4 ? vec3(0.250, 0.735, 0.800) : deep < 12.0 ? vec3(0.180, 0.610, 0.750) : vec3(0.150, 0.510, 0.690);
		// Le filet de lumière sur le fond clair, puis des rides de plus en plus longues.
		float net = abs(soft(p * 3.1 + vec2(t * 0.22, 0.0)) - soft(p * 3.1 + vec2(7.3, t * 0.26)));
		col += (deep < 3.2 && net < 0.045) ? vec3(0.13, 0.09, 0.09) : vec3(0.0);
		float ride = soft(vec2(p.x * 0.8 / sqrt(far), p.y * 5.0 / far + t * 0.35));
		col = (deep > 2.4 && ride > 0.80) ? col + vec3(0.09, 0.10, 0.09) : (deep > 2.4 && ride < 0.17) ? col - vec3(0.05, 0.07, 0.06) : col;
		// Deux rubans d'écume qui suivent la vague.
		float torn = 0.10 * soft(p * vec2(3.5, 6.0) + vec2(0.0, t * 0.3));
		float back = 0.62 + 0.16 * sin(t * 0.8 + 0.7);
		col = (deep < 0.16 + torn || (abs(deep - back - torn) < 0.035 + 0.03 * soft(p * 5.0) && soft(p * 2.2) > 0.32)) ? vec3(1.0) : col;
		// Le soleil sur l'eau : des éclats qui s'allument et s'éteignent sous lui.
		vec2 cell = floor(p * vec2(6.0, 9.0) / far);
		float spark = dice(cell + 17.0);
		float lane = 1.0 - smoothstep(0.5, 4.6 + 0.05 * deep, abs(p.x - 0.55 + 0.18 * (10.6 - p.y)));
		col = (deep > 5.0 && spark > 0.90 && fract(spark * 37.0 + t * 0.45) < 0.45 * lane) ? vec3(1.0, 0.97, 0.80) : col;
	}
	// Le soleil et le ciel ajoutés donnent un peu plus que 1 : on en garde la marge.
	ALBEDO = pow(col, vec3(2.2)) * 0.80;
	ROUGHNESS = 1.0;
}
