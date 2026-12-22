shader_type canvas_item;
render_mode unshaded;
uniform float visibility = 1.;
uniform bool shadow = false;
// Lueur d'un poisson mutant, une fois révélé.
uniform vec3 sun : source_color = vec3(1.0);
uniform float sunny = 0.0;
uniform float phase = 0.0;
uniform float flash = 0.0;

void fragment() {

	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec2 uv = UV;
	float tail = 1.0 - smoothstep(0.0,0.68,uv.x);
	uv.y += sin(phase - uv.x * 7.5) * 0.076 * tail;
	float a = smoothstep(0.18,.79,texture(TEXTURE,uv).a);
	float high = texture(TEXTURE,uv - (dx + dy) * 3.8).a;
	float low = texture(TEXTURE,uv + (dx + dy) * 5.0).a;
	float spine = 1.0 - smoothstep(0.025,0.13,abs(uv.y - 0.48));
	vec3 body = mix(vec3(0.013,0.10,0.17),vec3(0.025,0.27,0.33),spine);
	body = mix(body,vec3(0.01,0.07,0.14),1.-smoothstep(.2,.8,low));
	body = mix(body,mix(vec3(0.24,0.68,0.66),sun,sunny),1.0-smoothstep(.14,.83,high));
	body = mix(body,vec3(1.,0.78,0.47),flash);
	// Lueur autour du corps : il se détache aussi sur le bleu profond, même la nuit.
	float halo = 0.;
	for (int i = 0; i < 8; i++) {
		halo = max(halo, texture(TEXTURE, uv + .022 * vec2(cos(float(i) * .785), sin(float(i) * .785))).a);
	}
	vec4 fish = vec4(mix(mix(vec3(.42,.76,.86), sun, sunny), body, a), max(a * 0.94, halo * mix(.40, .95, sunny)) * visibility);
	COLOR = shadow ? vec4(0.005,0.06,0.14,a*0.42*visibility) : fish;
}
