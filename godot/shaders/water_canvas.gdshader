shader_type canvas_item;
render_mode unshaded;
uniform sampler2D bed : source_color, filter_linear_mipmap;
uniform int zone = 0;
uniform float seed = 0.;
void fragment() {
	vec2 uv = (floor(UV * vec2(640.,360.))+.5) / vec2(640.,360.);
	if (mod(seed, 2.)>0.5) {uv.x = 1.0 - uv.x;}
	vec3 col = texture(bed,uv).rgb;
	vec3 depth = vec3(.01,.115,.23);
	float channel = smoothstep(.34, .87, .5+.26*sin(uv.x*6.+seed)+.25*cos(uv.y*5.-uv.x*3.));
	float wet = smoothstep(0.04,0.34,col.b-col.r);
	col = mix(col,depth,wet*(.13+.38*channel));
	if(zone == 0) {col *= vec3(1.08,1.02,.92);}
	if(zone == 2) {col = mix(col,col.bgr * vec3(.27,.87,1.) + vec3(0.,0.,.40),wet*.48);}
	if(zone == 3) {col = mix(col,vec3(col.g*.67,col.g*.57,col.b*1.4),wet*.77);}
	COLOR = vec4(col,1.);
}
