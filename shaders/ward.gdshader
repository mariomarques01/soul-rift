shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Hospital abandonado. 0: azulejo até a cintura e reboco descascado; 1: piso de placas, molhado; 2: forro de placas.
#include "relief.gdshaderinc"
uniform int mode = 0;
uniform vec3 a : source_color = vec3(0.50, 0.58, 0.55);
uniform vec3 b : source_color = vec3(0.30, 0.42, 0.40);
uniform float top = 3.0;
varying vec3 wp; varying vec3 wn;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment(){
	vec2 u = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy); float n1 = noise(u * 0.55), n2 = noise(u * 2.3), n3 = noise(u * 9.0), n4 = noise(u * 31.0), grime = n1 * 0.6 + n2 * 0.4; vec3 c; float rough = 0.85, ht = 0.0, sp = 0.35;
	if (mode == 0) {
		if (u.y < 1.56) { // azulejo
			vec2 g = u / vec2(0.15, 0.15), f = fract(g), id = floor(g); float d = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)); float e = smoothstep(0.02, 0.07, d), k = rh(id); float band = step(1.44, u.y) ;
			float miss = step(0.955, rh(id + 3.7) * 0.75 + noise(id * 0.16) * 0.42); float crk = smoothstep(0.03, 0.0, abs(f.x - 0.5 + (f.y - 0.5) * (k * 2.0 - 1.0) * 1.6 + (n4 - 0.5) * 0.12)) * step(0.88, rh(id + 9.1));
			c = mix(a, b, band) * (0.82 + 0.20 * k); c = mix(c * 0.28, c, e); c *= 1.0 - 0.6 * crk; c = mix(c, vec3(0.15, 0.135, 0.12) * (0.5 + n4), miss); ht = e * 0.005 * (1.0 - miss) + (k - 0.5) * 0.0016 - miss * 0.006 - crk * 0.002; rough = mix(0.75, 0.20 + 0.25 * grime, e * (1.0 - miss)); sp = mix(0.3, 0.55, e);
			float run = smoothstep(0.58, 0.82, noise(vec2(u.x * 3.1, 2.0)) * 0.65 + noise(vec2(u.x * 14.0, u.y * 0.6)) * 0.45); c = mix(c, c * vec3(0.46, 0.34, 0.22), run * 0.7);
			c *= mix(0.30, 1.0, smoothstep(0.0, 0.32, u.y + n2 * 0.12));
		} else { // reboco pintado
			c = mix(a, vec3(grey(a)), 0.35) * 0.80 * (0.60 + 0.55 * grime + 0.08 * n4); float q = n1 * 0.45 + noise(u * 0.9 + 11.0) * 0.33 + n3 * 0.14 + n4 * 0.045 + noise(u * 83.0) * 0.03; float tear = smoothstep(0.60, 0.606, q), curl = smoothstep(0.585, 0.60, q) * (1.0 - tear), deep = smoothstep(0.70, 0.71, q);
			vec3 pl = mix(vec3(0.30, 0.285, 0.25), vec3(0.20, 0.10, 0.065) * (0.7 + 0.5 * rh(floor(vec2(u.x / 0.22 + 0.5 * mod(floor(u.y / 0.075), 2.0), u.y / 0.075)))), deep) * (0.55 + 0.4 * n2 + 0.2 * n4);
			c = mix(c * (1.0 + 0.16 * curl), pl, tear); ht = curl * 0.008 - tear * 0.004 - deep * 0.010 + n4 * 0.0006; rough = mix(0.72, 0.95, tear);
			float drip = smoothstep(0.52, 0.82, noise(vec2(u.x * 2.2, 3.0)) * 0.7 + noise(vec2(u.x * 11.0, u.y * 0.35)) * 0.4) * smoothstep(1.5, top, u.y + n1 * 0.8); c = mix(c, c * vec3(0.44, 0.36, 0.25), drip * 0.85); c *= mix(0.45, 1.0, smoothstep(top, top - 0.5, u.y)) * mix(0.55, 1.0, smoothstep(1.56, 1.66, u.y));
		}
	} else if (mode == 1) {
		vec2 g = u / 0.45, f = fract(g), id = floor(g); float d = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)), e = smoothstep(0.006, 0.03, d), k = rh(id); float chk = mod(id.x + id.y, 2.0);
		float miss = step(0.965, rh(id + 1.3) * 0.72 + noise(id * 0.21) * 0.46); c = mix(a, b, chk) * (0.80 + 0.24 * k) * (0.62 + 0.45 * grime) * (1.0 - 0.10 * smoothstep(0.55, 0.9, n4)); c = mix(c * 0.25, c, e); c = mix(c, vec3(0.085, 0.078, 0.070) * (0.6 + 0.7 * n4), miss); ht = e * 0.003 * (1.0 - miss) - miss * 0.005 + (k - 0.5) * 0.0012 + n3 * 0.0008;
		float scuff = smoothstep(0.66, 0.9, noise(vec2(u.x * 1.2 + u.y * 6.0, u.y * 1.1 - u.x * 5.0))); c *= 1.0 - 0.3 * scuff; rough = mix(0.34, 0.75, grime);
		float wet = smoothstep(0.55, 0.67, noise(u * 0.42 + 5.0) * 0.8 + n2 * 0.2); c *= mix(1.0, 0.42, wet); rough = mix(rough, 0.06, wet); ht *= 1.0 - 0.9 * wet; sp = mix(0.4, 0.8, wet);
	} else {
		vec2 g = u / vec2(1.2, 0.6), f = fract(g), id = floor(g); float d = min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y)), rail = smoothstep(0.05, 0.035, d), k = rh(id); float gone = step(0.90, rh(id + 5.3) * 0.7 + noise(id * 0.3) * 0.4); float pores = smoothstep(0.62, 0.75, noise(u * 46.0));
		c = a * (0.66 + 0.25 * k) * (1.0 - 0.35 * pores) * (0.7 + 0.4 * n2); float ring = noise(u * 0.62 + 7.0) * 0.78 + n2 * 0.16 + n3 * 0.06; float st = smoothstep(0.60, 0.74, ring); c = mix(c, c * vec3(0.60, 0.47, 0.30), st * 0.75); c *= 1.0 - 0.28 * smoothstep(0.018, 0.0, abs(ring - 0.64)); c = mix(c, vec3(0.012), gone); c = mix(c, vec3(0.20, 0.20, 0.19), rail); ht = rail * 0.010 - gone * 0.03 - pores * 0.001 - 0.006 * k; rough = 0.95;
	}
	NORMAL = relief(VERTEX, NORMAL, ht); ALBEDO = c; ROUGHNESS = rough; SPECULAR = sp;
}
