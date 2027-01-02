shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Entidades esculpidas: recebem luz, têm borda de energia, tecido rasgado e barra que vira névoa.
uniform vec3 rim_col : source_color = vec3(0.6, 0.25, 1.0);
uniform float rim = 1.0;
uniform float gain = 1.0;
uniform float alpha = 1.0;
uniform float flash = 0.0;
uniform float weak = 0.0;
uniform float dissolve = 0.0;
uniform float heat = 0.0;
uniform float fade_h = 0.9;
uniform float wind = 1.0;
uniform vec3 add_col = vec3(0.0);
uniform float lace = 0.0;
uniform float rough = 0.62;
uniform float near_fade = 1.0;
// pele pintada (UV2 >= 0), trama de tecido (UV2.x < -1) e mechas de cabelo (COLOR.a = .5)
uniform sampler2D skin_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D skin_n : filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D fabric_n : filter_linear_mipmap, repeat_enable, hint_normal;
uniform float use_tex = 0.0;
uniform float weave = 0.0;
uniform sampler2D lace_tex : filter_linear_mipmap_anisotropic, repeat_enable; // RG relevo, B tom, A recorte
uniform float stain = 0.0;
uniform float atlas = 0.0; // modelo com textura própria: UV2 < 0 é cor lisa, perto de -0.5 é luz
uniform float lit = 0.0;   // partes vivas da textura brilham no escuro
uniform float rage = 0.0;  // quanto o brilho fica vermelho antes do ataque
varying vec3 lp;
varying float cloth;
varying float hair;
vec3 bent(vec3 n, vec3 p, vec2 uv, vec3 m, float k){ // relevo sem tangentes
	vec3 a = dFdx(p), b = dFdy(p); vec2 ua = dFdx(uv), ub = dFdy(uv); vec3 q = cross(b, n), r = cross(n, a);
	vec3 t = q * ua.x + r * ub.x, u = q * ua.y + r * ub.y; float s = inversesqrt(max(max(dot(t, t), dot(u, u)), 1e-20));
	m = m * 2.0 - 1.0; return normalize(n * max(m.z, 0.2) + (t * m.x + u * m.y) * s * k * (dot(cross(a, b), n) < 0.0 ? -1.0 : 1.0)); }
float h31(vec3 p){ p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
	mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
#include "res://shaders/wound.gdshaderinc"
void vertex(){
	VERTEX = jerk(VERTEX, TIME);
	hair = COLOR.a > 0.25 && COLOR.a < 0.75 ? 1.0 : 0.0; cloth = COLOR.a < 0.25 ? 1.0 : 0.0; float k = cloth * UV.y * UV.y * wind;
	vec3 q = VERTEX * 2.4; float t = TIME * 1.7;
	VERTEX += vec3(sin(t + q.y * 1.7 + q.z), 0.5 * sin(t * 1.3 + q.x * 2.0 + q.z), cos(t * 0.9 + q.y * 1.4 + q.x)) * 0.085 * k;
	lp = VERTEX;
}
void fragment(){
	vec3 n = NORMAL; // o motor já inverte a normal no verso (cull_disabled)
	float ign = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (cloth > 0.5) { // rasgos nas bordas e na ponta
		float e = abs(UV.x - 0.5) * 2.0; e = UV.x > 1.0 ? 0.0 : e;
		float nn = noise(vec3(UV.x * 5.0, UV.y * 9.0, lp.x * 3.0 + lp.z * 2.0)) * 0.6 + noise(lp * 26.0) * 0.4;
		float cut = smoothstep(0.55, 1.0, UV.y) * 0.75 + e * e * 0.22 * UV.y + lace * 0.10 * UV.y;
		if (nn < cut && !(lace > 0.5 && UV.x >= 2.0)) discard;
		if (lace > 0.5 && UV.x < 2.0) { if (ign > 0.62 + 0.38 * e) discard; vec2 g = fract(UV * vec2(5.0, 22.0)) - 0.5; if (length(g) < 0.20 * step(0.35, UV.y) * step(0.45, noise(lp * 7.0))) discard; }
	}
	vec4 lc = vec4(0.5, 0.5, 0.66, 1.0); if (cloth > 0.5 && lace > 0.5 && UV.x >= 2.0) { lc = texture(lace_tex, UV); if (lc.a < 0.5) discard; }
	vec3 base = COLOR.rgb * lc.b * 1.5; float rg = mix(rough, 0.9, cloth), sp = mix(0.4, 0.15, cloth); float skinf = 0.0;
	if (hair > 0.5) { // fios: cada coluna tem comprimento e tom próprios
		float c = UV.x * 26.0, id = floor(c), f = abs(fract(c) - 0.5) * 2.0, h = h31(vec3(id, 3.1, 7.7)), e = abs(fract(UV.x) - 0.5) * 2.0;
		if (UV.y > 0.50 + 0.50 * h || UV.y < 0.16 * h31(vec3(id, 9.0, 1.3)) || f > mix(1.15, 0.45, UV.y) || e > 1.02 - 0.5 * UV.y * h) discard;
		base *= 0.62 + 0.75 * h; rg = 0.46; sp = 0.35; n = normalize(n + 0.35 * (h - 0.5) * normalize(cross(n, VIEW) + 1e-4)); NORMAL = n;
	} else if (atlas > 0.5) { if (UV2.x >= 0.0) base *= texture(skin_tex, UV2).rgb; rg = 0.62; sp = 0.35; }
	else if (use_tex > 0.5) {
		if (UV2.x >= 0.0) { vec4 tx = texture(skin_tex, UV2); base *= tx.rgb; rg = tx.a; sp = 0.42; skinf = step(0.2, tx.a); n = bent(n, VERTEX, UV2, texture(skin_n, UV2).rgb, 1.0); NORMAL = n; }
		else if (UV2.x < -1.0 && weave > 0.0) { vec3 m = texture(fabric_n, UV2).rgb; base *= 0.80 + 0.40 * m.x; n = bent(n, VERTEX, UV2, m, weave); NORMAL = n; }
	}
	if (lace > 0.5) {
		if (cloth > 0.5 && UV.x >= 2.0) { vec2 q = lc.rg * 2.0 - 1.0; n = bent(n, VERTEX, UV, vec3(lc.rg, sqrt(max(0.05, 1.0 - dot(q, q))) * 0.5 + 0.5), 1.0); NORMAL = n; }
		if (stain > 0.0 && UV2.x <= -2.0) { // sangue: mancha irregular que segue a trama
			float b = -UV2.x - 2.0, k = noise(vec3(UV * vec2(16.0, 5.0), 1.7)) * 0.55 + noise(vec3(UV * vec2(70.0, 14.0), 5.1)) * 0.45;
			float d0 = b * 1.25 - 0.12 - k, m = smoothstep(0.0, 0.10, d0) * stain; vec3 bc = mix(vec3(0.15, 0.035, 0.022), vec3(0.095, 0.004, 0.006), smoothstep(0.02, 0.32, d0)); base = mix(base, bc * (0.45 + 0.85 * lc.b), m * 0.90); base = mix(base, base * vec3(0.72, 0.55, 0.45), (1.0 - m) * smoothstep(-0.22, 0.0, d0) * stain); rg = mix(rg, 0.38, m * 0.8); sp = mix(sp, 0.4, m); }
	}
	float mistf = fade_h < 0.01 ? 1.0 : smoothstep(0.0, fade_h, lp.y + 0.10 * sin(TIME + lp.x * 6.0)); 
	float nf = mix(1.0, smoothstep(0.25, 0.8, length(VERTEX)) * 0.9 + 0.1, near_fade); if (min(alpha * nf, mistf * 1.15) < ign) discard;
	float d = noise(lp * 7.0) * 0.7 + noise(lp * 19.0) * 0.3; if (d < dissolve) discard; vec2 wd = wounds(lp); vec3 bt = burnt(lp); if (wd.x > 0.5 || bt.x > 0.5) discard;
	float fr = pow(1.0 - abs(dot(n, VIEW)), mix(3.0, 4.5, cloth)) * mix(1.0, 0.55, cloth); vec3 rc = mix(rim_col, vec3(1.0, 0.10, 0.07), heat); rc = mix(rc, vec3(0.3, 1.0, 0.5), weak * (0.6 + 0.4 * sin(TIME * 9.0)));
	ALBEDO = base * gain; ROUGHNESS = rg; SPECULAR = sp; fr *= 1.0 - 0.6 * skinf - 0.8 * hair;
	BACKLIGHT = base * cloth * 0.5 + vec3(0.16, 0.035, 0.02) * skinf;
	vec3 em = rc * fr * rim * (0.55 + 0.45 * noise(lp * 5.0 - vec3(0.0, TIME * 1.4, 0.0))) + rc * rim * 0.5 * (1.0 - mistf) + rc * 0.10 * weak;
	em += rc * 3.0 * smoothstep(dissolve + 0.10, dissolve, d) * step(0.001, dissolve);
	em += mix(rc, vec3(1.0, 0.55, 0.22), 0.55) * wd.y * wd.y * 2.6 + vec3(1.0, 0.9, 0.75) * pow(wd.y, 6.0) * 2.0;
	if (atlas > 0.5) { float mx = max(base.r, max(base.g, base.b)), mn = min(base.r, min(base.g, base.b)); em += mix(base, vec3(mx * 1.5, mx * 0.10, mx * 0.05), rage * heat) * smoothstep(0.10, 0.55, mx - mn) * lit * (0.85 + 0.15 * sin(TIME * 3.0 + lp.y * 4.0)); if (UV2.x > -0.7 && UV2.x < 0.0) em += COLOR.rgb * 3.0; }
	em = mix(em, em * 0.12, bt.z); ALBEDO *= 1.0 - 0.93 * bt.z; em += (vec3(1.0, 0.42, 0.08) * bt.y * 3.4 + vec3(1.0, 0.86, 0.5) * pow(bt.y, 4.0) * 3.0) + vec3(1.0, 0.30, 0.05) * bt.z * smoothstep(0.52, 0.60, noise(lp * 17.0 - vec3(0.0, TIME * 0.6, 0.0))) * 1.5;
	EMISSION = em + vec3(1.0) * flash * 0.55 + add_col;
}
