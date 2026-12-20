shader_type canvas_item;
render_mode unshaded;
uniform bool shadow = false;
uniform bool king = false;
uniform float phase = 0.0;
uniform float flash = 0.0;

void fragment() {
	// Quantification dans le repère écran pour conserver les pixels pendant les virages.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec2 snap = floor(FRAGCOORD.xy / 2.5) * 2.5 + 1.25 - FRAGCOORD.xy;
	vec2 uv = UV + dx * snap.x + dy * snap.y;
	float tail = 1.0 - smoothstep(0.0,0.68,uv.x);
	uv.y += sin(phase - uv.x * 7.5) * 0.076 * tail;
	float a = step(0.48,texture(TEXTURE,uv).a);
	float high = texture(TEXTURE,uv - (dx + dy) * 3.8).a;
	float low = texture(TEXTURE,uv + (dx + dy) * 5.0).a;
	float spine = 1.0 - smoothstep(0.025,0.13,abs(uv.y - 0.48));
	vec3 body = mix(vec3(0.013,0.10,0.17),vec3(0.025,0.27,0.33),floor(spine*3.)/3.);
	body = mix(body,vec3(0.01,0.07,0.14),step(low,0.4));
	vec3 sun = king ? vec3(1.,0.74,0.13) : vec3(0.24,0.68,0.66);
	body = mix(body,sun,1.0-step(0.45,high));
	body = mix(body,vec3(1.,0.78,0.47),flash);
	COLOR = shadow ? vec4(0.005,0.06,0.14,a*0.42) : vec4(body,a*0.94);
}
