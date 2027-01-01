shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Parede (papel + lambri), assoalho, teto e pedra sem textura externa.
uniform int kind = 0;
uniform vec3 a : source_color = vec3(0.16, 0.10, 0.14);
uniform vec3 b : source_color = vec3(0.24, 0.15, 0.18);
uniform vec3 wood : source_color = vec3(0.13, 0.07, 0.045);
varying vec3 wp; varying vec3 wn;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
vec3 planks(vec2 p, float w, float l, vec3 c){
	float i = floor(p.x / w); float s = h(vec2(i, 3.0)) * l; float j = floor((p.y + s) / l);
	vec2 f = vec2(fract(p.x / w), fract((p.y + s) / l));
	float gap = smoothstep(0.0, 0.035, f.x) * smoothstep(1.0, 0.965, f.x) * smoothstep(0.0, 0.008, f.y);
	float g = noise(vec2(p.x * 26.0, p.y * 1.7) + i * 7.0);
	return c * (0.72 + 0.5 * h(vec2(i, j)) + 0.26 * g) * mix(0.3, 1.0, gap);
}
void fragment(){
	vec2 u = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy);
	float grime = noise(u * 0.55) * 0.6 + noise(u * 2.3) * 0.4; vec3 c; float rough = 0.9;
	if (kind == 0) {
		if (wp.y < 1.15) {
			vec2 f = vec2(fract(u.x / 0.75), u.y); 
			float fr = step(0.1, f.x) * step(f.x, 0.9) * step(0.22, f.y) * step(f.y, 0.98);
			float inn = step(0.15, f.x) * step(f.x, 0.85) * step(0.28, f.y) * step(f.y, 0.92);
			c = wood * (0.95 + 0.4 * noise(vec2(u.x * 30.0, u.y * 2.0))) * (1.0 - 0.45 * (fr - inn)) * (1.0 + 0.35 * inn);
			rough = 0.55;
		} else if (wp.y < 1.27) { c = wood * 2.1; rough = 0.4; }
		else {
			vec2 g = u * vec2(1.35, 1.1); g.x += 0.5 * mod(floor(g.y), 2.0); vec2 f = fract(g) - 0.5;
			float rr = length(f * vec2(1.25, 1.0)); float an = atan(f.y, f.x);
			float m = smoothstep(0.05, 0.0, abs(rr - 0.24 - 0.09 * cos(an * 4.0)) - 0.02) + smoothstep(0.09, 0.05, rr);
			c = mix(a, b, clamp(m, 0.0, 1.0)) * (0.55 + 0.6 * grime);
			float tear = smoothstep(0.74, 0.78, noise(u * 0.8 + 11.0) * 0.8 + noise(u * 5.0) * 0.2); c = mix(c, vec3(0.13, 0.125, 0.12) * (0.7 + 0.5 * grime), tear);
		}
	} else if (kind == 1) { c = planks(u, 0.28, 2.6, wood * 1.5) * (0.6 + 0.6 * grime); rough = mix(0.35, 0.8, grime); }
	else if (kind == 2) { c = mix(a, b, grime) * 0.6; vec2 f = abs(fract(u / 2.0) - 0.5); c *= mix(1.0, 1.9, step(0.46, max(f.x, f.y))); }
	else if (kind == 3) { // ladrilho de pedra
		vec2 g = u / vec2(1.2, 0.6); g.x += 0.5 * mod(floor(g.y), 2.0); vec2 f = fract(g); 
		float e = smoothstep(0.0, 0.05, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y) * 0.6));
		c = mix(a, b, h(floor(g))) * (0.55 + 0.7 * grime) * mix(0.35, 1.0, e);
	} else if (kind == 4) { c = mix(a, b, smoothstep(0.3, 0.75, grime)) * (0.6 + 0.6 * noise(u * 9.0)); } // terra
	else { // metal do bunker
		vec2 f = fract(u / 1.5); float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		c = mix(a, b, h(floor(u / 1.5))) * (0.8 + 0.3 * grime) * mix(0.3, 1.0, smoothstep(0.0, 0.02, e));
		c *= 1.0 - 0.5 * smoothstep(0.025, 0.015, length(abs(f - 0.5) - 0.43)); rough = 0.45; METALLIC = 0.35;
	}
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.35;
}
