shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// Vitral em arco ogival: cacos coloridos com chumbo, uma figura no meio e chuva. `pool`: a luz dele no piso.
uniform float glow = 0.5;
uniform float seed = 0.0;
uniform bool pool = false;
uniform bool rose = false;
float h(vec2 p){ p = fract(p * vec2(0.1031, 0.1130) + 0.07); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
vec3 tone(float k){ return k < 0.30 ? vec3(0.06, 0.16, 0.62) : k < 0.52 ? vec3(0.62, 0.05, 0.07) : k < 0.70 ? vec3(0.75, 0.42, 0.08) : k < 0.86 ? vec3(0.06, 0.40, 0.26) : vec3(0.36, 0.10, 0.52); }
void fragment(){
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); float r = length(vec2(p.x, UV.y * 2.0 - 1.0)); float in_s;
	if (rose) in_s = smoothstep(1.0, 0.98, r);
	else { float top = 0.66; float w = p.y < top ? 1.0 : 1.0 - pow((p.y - top) / (1.0 - top), 1.7); in_s = smoothstep(0.0, 0.03, w - abs(p.x)) * step(0.0, p.y); }
	vec2 g = rose ? vec2(atan(UV.y * 2.0 - 1.0, p.x) / 6.28318 * 12.0, r * 4.0) : vec2(p.x * 2.5, p.y * 7.0); vec2 c = floor(g); float d1 = 9.0, d2 = 9.0; vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 q = c + vec2(float(x), float(y)); vec2 wq = rose ? vec2(mod(q.x + 6.0, 12.0), q.y) : q;
		float d = distance(g, q + 0.5 + (vec2(h(wq + seed), h(wq * 1.7 + seed + 3.0)) - 0.5) * (rose ? 0.35 : 0.8)); if (d < d1) { d2 = d1; d1 = d; id = wq; } else if (d < d2) d2 = d; }
	vec3 col = tone(h(id * 2.3 + seed * 5.0)) * (0.55 + 0.75 * h(id + 9.0));
	if (!rose) { // santo sem rosto, de manto claro
		float robe = step(abs(p.x), 0.20 + 0.32 * smoothstep(0.62, 0.08, p.y)) * step(p.y, 0.62) * step(0.06, p.y); float halo = distance(vec2(p.x, (p.y - 0.70) * 2.4), vec2(0.0));
		col = mix(col, vec3(0.50, 0.52, 0.58) * (0.6 + 0.6 * h(id + 4.0)), robe * 0.8); if (halo < 0.34) col = vec3(0.85, 0.60, 0.16); if (halo < 0.19) col = vec3(0.01); }
	float lead = smoothstep(0.03, 0.10, d2 - d1); float bar = rose ? 1.0 : smoothstep(0.0, 0.02, abs(p.x) - 0.006) ;
	float hole = step(0.90, h(id * 3.1 + seed)); // vidro quebrado: entra a noite
	col = mix(col, vec3(0.10, 0.14, 0.24), hole);
	if (pool) { float soft = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.75, UV.y); ALBEDO = col * glow * in_s * soft * (0.45 + 0.55 * lead); }
	else { vec2 rn = vec2(p.x * 16.0, p.y * 5.0 + TIME * (1.2 + h(vec2(floor(p.x * 16.0), seed)))); float run = smoothstep(0.86, 1.0, h(floor(rn))) * smoothstep(0.0, 1.0, fract(rn.y)); ALBEDO = col * glow * in_s * lead * bar * (0.85 + 0.6 * run); }
	ALPHA = 1.0;
}
