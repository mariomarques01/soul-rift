shader_type canvas_item;
// Vinheta, veias de corrupção, dano e transformação.
uniform float corruption = 0.0;
uniform float hurt = 0.0;
uniform float low = 0.0;
uniform float demon = 0.0;
uniform float vign = 0.55;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 p = (UV - 0.5) * 2.0; float e = pow(length(p * vec2(0.82, 0.8)), 2.6);
	float n = noise(UV * vec2(14.0, 8.0) + TIME * 0.25); 
	float vein = smoothstep(0.09, 0.0, abs(n - 0.5)) * smoothstep(1.3 - corruption * 0.3, 1.75 - corruption * 0.3, length(p * vec2(1.0, 0.9)) + n * 0.25);
	vec3 col = vec3(0.0); float a = e * vign;
	vec3 pc = mix(vec3(0.5, 0.1, 0.9), vec3(1.0, 0.1, 0.15), demon);
	float pa = clamp(vein * smoothstep(0.25, 0.6, corruption) * 0.9 + e * (corruption * 0.18 + demon * 0.28), 0.0, 0.85);
	col = mix(col, pc, pa / max(pa + a, 0.001)); a = max(a, pa);
	float ha = clamp(e * (hurt * 1.1 + low * (0.35 + 0.25 * sin(TIME * 6.0))), 0.0, 0.8);
	col = mix(col, vec3(0.75, 0.02, 0.04), ha / max(ha + a * 0.5, 0.001)); COLOR = vec4(col, clamp(max(a, ha), 0.0, 0.92));
}
