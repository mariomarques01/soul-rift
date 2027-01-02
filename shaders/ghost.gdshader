shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx, depth_draw_never, blend_mix, shadows_disabled;
// Assombração: carne sem cor, translúcida, com luz fria própria; de baixo para cima ela se desfaz em névoa.
// UV2.x: >= 0 pele | -1 liso | -2 pano | -9 luz própria
#include "res://shaders/ghost_common.gdshaderinc"
uniform vec3 rim_col : source_color = vec3(0.6, 0.7, 1.0);
uniform float rim = 1.0;
uniform float gain = 1.0;
uniform float flash = 0.0;
uniform float weak = 0.0;
uniform float heat = 0.0;
uniform float body = 0.93;    // opacidade do corpo
uniform float ember = 0.0;    // brasa nas rachaduras
uniform float lit = 1.0;
uniform float soul = 0.0;     // arrancada do corpo, de cima para baixo
uniform vec3 add_col = vec3(0.0);
void vertex(){ hair = COLOR.a > 0.25 && COLOR.a < 0.75 ? 1.0 : 0.0; cloth = COLOR.a < 0.25 ? 1.0 : 0.0; VERTEX = sway(VERTEX, UV, COLOR.a, TIME); lp = VERTEX; }
void fragment(){
	if (gone(UV)) discard; float d = noise(lp * 7.0) * 0.7 + noise(lp * 19.0) * 0.3; if (dissolve > 0.001 && d < dissolve) discard; vec2 wd = wounds(lp); vec3 bt = burnt(lp); if (wd.x > 0.5 || bt.x > 0.5) discard;
	float far = smoothstep(1.4, 4.5, length(VERTEX)); vec3 n = NORMAL, base = COLOR.rgb; float skin = step(0.0, UV2.x), lamp = step(UV2.x, -5.0); float n1 = noise(lp * 9.0), n2 = noise(lp * 34.0);
	vec3 em = vec3(0.0); float rg = mix(0.55, 0.95, cloth);
	if (skin > 0.5) { // mancha de morte e veias
		float v = noise(lp * 38.0 + n1 * 3.0), w = exp(-pow((v - 0.5) / 0.030, 2.0)) * smoothstep(0.42, 0.75, n1); base *= 0.78 + 0.30 * n1 + 0.10 * n2; base = mix(base, base * vec3(0.42, 0.44, 0.58), w * 0.55 * (1.0 - ember) * (1.0 - 0.8 * far));
		if (ember > 0.0) { float c = noise(lp * 26.0 + n1 * 2.0), k = exp(-pow((c - 0.5) / 0.050, 2.0)) * smoothstep(0.30, 0.62, noise(lp * 4.0 - vec3(0.0, TIME * 0.25, 0.0))); em += vec3(1.0, 0.27, 0.05) * k * ember * (0.75 + 0.25 * sin(TIME * 5.0 + lp.y * 9.0)) * (1.0 + heat); base *= 0.55 + 0.9 * n2; }
	} else if (cloth > 0.5) base *= 0.70 + 0.38 * n1 + 0.16 * noise(lp * vec3(90.0, 14.0, 90.0));
	if (hair > 0.5) { float h = h31(vec3(floor(UV.x * 9.0), 3.1, 7.7)); base *= 0.60 + 0.75 * h; n = normalize(n + 0.35 * (h - 0.5) * normalize(cross(n, VIEW) + 1e-4)); NORMAL = n; rg = 0.5; }
	float mist = fade_h < 0.01 ? 1.0 : smoothstep(0.02, fade_h, lp.y + 0.20 * (noise(vec3(lp.x * 5.0, lp.y * 3.0 - TIME * 0.5, lp.z * 5.0)) - 0.5) * fade_h * 1.6);
	float nv = abs(dot(n, VIEW)), fr = pow(1.0 - nv, 2.6) * (1.0 - 0.7 * hair); float fl = noise(vec3(lp.x * 7.0, lp.y * 2.2 + TIME * 0.55, lp.z * 7.0)) * 0.65 + noise(vec3(lp.x * 17.0, lp.y * 4.5 + TIME * 0.9, lp.z * 17.0)) * 0.35; float veil = smoothstep(0.52, 0.80, fl) * (1.0 - 0.6 * skin) * (1.0 - hair);
	vec3 cold = mix(vec3(0.62, 0.74, 1.0), rim_col, 0.38), rc = mix(cold, vec3(1.0, 0.10, 0.07), heat * 0.8); rc = mix(rc, vec3(0.3, 1.0, 0.5), weak * (0.6 + 0.4 * sin(TIME * 9.0)));
	base = mix(base, base * base * 1.25, 0.45 * (1.0 - ember)); ALBEDO = base * gain * mix(0.50, 1.0, smoothstep(0.0, 0.75, nv)) * mix(vec3(1.0), rc * 1.25, 0.34 * (1.0 - skin)); ROUGHNESS = rg; SPECULAR = 0.25; BACKLIGHT = base * cloth * 0.5;
	em += base * mix(vec3(1.0), rc, 0.55) * 0.13 + rc * fr * rim * 0.42 * (0.6 + 0.4 * noise(lp * 5.0 - vec3(0.0, TIME * 1.1, 0.0))) + rc * 0.10 * (1.0 - mist) + rc * 0.08 * weak + rc * veil * (0.10 + 0.22 * heat) * rim * 1.6;
	if (lamp > 0.5) em = mix(base, vec3(1.0, 0.07, 0.04) * max(base.r, max(base.g, base.b)), heat * 0.85) * 3.2 * lit;
	em += rc * 3.0 * smoothstep(dissolve + 0.10, dissolve, d) * step(0.001, dissolve);
	em += mix(rc, vec3(1.0, 0.55, 0.22), 0.55) * wd.y * wd.y * 2.6 + vec3(1.0, 0.9, 0.75) * pow(wd.y, 6.0) * 2.0;
	float sl = smoothstep(0.25, 1.0, soul); em = mix(em, vec3(0.25, 1.0, 0.72) * (0.35 + 1.6 * fr + 0.5 * n1), sl); ALBEDO *= 1.0 - sl;
 em = mix(em, em * 0.12, bt.z); ALBEDO *= 1.0 - 0.93 * bt.z; em += (vec3(1.0, 0.42, 0.08) * bt.y * 3.4 + vec3(1.0, 0.86, 0.5) * pow(bt.y, 4.0) * 3.0) + vec3(1.0, 0.30, 0.05) * bt.z * smoothstep(0.52, 0.60, noise(lp * 17.0 - vec3(0.0, TIME * 0.6, 0.0))) * 1.5;
	EMISSION = em + vec3(1.0) * flash * 0.5 + add_col;
	float dark = 1.0 - smoothstep(0.0, 0.05, max(base.r, max(base.g, base.b))); // órbitas e boca são buracos: não deixam passar luz
	SPECULAR *= 1.0 - dark; float a = mix(mix(0.985, body - 0.09 * cloth, far), 1.0, max(dark * (1.0 - cloth), lamp)); a = mix(a, min(1.0, a + 0.25), fr);
	ALPHA = clamp(a * mist * alpha * smoothstep(0.25, 0.8, length(VERTEX)) * (1.0 - 0.45 * sl), 0.0, 1.0);
}
