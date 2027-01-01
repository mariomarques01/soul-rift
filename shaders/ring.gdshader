shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// mode 0: onda em anel; 1: círculo de aviso que enche; 2: setor; 3: brilho suave; 4: barreira
uniform int mode = 0;
uniform vec3 color : source_color = vec3(1.0, 0.2, 0.1);
uniform float prog = 0.5;
uniform float power = 1.0;
uniform float half_ang = 0.6;
void fragment(){
	vec2 p = (UV - 0.5) * 2.0; float r = length(p); float v = 0.0;
	if (mode == 0) v = exp(-pow((r - prog * 0.93) * 16.0, 2.0)) * 1.4 + 0.25 * smoothstep(prog, prog - 0.35, r) * step(prog - 0.35, r) * step(r, prog);
	else if (mode == 1) v = step(r, 1.0) * (0.14 + 0.35 * step(r, prog)) + exp(-pow((r - 0.95) * 26.0, 2.0));
	else if (mode == 2) { float an = abs(atan(p.x, -p.y)); float in_s = smoothstep(half_ang, half_ang - 0.04, an) * step(r, 1.0);
		v = in_s * (0.16 + 0.4 * step(r, prog) + 0.6 * exp(-pow((r - prog) * 14.0, 2.0))); }
	else if (mode == 3) v = pow(max(0.0, 1.0 - r), 2.2);
	else if (mode == 5) { // círculo ritual: anéis, estrela e runas girando
		float a = atan(p.y, p.x); vec2 q = vec2(cos(TIME * 0.35), sin(TIME * 0.35)); vec2 w = vec2(p.x * q.x - p.y * q.y, p.x * q.y + p.y * q.x); float st = 9.0;
		for (int i = 0; i < 7; i++) { float t = float(i) * 0.8976; st = min(st, abs(dot(w, vec2(cos(t), sin(t))) - 0.44)); }
		float ra = a - TIME * 0.5; float cell = fract(ra / 6.28318 * 24.0); float id = floor(ra / 6.28318 * 24.0); float ru = step(0.25, cell) * step(cell, 0.75) * step(abs(r - 0.83), 0.055) * step(0.35, fract(sin(id * 7.3 + floor(r * 40.0) * 3.1) * 91.7));
		float l = exp(-pow((r - 0.96) * 60.0, 2.0)) + exp(-pow((r - 0.72) * 70.0, 2.0)) + exp(-pow((r - 0.24) * 70.0, 2.0)) + smoothstep(0.014, 0.004, st) * step(r, 0.72) * 0.8 + ru * 0.9;
		v = (l + 0.16 * smoothstep(1.0, 0.0, r)) * smoothstep(prog + 0.02, prog - 0.05, r) * step(r, 1.0); }
	else if (mode == 7) { // pentagrama: desenha-se em volta, com traço de fogo e runas; half_ang gira
		float a = atan(p.y, p.x) - half_ang; float turn = fract(a / 6.28318); float st = 9.0; vec2 w = r * vec2(cos(a), sin(a));
		for (int i = 0; i < 5; i++) { float t = float(i) * 1.256637 + 0.628318; st = min(st, abs(dot(w, vec2(cos(t), sin(t))) - 0.2225)); }
		float fl = 0.75 + 0.25 * sin(a * 31.0 + TIME * 7.0) * sin(r * 47.0 - TIME * 9.0);
		float cell = fract(turn * 30.0), id = floor(turn * 30.0); float ru = step(0.22, cell) * step(cell, 0.78) * step(abs(r - 0.845), 0.05) * step(0.38, fract(sin(id * 7.3 + floor(r * 46.0) * 3.1 + floor(cell * 5.0) * 1.7) * 91.7));
		float l = exp(-pow((r - 0.95) * 46.0, 2.0)) * 1.3 + exp(-pow((r - 0.735) * 52.0, 2.0)) * 1.2 + (smoothstep(0.020, 0.006, st) * 1.4 + 0.5 * exp(-st * 26.0)) * step(r, 0.735) + ru;
		v = (l * fl + 0.30 * exp(-r * r * 5.0) + 0.10 * smoothstep(1.0, 0.3, r)) * smoothstep(turn, turn + 0.06, prog * 1.07) * smoothstep(1.0, 0.985, r); }
	else if (mode == 6) { float n = sin(p.x * 40.0 + TIME * 9.0) * sin(p.x * 23.0 - TIME * 6.0); v = exp(-pow(p.x * 2.6, 2.0)) * (0.7 + 0.5 * n) * smoothstep(0.0, 0.7, UV.y) + exp(-pow(p.x * 9.0, 2.0)) * smoothstep(0.0, 0.5, UV.y); }
	else { float s = sin(UV.y * 42.0 - TIME * 4.0 + sin(UV.x * 9.0 + TIME) * 2.0); v = 0.22 + 0.25 * smoothstep(0.4, 1.0, s) + 0.7 * smoothstep(0.43, 0.5, max(abs(UV.x - 0.5), abs(UV.y - 0.5))); }
	ALBEDO = color * v * power; ALPHA = 1.0;
}
