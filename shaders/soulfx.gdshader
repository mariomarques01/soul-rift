shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Efeitos dos poderes de alma. Cor pré-multiplicada: o mesmo pincel acende (alfa 0) e escurece (alfa 1).
// 0 corte, 1 chama, 2 vórtice, 3 casca, 4 rachadura, 5 raio, 6 olho, 7 garras, 8 fumaça, 9 rastro de bala, 10 furo na parede, 11 estouro, 12 raios de luz, 13 aura de ectoplasma, 14 cometa
uniform int mode = 0;
uniform vec3 c1 : source_color = vec3(1.0);
uniform vec3 c2 : source_color = vec3(0.3);
uniform float prog = 1.0;
uniform float power = 1.0;
uniform float seed = 0.0;
uniform vec2 lean = vec2(0.0); // aura: para onde o vento do movimento leva
uniform bool upright = false; // vira para a câmera sem deitar
varying vec3 lp;
float h(vec2 p){ p = fract(p * vec2(0.1031, 0.1130) + 0.07); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
vec2 h2(vec2 p){ return vec2(h(p), h(p + 41.7)); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float fbm(vec2 p){ return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.30 + noise(p * 4.3 + 3.1) * 0.15; }
void vertex(){
	lp = VERTEX;
	if (upright) { vec3 o = MODEL_MATRIX[3].xyz; vec3 f = INV_VIEW_MATRIX[3].xyz - o; f.y = 0.0; f = normalize(f + vec3(0.0001)); vec3 r = normalize(cross(vec3(0,1,0), f));
		float sx = length(MODEL_MATRIX[0].xyz), sy = length(MODEL_MATRIX[1].xyz); MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r * sx, 0), vec4(0, sy, 0, 0), vec4(f, 0), vec4(o, 1)); }
}
void fragment(){
	vec2 p = UV * 2.0 - 1.0; float t = TIME + seed * 7.0; vec3 c = vec3(0.0); float a = 0.0;
	if (mode == 0) { // u ao longo do arco, v de dentro para fora
		float u = UV.x, v = UV.y, hd = prog * 1.9; float tr = smoothstep(hd - 0.95, hd - 0.05, u) * (1.0 - smoothstep(hd - 0.02, hd, u)); float n = fbm(vec2(u * 7.0 - t * 2.5, v * 3.5 + seed));
		float body = smoothstep(0.25, 0.95, v * 0.9 + (n - 0.5) * 0.9) * smoothstep(0.0, 0.10, 1.0 - v); float edge = exp(-pow((v - 0.90) * 16.0, 2.0)); float st = pow(noise(vec2(u * 2.0 - t, v * 34.0 + seed)), 3.0) * v;
		c = c1 * (body * 0.55 + st * 1.6) * tr + mix(c1, vec3(1.0), 0.75) * edge * tr * 2.6; a = body * tr * 0.55;
	} else if (mode == 1) {
		float y = 1.0 - UV.y; float n = fbm(vec2(p.x * 1.7 + seed * 3.0, y * 1.9 - t * 1.9)) + 0.35 * noise(vec2(p.x * 5.0 - seed, y * 4.5 - t * 3.6)); float x = p.x + (noise(vec2(y * 2.5 - t * 1.6, seed)) - 0.5) * 0.7 * y;
		float s = 1.0 - abs(x) * (1.15 + y * 1.1 + 1.8 * exp(-y * 11.0)) - y * 0.85 + (n - 0.66) * (0.55 + 1.1 * y); float f = smoothstep(0.0, 0.62, s) * smoothstep(0.0, 0.07, y) * smoothstep(1.0, 0.85, y) * smoothstep(1.0, 0.8, abs(p.x));
		c = mix(c2, c1, smoothstep(0.1, 0.8, f)) * f * 1.25 + vec3(1.0, 0.97, 0.88) * pow(f, 5.0) * 0.32; a = f * 0.35;
	} else if (mode == 2) {
		float r = length(p); float k = 1.9 / (r + 0.22) + t * 2.6; vec2 q = mat2(vec2(cos(k), sin(k)), vec2(-sin(k), cos(k))) * p; float n = fbm(q * 3.6 + seed); float n2 = noise(q * 9.0 - seed);
		float disc = smoothstep(1.0, 0.45, r), core = smoothstep(0.31, 0.25, r), rim = exp(-pow((r - 0.325) * 22.0, 2.0)); float arm = pow(smoothstep(0.30, 0.85, n), 1.6);
		c = (c1 * arm * 2.1 + mix(c1, vec3(1.0), 0.5) * pow(n2, 5.0) * 2.2) * disc * (1.0 - core) + mix(c1, vec3(1.0), 0.65) * rim * 2.4 + c2 * exp(-r * 3.0) * (1.0 - core) * 0.6; a = max(core, disc * (0.35 + 0.35 * (1.0 - arm)));
	} else if (mode == 3) {
		float fr = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0); vec2 q = vec2(atan(lp.z, lp.x) * 2.0, lp.y * 3.0); q = vec2(lp.x * 2.2 + lp.z * 1.3, lp.y * 2.6 + lp.z * 1.7); float n = fbm(q * 1.6 + vec2(t * 0.5, -t * 0.9)); float er = smoothstep(prog - 0.25, prog + 0.05, n + 0.12);
		float vein = exp(-pow((n - 0.5) * 24.0, 2.0)); c = (c1 * fr * 1.5 + mix(c1, vec3(1.0), 0.6) * vein * (0.25 + fr) * 1.1) * er; a = fr * er * 0.15;
	} else if (mode == 4) {
		float r = length(p); vec2 q = p * 3.4 + seed * 5.0; q += (vec2(noise(q * 1.7), noise(q * 1.7 + 9.0)) - 0.5) * 0.7; vec2 g = floor(q), f = fract(q); float d1 = 9.0, d2 = 9.0;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 o = vec2(float(x), float(y)); float d = length(o + h2(g + o) - f); if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d; }
		float e = d2 - d1; float reach = smoothstep(prog, prog - 0.35, r + (noise(p * 5.0 + seed) - 0.5) * 0.5) * smoothstep(1.0, 0.7, r); float w = 0.10 * (1.15 - r); float line = smoothstep(w, w * 0.2, e) * reach; float glow = exp(-e * 9.0) * reach;
		float pulse = 0.75 + 0.25 * sin(t * 7.0 - r * 9.0); c = (mix(c1, vec3(1.0), 0.55) * line * 1.9 + c1 * glow * 0.45) * pulse * (1.3 - r); a = reach * (0.50 * (1.0 - r) + 0.35 * line);
		c *= power; a *= min(1.0, power + 0.15); ALBEDO = c; ALPHA = clamp(a, 0.0, 1.0) * step(0.001, power);
	} else if (mode == 5) {
		float y = p.y + (fbm(vec2(UV.x * 5.0 - t * 5.0, seed)) - 0.5) * 0.7; c = mix(c1, vec3(1.0), 0.7) * exp(-y * y * 70.0) * 2.4 + c1 * exp(-y * y * 7.0) * (0.4 + 0.9 * noise(vec2(UV.x * 9.0 - t * 9.0, p.y * 3.0))); float en = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x) * smoothstep(1.0, 0.5, abs(p.y)); c *= en;
	} else if (mode == 6) {
		float lid = prog * 0.52 * (1.0 - p.x * p.x); float in_ = smoothstep(lid, lid - 0.05, abs(p.y)) * step(abs(p.x), 1.0); vec2 q = p * vec2(1.25, 1.25); float r = length(q), an = atan(q.y, q.x);
		float fib = noise(vec2(an * 9.0, r * 5.0 - t * 0.6)); float iris = smoothstep(0.50, 0.46, r) * smoothstep(0.08, 0.16, r); float slit = smoothstep(0.05, 0.02, abs(q.x) - 0.05 * (1.0 - r * 2.1)) * smoothstep(0.46, 0.38, abs(q.y)); float rim = exp(-pow((abs(p.y) - lid) * 24.0, 2.0)) * smoothstep(1.0, 0.85, abs(p.x)) * prog;
		float ray = pow(noise(vec2(an * 7.0 + seed, t * 0.7)), 3.0) * smoothstep(1.0, 0.25, length(p)) * prog; float vn = exp(-abs(fbm(q * 4.0) - 0.5) * 26.0) * smoothstep(0.45, 0.9, r);
		c = (c1 * iris * (0.5 + 1.7 * fib) + mix(c1, vec3(1.0), 0.6) * exp(-pow((r - 0.47) * 24.0, 2.0)) * 1.2 + c2 * vn * 0.7) * in_ * (1.0 - slit) + mix(c1, vec3(1.0), 0.5) * rim * 1.8 + c1 * ray * (1.0 - in_) * 1.3; a = in_ * 0.86;
	} else if (mode == 7) {
		for (int i = 0; i < 4; i++) { float fi = float(i); float y = UV.y; float x = p.x - (fi - 1.5) * 0.42 - (y - 0.5) * 0.55 - 0.10 * sin(y * 3.0 + fi); float len = smoothstep(prog * 1.25, prog * 1.25 - 0.12, y + 0.06 * fi) * smoothstep(0.02, 0.2, y) * smoothstep(0.98, 0.6, y); float w = 0.085 * sin(3.1416 * clamp(y, 0.0, 1.0)) + 0.004; float n = noise(vec2(x * 30.0, y * 9.0 + fi * 5.0));
			float cr = smoothstep(w, w * 0.25, abs(x) + n * 0.02) * len; c += mix(c1, vec3(1.0), 0.8) * cr * 1.7 + c1 * exp(-abs(x) * 13.0) * len * 0.6; a = max(a, cr * 0.4); }
	} else if (mode == 9) { // prog 0..1: a bala voa; 1..2: o fio de fumaça se desmancha
		float x = UV.x, y = p.y, fd = clamp(2.0 - prog, 0.0, 1.0); float hd = step(x, prog) * smoothstep(prog - 0.30, prog, x) * step(prog, 1.0); float wv = (noise(vec2(x * 9.0 + seed * 7.0, t * 1.2)) - 0.5) * (1.0 - fd) * 1.3;
		float core = exp(-y * y * 60.0), glow = exp(-y * y * 9.0); float th = exp(-pow((y + wv) * 7.0, 2.0)) * (0.35 + 0.9 * noise(vec2(x * 16.0 - t * 2.0, seed))) * step(x, prog) * fd * fd;
		c = (mix(c1, vec3(1.0), 0.75) * core * 2.8 + c1 * glow * 0.9) * hd * hd + c2 * th * 0.85; c *= smoothstep(0.0, 0.05, x) * smoothstep(1.0, 0.6, abs(y));
	} else if (mode == 10) { // prog 0..1: a borda esfria
		float r = length(p), an = atan(p.y, p.x); float n = noise(vec2(an * 2.5 + seed * 5.0, r * 3.0)) * 0.6 + noise(p * 7.0 + seed * 3.0) * 0.4; float hole = smoothstep(0.30, 0.20, r + (n - 0.5) * 0.24); float ray = pow(noise(vec2(an * 5.0 + seed * 9.0, 1.7)), 4.0) * smoothstep(0.95, 0.25, r); float dust = smoothstep(0.9, 0.2, r + (n - 0.5) * 0.6);
		c = mix(c1, vec3(1.0, 0.85, 0.6), 0.5) * exp(-pow((r - 0.27 + (n - 0.5) * 0.2) * 9.0, 2.0)) * 2.4 * pow(1.0 - prog, 2.0) + vec3(0.10, 0.095, 0.09) * dust * (1.0 - hole) * 0.6; a = max(hole * 0.96, max(ray * 0.8, dust * 0.34));
	} else if (mode == 11) { // estouro: agulhas de luz que se abrem
		float r = length(p), an = atan(p.y, p.x) + seed; float s1 = pow(noise(vec2(an * 3.8 + 20.0, seed * 3.0)), 3.0), s2 = pow(noise(vec2(an * 9.0 + 40.0, seed)), 5.0); float ln = prog * (0.30 + 1.3 * s1 + 0.9 * s2); float nd = smoothstep(ln, ln * 0.35, r) * smoothstep(prog * prog * 0.75 - 0.15, prog * prog * 0.75 + 0.05, r + 0.16);
		c = mix(c1, vec3(1.0), 0.65 * smoothstep(0.5, 0.0, r)) * nd * (1.4 + 2.2 * s1) * (1.25 - prog) + mix(c1, vec3(1.0), 0.6) * exp(-r * r * 42.0) * 2.6 * (1.0 - prog) + c1 * exp(-r * 4.5) * 0.7 * (1.0 - prog);
	} else if (mode == 12) { // feixes que descem: dourado em cima, some embaixo
		float y = UV.y, x = p.x * mix(0.55, 1.0, y) ; float n = noise(vec2(p.x * 5.5 / mix(0.35, 1.0, y) + seed * 4.0, t * 0.22)) * 0.6 + noise(vec2(p.x * 13.0 / mix(0.35, 1.0, y) - seed, -t * 0.35)) * 0.4; float ed = smoothstep(1.0, 0.25, abs(p.x) / mix(0.30, 1.0, y)); float f = pow(smoothstep(0.28, 0.85, n), 1.5) * ed * smoothstep(0.0, 0.12, y) * smoothstep(1.0, 0.72, y);
		c = (c1 * f * 1.25 + mix(c1, vec3(1.0), 0.6) * exp(-pow(p.x / mix(0.10, 0.34, y), 2.0)) * 0.42 * smoothstep(0.0, 0.15, y) * smoothstep(1.0, 0.8, y)) * (0.35 + 0.65 * clamp(prog, 0.0, 1.0)) * step(1.0 - y, 2.0) * smoothstep(y - 0.05, y + 0.05, prog * 1.1);
	} else if (mode == 13) {
		float y = 1.0 - UV.y, x = p.x + lean.x * y * y + (noise(vec2(y * 2.2 - t * 0.5, seed)) - 0.5) * 0.45 * y; float n = fbm(vec2(x * 2.1 + seed * 3.0, y * 1.5 - t * 0.42)) + 0.25 * noise(vec2(x * 7.0, y * 3.0 - t * 1.1));
		float env = smoothstep(1.0, 0.15, abs(x) * (0.95 + 0.5 * y)) * smoothstep(0.0, 0.16, y) * smoothstep(1.0, 0.42, y); float f = smoothstep(0.42, 1.0, n + 0.30 * env) * env; float th = exp(-pow((n - 0.62) * 15.0, 2.0)) * env;
		c = c1 * (f * 0.34 + th * 0.20) + c2 * f * 0.2; a = f * 0.10;
	} else if (mode == 14) { // cabeça em x = .5 do quadro, cauda para trás
		vec2 q = vec2((p.x - lean.x) * lean.y, p.y); float r = length(q); float tx = clamp((lean.x - p.x) / (1.0 + lean.x), 0.0, 1.0); float n = fbm(vec2(p.x * 3.0 * lean.y * 0.5 + t * 4.0, p.y * 2.6 + seed * 3.0));
		float tail = smoothstep(0.62 - 0.5 * tx, 0.0, abs(p.y + (n - 0.5) * 0.9 * tx)) * (1.0 - tx) * step(p.x, lean.x + 0.05) * (0.25 + 1.1 * n); float sw = 0.5 + 0.5 * sin(atan(q.y, q.x) * 3.0 + r * 9.0 - t * 9.0);
		c = mix(c1, vec3(1.0), 0.75) * exp(-r * r * 26.0) * 2.4 + c1 * exp(-r * r * 5.0) * (0.75 + 0.8 * sw) + c1 * tail * 1.1; a = exp(-r * r * 7.0) * 0.35;
	} else {
		float r = length(p); float n = fbm(p * 1.8 + vec2(seed * 3.0, -t * 0.55)); float s = smoothstep(0.15, 0.65, n * 1.5 - r * 0.95 + 0.10) * smoothstep(1.0, 0.7, r); c = c2 * s * 0.5 + c1 * s * (1.0 - s) * 1.5; a = s * 0.85;
	}
	if (mode != 4) { float e = mode == 3 || mode == 0 ? 1.0 : smoothstep(1.0, 0.96, max(abs(p.x), abs(p.y))); ALBEDO = c * power * e; ALPHA = clamp(a * min(1.0, power), 0.0, 1.0) * e; }
}
