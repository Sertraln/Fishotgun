shader_type canvas_item;
render_mode unshaded;
uniform float shot = 0.;
void fragment() {
	float a = texture(TEXTURE,UV).a;
	float edge = 0.;
	for (int i=0;i<8;i++){
		float t=float(i)*.7854;
		edge=max(edge,texture(TEXTURE,UV+vec2(cos(t),sin(t))*TEXTURE_PIXEL_SIZE*1.35).a);
	}
	vec3 ink=mix(vec3(.08,.14,.12),vec3(1.,.04,.05),shot);
	COLOR=vec4(mix(vec3(1.,.975,.87),ink,a),max(a,edge*.94));
}
