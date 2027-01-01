shader_type sky;
uniform vec3 top : source_color = vec3(0.01, 0.015, 0.04);
uniform vec3 hor : source_color = vec3(0.09, 0.12, 0.2);
uniform vec3 neb : source_color = vec3(0.3, 0.1, 0.5);
uniform float moon = 1.0;
uniform float nebula = 0.0;
float h(vec3 p){ return fract(sin(dot(p, vec3(12.99, 78.23, 37.7))) * 43758.5); }
float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
	mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
void sky(){
	vec3 d = EYEDIR; vec3 c = mix(hor, top, smoothstep(-0.05, 0.55, d.y));
	float n = noise(d * 3.0) * 0.6 + noise(d * 7.0 + 4.0) * 0.4;
	c += neb * nebula * pow(n, 2.5) * 1.5;
	c += vec3(0.8, 0.9, 1.0) * step(0.9975, h(floor(d * 170.0))) * 0.7 * smoothstep(0.02, 0.3, abs(d.y));
	vec3 m = normalize(vec3(-0.35, 0.42, -0.84)); float k = dot(d, m);
	float disc = smoothstep(0.9945, 0.9952, k) * (0.75 + 0.35 * noise(d * 28.0));
	c += moon * (vec3(0.85, 0.92, 1.0) * disc + vec3(0.25, 0.35, 0.55) * pow(max(k, 0.0), 60.0) * 0.5);
	COLOR = c;
}
