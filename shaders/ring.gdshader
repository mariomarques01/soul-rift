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
	else { float s = sin(UV.y * 42.0 - TIME * 4.0 + sin(UV.x * 9.0 + TIME) * 2.0); v = 0.22 + 0.25 * smoothstep(0.4, 1.0, s) + 0.7 * smoothstep(0.43, 0.5, max(abs(UV.x - 0.5), abs(UV.y - 0.5))); }
	ALBEDO = color * v * power; ALPHA = 1.0;
}
