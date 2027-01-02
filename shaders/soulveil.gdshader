shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// Alma correndo pelas bordas da visão quando um poder é usado.
uniform vec3 color : source_color = vec3(0.3, 1.0, 0.7);
uniform float k = 0.0;
uniform float aspect = 2.1;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 p = UV * 2.0 - 1.0; float r = length(p * vec2(0.80, 0.92)); vec2 d = p / max(0.001, length(p)); vec2 q = vec2(d.x * 3.0 + d.y * 2.0, d.y * 3.0 - d.x) * 1.3;
	float n = noise(q + vec2(0.0, r * 3.0 - TIME * 2.2)) * 0.6 + noise(q * 2.7 + vec2(r * 6.0 - TIME * 3.4, 4.0)) * 0.4; float e = smoothstep(1.12 - 0.62 * k, 1.28, r + (n - 0.5) * 0.55);
	COLOR = vec4(color * e * (0.55 + 0.9 * n) * k + vec3(1.0) * pow(e, 4.0) * n * k * 0.35, e * k * 0.45);
}
