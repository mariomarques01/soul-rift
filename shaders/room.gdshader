shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Parede (papel + lambri), assoalho, teto, pedra, terra e metal, com relevo e sem textura externa.
#include "relief.gdshaderinc"
uniform int kind = 0;
uniform vec3 a : source_color = vec3(0.16, 0.10, 0.14);
uniform vec3 b : source_color = vec3(0.24, 0.15, 0.18);
uniform vec3 wood : source_color = vec3(0.13, 0.07, 0.045);
varying vec3 wp; varying vec3 wn;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
float bump(float x, float lo, float w){ return smoothstep(lo, lo + w, x) * smoothstep(1.0 - lo, 1.0 - lo - w, x); }
// folha: 1 dentro, 0 fora
float leaf(vec2 p, vec2 c, float an, vec2 s){ p -= c; float k = cos(an), q = sin(an); p = mat2(vec2(k, -q), vec2(q, k)) * p / s; return smoothstep(1.0, 0.72, abs(p.x) * (1.0 + 0.9 * p.y * p.y) + p.y * p.y * 0.75); }
float damask(vec2 u){
	vec2 g = u * vec2(1.55, 0.98); g.y += 0.5 * mod(floor(g.x), 2.0); vec2 f = fract(g) - 0.5; f.x = abs(f.x); f.x /= 1.3;
	float m = leaf(f, vec2(0.0, 0.10), 0.0, vec2(0.055, 0.22)); m = max(m, leaf(f, vec2(0.10, 0.10), -0.62, vec2(0.045, 0.16))); m = max(m, leaf(f, vec2(0.15, -0.02), -1.15, vec2(0.040, 0.14)));
	m = max(m, leaf(f, vec2(0.08, -0.17), 2.45, vec2(0.040, 0.15))); m = max(m, leaf(f, vec2(0.0, -0.27), 0.0, vec2(0.035, 0.12)));
	float og = abs(f.x - 0.335 + 0.13 * cos(f.y * 6.2832)); return max(m, 0.7 * smoothstep(0.022, 0.010, og));
}
void fragment(){
	vec2 u = abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > 0.5 ? wp.zy : wp.xy); bool flo = wn.y > 0.5;
	float n1 = noise(u * 0.55), n2 = noise(u * 2.3), n3 = noise(u * 9.0), n4 = noise(u * 31.0); float grime = n1 * 0.6 + n2 * 0.4; vec3 c; float rough = 0.9, ht = 0.0, spec = 0.35;
	if (kind == 0) {
		float foot = smoothstep(0.0, 0.5, wp.y), crown = smoothstep(4.3, 3.2, wp.y);
		if (wp.y < 1.27) {
			vec2 f = vec2(fract(u.x / 0.75), wp.y); float g = noise(vec2(u.x * 34.0, u.y * 2.2)) * 0.6 + noise(vec2(u.x * 90.0, u.y * 5.0)) * 0.4;
			float rail = smoothstep(1.13, 1.16, wp.y), base = smoothstep(0.17, 0.15, wp.y);
			float bx = min(min(f.x, 1.0 - f.x) * 0.75, min(f.y - 0.17, 1.13 - f.y)); float pan = smoothstep(0.075, 0.095, bx), fld = smoothstep(0.125, 0.165, bx);
			ht = (1.0 - pan) * 0.016 + fld * 0.013 + rail * 0.028 * sin(clamp((wp.y - 1.13) / 0.14, 0.0, 1.0) * 3.1416) + base * 0.02 + g * 0.0012;
			c = wood * (0.62 + 0.75 * g) * (0.75 + 0.5 * rh(vec2(floor(u.x / 0.75), 4.0))) * mix(0.35, 1.0, smoothstep(0.0, 0.018, abs(bx - 0.085))) * (1.0 + 0.5 * rail);
			float chip = smoothstep(0.70, 0.76, n2 * 0.6 + n3 * 0.4); c = mix(c, vec3(0.16, 0.13, 0.105), chip * 0.55); ht -= chip * 0.002; c *= 0.95 + 0.7 * grime; rough = mix(0.38, 0.8, max(chip, grime * 0.7)); c *= mix(0.35, 1.0, foot);
		} else {
			float m = damask(u); float st = 0.5 + 0.5 * sin(u.x * 41.89); vec3 pa = mix(vec3(grey(a)), a, 0.80) * 0.95, pb = mix(vec3(grey(b)), b, 0.72) * 1.20;
			c = mix(pa * (0.92 + 0.08 * st), pb, m * (0.55 + 0.35 * n2)) * (0.50 + 0.65 * grime); rough = mix(0.92, 0.50, m); ht = m * 0.0022 + n4 * 0.0006;
			float seam = smoothstep(0.006, 0.0, abs(fract(u.x / 1.29) - 0.5) * 1.29); c *= 1.0 - 0.5 * seam;
			// água que escorreu do teto
			float drip = smoothstep(0.55, 0.85, noise(vec2(u.x * 2.6, 3.0)) * 0.7 + noise(vec2(u.x * 11.0, u.y * 0.35)) * 0.4) * smoothstep(1.4, 4.2, wp.y + n1); c = mix(c, c * vec3(0.42, 0.36, 0.28), drip * 0.85);
			float q = n1 * 0.50 + noise(u * 0.8 + 11.0) * 0.35 + n3 * 0.15; float tear = smoothstep(0.655, 0.665, q), curl = smoothstep(0.625, 0.655, q) * (1.0 - tear);
			vec3 pl = vec3(0.155, 0.145, 0.13) * (0.55 + 0.55 * n2 + 0.25 * n4); vec2 lg = fract(vec2(u.x, u.y / 0.085)); float lath = smoothstep(0.735, 0.745, q); pl = mix(pl, wood * 0.9 * step(0.16, lg.y) * (0.6 + 0.6 * noise(vec2(u.x * 3.0, u.y * 60.0))), lath);
			c = mix(c * (1.0 + curl * 0.9), pl, tear); ht += curl * 0.010 - tear * 0.006 - lath * (0.014 + 0.010 * step(lg.y, 0.16)); rough = mix(rough, 0.95, tear);
			c *= mix(0.40, 1.0, crown) * mix(0.55, 1.0, smoothstep(1.27, 1.55, wp.y)); ht += 0.05 * smoothstep(4.02, 4.10, wp.y) + 0.04 * smoothstep(4.16, 4.22, wp.y);
		}
	} else if (kind == 1) {
		vec2 p = u; float w = 0.24, l = 2.6, i = floor(p.x / w), sh = rh(vec2(i, 3.0)) * l, j = floor((p.y + sh) / l); vec2 f = vec2(fract(p.x / w), fract((p.y + sh) / l)); float id = rh(vec2(i, j));
		float gap = bump(f.x, 0.0, 0.05) * smoothstep(0.0, 0.005, f.y) * smoothstep(1.0, 0.995, f.y); float kn = noise(vec2(p.x * 6.0 + id * 40.0, p.y * 0.8)); float g = 0.5 + 0.5 * sin((p.x * 60.0 + kn * 16.0 + noise(vec2(p.x * 20.0, p.y * 1.4)) * 5.0)); g = g * 0.55 + 0.45 * noise(vec2(p.x * 70.0, p.y * 3.0) + id * 9.0);
		c = mix(wood, vec3(grey(wood)), 0.18) * 2.1 * (0.55 + 0.55 * id + 0.35 * g) * mix(0.16, 1.0, gap) * (0.45 + 0.75 * grime); ht = gap * 0.008 + g * 0.0011 + (id - 0.5) * 0.004 + 0.006 * (1.0 - pow(abs(f.x - 0.5) * 2.0, 4.0)) * 0.3;
		rough = mix(0.30, 0.78, grime); float st = smoothstep(0.66, 0.74, noise(u * 0.42 + 31.0) * 0.75 + n3 * 0.25); c = mix(c, c * vec3(0.34, 0.22, 0.20), st * 0.85); rough = mix(rough, 0.22, st * 0.7);
	} else if (kind == 2) {
		vec2 f = abs(fract(u / 2.0) - 0.5); float d = max(f.x, f.y); float rim = smoothstep(0.40, 0.43, d); c = mix(a, b, grime) * (0.62 + 0.3 * n3) * mix(1.0, 1.35, rim); ht = rim * 0.03 + 0.012 * smoothstep(0.455, 0.47, d) + n4 * 0.0012;
		float mold = smoothstep(0.52, 0.72, n1 * 0.7 + n2 * 0.3); c *= mix(vec3(1.0), vec3(0.42, 0.40, 0.34), mold); c *= mix(0.55, 1.0, smoothstep(0.0, 0.014, abs(d - 0.415)));
	} else if (kind == 3) { // pedra talhada: fiadas, quinas gastas, limo e poças
		vec2 g = u / vec2(1.2, 0.6); float row = floor(g.y); g.x += 0.5 * mod(row, 2.0) + 0.22 * (rh(vec2(row, 7.0)) - 0.5); vec2 f = fract(g), id = floor(g); float wob = (n3 - 0.5) * 0.05;
		float d = min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y)) + wob; float e = smoothstep(0.012, 0.085, d); float k = rh(id);
		vec3 s = mix(a, b, k); s = mix(vec3(grey(s)), s, 0.42); float pit = smoothstep(0.62, 0.80, noise(u * 14.0 + k * 20.0)); ht = e * 0.022 + n2 * 0.010 + n3 * 0.006 + n4 * 0.0018 - pit * 0.006 + (k - 0.5) * 0.010;
		c = s * (0.50 + 0.60 * grime + 0.34 * n4) * mix(0.22, 1.0, e) * (1.0 - 0.35 * pit); float moss = smoothstep(0.50, 0.78, n1 * 0.55 + n3 * 0.25 + (1.0 - e) * 0.28) * (flo ? 0.55 : smoothstep(3.5, 0.0, wp.y)); c = mix(c, vec3(0.030, 0.045, 0.026) * (0.6 + n4), moss * 0.65); rough = 0.82 - 0.25 * n2;
		if (flo) { float wet = smoothstep(0.58, 0.70, noise(u * 0.38 + 5.0) * 0.8 + n2 * 0.2 + (1.0 - e) * 0.06); c *= mix(1.0, 0.38, wet); rough = mix(rough, 0.07, wet); ht *= 1.0 - 0.92 * wet; spec = mix(0.35, 0.75, wet); }
		else c *= mix(0.45, 1.0, smoothstep(0.0, 0.7, wp.y));
	} else if (kind == 4) { // terra, rocha bruta, pano
		float m = smoothstep(0.3, 0.75, grime); c = mix(a, b, m) * (0.42 + 0.50 * n3 + 0.32 * n4); ht = n2 * 0.026 + n3 * 0.011 + n4 * 0.0035; float peb = smoothstep(0.74, 0.80, noise(u * 17.0 + 3.0)); c *= 1.0 + 0.45 * peb; ht += peb * 0.005;
	} else { // metal do bunker
		vec2 f = fract(u / 1.5); float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)); float pl = smoothstep(0.0, 0.018, e), rv = length(abs(f - 0.5) - 0.43), sc = smoothstep(0.80, 0.86, noise(vec2(u.x * 3.0 + u.y * 2.0, u.y * 46.0)));
		c = mix(a, b, rh(floor(u / 1.5))) * (0.62 + 0.40 * grime + 0.14 * n4) * mix(0.18, 1.0, pl); float rust = smoothstep(0.60, 0.78, n1 * 0.45 + n3 * 0.35 + (1.0 - smoothstep(0.0, 0.12, e)) * 0.28); c = mix(c, vec3(0.115, 0.050, 0.022) * (0.5 + n4), rust * 0.75); c += 0.05 * sc * (1.0 - rust);
		ht = pl * 0.012 + 0.008 * smoothstep(0.022, 0.012, rv) + n4 * 0.0006 + rust * 0.002; rough = mix(0.36 + 0.2 * n2, 0.9, rust); METALLIC = 0.40 * (1.0 - rust);
	}
	NORMAL = relief(VERTEX, NORMAL, ht); ALBEDO = c; ROUGHNESS = rough; SPECULAR = spec;
}
