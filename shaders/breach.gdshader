shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
// Buraco aberto na pedra, com rachaduras. INSTANCE_CUSTOM: x semente, y abertura 0..1, z brilho.
uniform vec3 glow : source_color = vec3(0.20, 0.80, 0.70);
varying flat vec4 cu;
float h(vec2 p){ return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y); }
void vertex(){ cu = INSTANCE_CUSTOM; }
void fragment(){
	vec2 p = (UV - 0.5) * 2.0; float r = length(p), a = atan(p.y, p.x); vec2 d = p / max(r, 1e-3); float k = cu.y, s = cu.x * 37.0;
	float w = (a / 6.28318 + 0.5) * 11.0, id = floor(w), f = w - id; float ed = mix(0.25 + 0.15 * h(vec2(id, s)), 0.25 + 0.15 * h(vec2(mod(id + 1.0, 11.0), s)), f); // borda de pedra lascada, 11 quinas
	ed = (ed + 0.02 * (vn(p * 19.0 + s) - 0.5)) * smoothstep(0.0, 0.7, k); float e = r - ed;
	float jag = (abs(fract(r * 7.0 + h(vec2(id, s + 3.0))) - 0.5) - 0.25) * 0.55; float ln = (0.42 + 0.50 * h(vec2(id, s + 1.0))) * k; // rachaduras em zigue-zague
	float cr = smoothstep(0.020 * (1.0 - r / max(ln, 0.01)) + 0.003, 0.0, abs(f - 0.5 + jag * 0.5) * r * 0.57) * step(r, ln);
	float hole = smoothstep(0.012, -0.006, e); float bev = smoothstep(0.0, -0.055, e); // espessura da pedra
	vec3 stone = vec3(0.060, 0.058, 0.054) * (0.5 + 0.9 * vn(p * 24.0 + s)) * (0.55 + 0.75 * clamp(-d.y * 0.8 + 0.4, 0.0, 1.0)); float deep = smoothstep(0.05, 0.30, r);
	vec3 c = mix(stone, glow * 0.025 * cu.z * (0.7 + 0.3 * sin(TIME * 2.0 + s)) * smoothstep(0.30, 0.0, abs(e + 0.10)) * deep + vec3(0.002), bev);
	ALBEDO = mix(vec3(0.006), c, hole); ALPHA = clamp(max(max(hole, cr * 0.92), smoothstep(0.16, 0.0, e) * 0.45 * k), 0.0, 1.0) * step(0.01, k);
}
