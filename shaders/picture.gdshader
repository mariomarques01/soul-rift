shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// mode 0: retrato antigo, com os olhos presos em quem passa. mode 1: janela alta, chuva, luar e cortinas.
#include "relief.gdshaderinc"
uniform int mode = 0;
uniform float seed = 0.0;
uniform vec2 size = vec2(1.5, 2.0);
uniform float mood = 0.0; // 1: o retrato muda
varying vec3 vd;
void vertex(){ vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vd = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - w); }
float el(vec2 p, vec2 c, vec2 r, float s){ return smoothstep(1.0 + s, 1.0 - s, length((p - c) / r)); }
float storm(){ float k = floor(TIME / 13.0), t = fract(TIME / 13.0) * 13.0 - 4.0 - 5.0 * rh(vec2(k, 2.0)); return t > 0.0 && rh(vec2(k, 9.0)) > 0.35 ? exp(-t * 2.2) * (1.0 - exp(-t * 30.0)) : 0.0; }
void fragment(){
	vec2 m = (UV - 0.5) * size; m.y = -m.y; vec2 hs = size * 0.5; float ed = min(hs.x - abs(m.x), hs.y - abs(m.y)); float ht = 0.0, rough = 0.6, sp = 0.4; vec3 c, em = vec3(0.0);
	if (mode == 0) {
		vec2 p = m / (hs.y - 0.13); float s1 = rh(vec2(seed, 1.0)), s2 = rh(vec2(seed, 2.0)), s3 = rh(vec2(seed, 3.0)); vec3 cl = mix(vec3(0.055, 0.035, 0.028), vec3(0.030, 0.040, 0.045), s1);
		c = cl * (0.45 + 0.9 * exp(-dot(p - vec2(0.15, 0.2), p - vec2(0.15, 0.2)) * 1.6)) * (0.7 + 0.5 * noise(p * 5.0 + seed));
		float sk = s2 > 0.5 ? 1.0 : 0.0; vec3 skn = mix(vec3(0.34, 0.29, 0.22), vec3(0.27, 0.27, 0.25), s3); float lt = 0.55 + 0.55 * smoothstep(-0.22, 0.20, p.x);
		float hair = el(p, vec2(0.0, 0.24), mix(vec2(0.25, 0.30), vec2(0.30, 0.44), sk), 0.10) ; float bod = el(p, vec2(0.0, -0.92), vec2(0.62, 0.74), 0.05);
		if (sk > 0.5) { c = mix(c, vec3(0.020, 0.014, 0.012), hair); } c = mix(c, mix(vec3(0.016), vec3(0.055, 0.012, 0.014), s1) * (0.7 + 0.6 * lt), bod); float neck = el(p, vec2(0.0, -0.16), vec2(0.095, 0.20), 0.12); c = mix(c, skn * lt * 0.55, neck);
		float col = el(p, vec2(0.0, -0.30), vec2(0.17, 0.07), 0.2) * (1.0 - el(p, vec2(0.0, -0.24), vec2(0.11, 0.05), 0.3)); c = mix(c, vec3(0.30, 0.28, 0.24) * lt, col * 0.8);
		vec2 fp = p - vec2(0.0, 0.17); float wj = mix(0.175, 0.150, smoothstep(0.0, -0.25, fp.y)); float fc = el(fp, vec2(0.0), vec2(wj, 0.255), 0.06); vec3 fcol = skn * lt * (0.85 + 0.25 * noise(p * 9.0)); fcol *= 1.0 - 0.35 * el(fp, vec2(-0.10, -0.08), vec2(0.06, 0.11), 0.6) - 0.20 * el(fp, vec2(0.10, -0.08), vec2(0.05, 0.10), 0.6); c = mix(c, fcol, fc);
		c = mix(c, vec3(0.020, 0.014, 0.012), fc * smoothstep(0.13, 0.19, fp.y + 0.5 * abs(fp.x) * (sk > 0.5 ? 1.4 : 0.4)));
		vec2 look = clamp(vd.xy / max(0.6, abs(vd.z)) * 0.8, vec2(-1.0), vec2(1.0));
		for (int i = -1; i < 2; i += 2) { vec2 ec = vec2(float(i) * 0.068, 0.030); float so = el(fp, ec, vec2(0.056, 0.046) * (1.0 + 0.35 * mood), 0.6); c *= 1.0 - 0.80 * so; float ey = el(fp, ec, vec2(0.036, 0.018 + 0.006 * mood), 0.2); c = mix(c, vec3(0.30, 0.28, 0.24) * (1.0 - mood), ey); float pu = el(fp, ec + look * vec2(0.018, 0.007), vec2(0.0125, 0.0145), 0.25) * ey; c = mix(c, vec3(0.008), pu); float gl = el(fp, ec + look * vec2(0.018, 0.007) + vec2(0.004, 0.005), vec2(0.0038), 0.5) * ey; em += gl * mix(vec3(0.10), vec3(1.2, 0.15, 0.05), mood); }
		c *= 1.0 - 0.35 * el(fp, vec2(-0.018, -0.045), vec2(0.014, 0.055), 0.7) - 0.45 * el(fp, vec2(0.0, -0.088), vec2(0.026, 0.010), 0.7); float mo = el(fp, vec2(0.0, -0.140 - 0.02 * mood), vec2(0.046 + 0.01 * mood, 0.006 + 0.050 * mood), 0.5); c = mix(c, vec3(0.022, 0.006, 0.006), mo * 0.9);
		float cr = abs(noise(p * 26.0 + seed) - noise(p * 26.0 + seed + 40.0)); c *= 0.80 + 0.20 * smoothstep(0.0, 0.05, cr); ht = 0.0003 * smoothstep(0.0, 0.05, cr); c *= 0.62 * (1.0 - 0.45 * smoothstep(0.4, 1.3, length(p))); rough = 0.95; sp = 0.06;
		float fr = smoothstep(0.128, 0.122, ed); float k = clamp(ed / 0.125, 0.0, 1.0); float pr = 0.030 * sin(k * 3.1416) + 0.010 * sin(k * 15.7); float orn = 0.5 + 0.5 * sin((abs(m.x) > hs.x - 0.13 ? m.y : m.x) * 62.0); vec3 gd = vec3(0.17, 0.105, 0.035) * (0.40 + 0.6 * noise(m * 14.0)) * (0.6 + 0.6 * orn * smoothstep(0.3, 0.5, k) * smoothstep(0.8, 0.6, k)); c = mix(c, gd, fr); ht = mix(ht, pr + 0.006 * orn, fr); rough = mix(rough, 0.45, fr); sp = mix(sp, 0.5, fr); METALLIC = 0.45 * fr; c *= mix(0.25, 1.0, smoothstep(0.0, 0.012, abs(ed - 0.128)));
	} else {
		float fr = smoothstep(0.115, 0.108, ed); vec2 g = vec2(abs(m.x), m.y); float arch = length(vec2(m.x, max(0.0, m.y - hs.y + hs.x))) - hs.x + 0.11; fr = max(fr, smoothstep(0.0, 0.006, arch) * step(hs.y - hs.x, m.y)); float bar = smoothstep(0.026, 0.020, abs(m.x)); bar = max(bar, smoothstep(0.022, 0.016, abs(fract(m.y / 0.62 + 0.5) - 0.5) * 0.62)); fr = max(fr, bar);
		vec2 w = m - vd.xy / max(0.5, abs(vd.z)) * 1.6; float st = storm(); vec3 sky = mix(vec3(0.030, 0.055, 0.095), vec3(0.085, 0.13, 0.20), smoothstep(-1.2, 1.6, w.y + 0.5 * noise(w * 1.3 + TIME * 0.04))); vec2 mp = w - vec2(0.5 - rh(vec2(seed, 5.0)), 0.9); sky += vec3(0.62, 0.72, 0.85) * smoothstep(0.235, 0.215, length(mp)) + vec3(0.14, 0.19, 0.27) * exp(-length(mp) * 2.2); sky += vec3(0.75, 0.85, 1.0) * st * 1.4;
		float tr = smoothstep(0.05, 0.0, w.y + 0.65 - 0.8 * noise(vec2(w.x * 1.7 + seed * 5.0, 1.0)) - 0.25 * noise(vec2(w.x * 9.0, 2.0))); float br = smoothstep(0.035, 0.0, abs(w.x + 0.5 * sin(w.y * 1.7 + seed) - 0.3) - 0.05 * (1.4 - w.y)); sky *= 1.0 - 0.90 * max(tr, br);
		float sl = floor(TIME / 19.0), q = fract(TIME / 19.0); float fig = step(0.62, rh(vec2(sl, seed + 4.0))) * smoothstep(0.25, 0.33, q) * smoothstep(0.62, 0.58, q); vec2 fm = m - vec2(0.28 * sign(rh(vec2(sl, 1.0)) - 0.5), -0.35); float sil = max(el(fm, vec2(0.0, 0.62), vec2(0.105, 0.15), 0.15), el(fm, vec2(0.0, -0.45), vec2(0.27, 0.95), 0.12)); sky = mix(sky, vec3(0.006, 0.008, 0.012), sil * fig * 0.94); for (int i = -1; i < 2; i += 2) sky += vec3(0.55, 0.60, 0.62) * fig * el(fm, vec2(0.038 * float(i), 0.635), vec2(0.011, 0.008), 0.6);
		vec2 rn = vec2(m.x * 22.0, m.y * 1.6 + TIME * (1.1 + rh(vec2(floor(m.x * 22.0), 1.0)))); float dr = smoothstep(0.80, 1.0, noise(rn) * (0.6 + 0.5 * noise(rn * vec2(1.0, 7.0)))); sky += dr * vec3(0.05, 0.07, 0.10); sky *= 0.62 + 0.38 * smoothstep(0.0, 0.25, ed - 0.1);
		c = vec3(0.01, 0.012, 0.016); em = sky * 0.95; rough = 0.12; c = mix(c, vec3(0.050, 0.032, 0.024) * (0.6 + 0.7 * noise(vec2(m.x * 40.0, m.y * 4.0))), fr); em *= 1.0 - fr; rough = mix(rough, 0.6, fr); ht = fr * 0.02;
		float sw = 0.02 * sin(TIME * 0.7 + m.y * 1.5 + seed * 6.0) * smoothstep(1.0, -1.4, m.y); float edge = hs.x - (0.20 + 0.10 * smoothstep(0.4, -hs.y, m.y) - 0.10 * smoothstep(0.35, 0.0, abs(m.y + 0.35)) + 0.16 * smoothstep(hs.y - 0.9, hs.y, m.y)) * (hs.x / 0.95) * 1.35 - sw; float cu = smoothstep(edge - 0.008, edge, abs(m.x)); cu = max(cu, smoothstep(0.0, 0.01, m.y - hs.y + 0.24 + 0.05 * abs(sin(m.x * 5.2))));
		float fo = sin(m.x * 58.0 + 2.5 * noise(vec2(m.x * 4.0, m.y * 0.8)) + sw * 40.0); vec3 cc = mix(vec3(0.085, 0.014, 0.020), vec3(0.050, 0.022, 0.060), rh(vec2(seed, 8.0))) * (0.45 + 0.55 * (0.5 + 0.5 * fo)) * (0.6 + 0.6 * noise(m * 3.0)); float hole = smoothstep(0.80, 0.84, noise(m * 6.0 + seed * 9.0)); cu *= 1.0 - hole * 0.8; c = mix(c, cc, cu); em = mix(em, cc * 0.25 * (sky.b + 0.2), cu); ht = mix(ht, 0.03 + 0.016 * fo, cu); rough = mix(rough, 0.9, cu);
	}
	NORMAL = relief(VERTEX, NORMAL, ht); ALBEDO = c; EMISSION = em; ROUGHNESS = rough; SPECULAR = sp;
}
