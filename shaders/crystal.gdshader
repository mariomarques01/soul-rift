shader_type spatial;
render_mode cull_back;
// Cristal do selo: facetas vivas, veias de sangue por dentro e pulso lento.
uniform vec3 color : source_color = vec3(1.0, 0.06, 0.10);
varying vec3 lp;
float h(vec3 p){ return fract(sin(dot(p, vec3(12.99, 78.23, 37.7))) * 43758.5); }
float n3(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f); vec2 e = vec2(0.0, 1.0);
	return mix(mix(mix(h(i),h(i+e.yxx),f.x),mix(h(i+e.xyx),h(i+e.yyx),f.x),f.y),mix(mix(h(i+e.xxy),h(i+e.yxy),f.x),mix(h(i+e.xyy),h(i+e.yyy),f.x),f.y),f.z); }
void vertex(){ lp = VERTEX; }
void fragment(){
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); n *= sign(dot(n, VIEW)); NORMAL = n; float fr = pow(1.0 - max(dot(n, VIEW), 0.0), 2.5);
	vec3 q = lp * 5.0 + VIEW * 0.6; float a = n3(q + TIME * 0.12); float v = smoothstep(0.07, 0.0, abs(n3(q * 1.7 - TIME * 0.1) - 0.5)); float pulse = 0.6 + 0.4 * sin(TIME * 1.9 + lp.y * 3.0);
	ALBEDO = color * 0.05; ROUGHNESS = 0.12; METALLIC = 0.2; SPECULAR = 1.0;
	EMISSION = color * (0.05 + 0.22 * a * a + 0.75 * v * pulse * a + 0.55 * fr);
}
