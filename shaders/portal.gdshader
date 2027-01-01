shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform vec3 color : source_color = vec3(0.6, 0.2, 1.0);
uniform vec3 core : source_color = vec3(0.9, 0.8, 1.0);
uniform float open = 1.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 p = (UV - 0.5) * 2.0; float r = length(p) / max(open, 0.001); float a = atan(p.y, p.x);
	float tw = a + 3.2 / (r + 0.35) - TIME * 1.6;
	vec2 q = vec2(cos(tw), sin(tw)) * (r * 2.6 + 0.5);
	float n = noise(q * 1.7 + TIME * 0.3) * 0.65 + noise(q * 4.1 - TIME * 0.5) * 0.35;
	float edge = 0.86 + 0.07 * noise(vec2(a * 3.0, TIME * 2.0)) + 0.04 * sin(a * 7.0 + TIME * 5.0);
	float body = smoothstep(edge, edge - 0.25, r);
	float ring = exp(-pow((r - edge + 0.05) * 13.0, 2.0));
	vec3 c = color * body * pow(n, 1.6) * 1.9 + core * ring * 1.3 + core * pow(max(0.0, 1.0 - r), 3.0) * 0.55 * n;
	ALBEDO = c * step(r, 1.15); ALPHA = 1.0;
}
