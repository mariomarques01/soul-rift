shader_type spatial;
render_mode unshaded, shadows_disabled;
// Negatoscópio: cinco radiografias acesas; numa delas há algo a mais.
uniform float power = 1.0;
uniform float wrong = 0.0;
float h(float x){ return fract(sin(x * 91.7) * 4375.5); }
float seg(vec2 p, vec2 a, vec2 b, float w){ vec2 q = p - a, d = b - a; return smoothstep(w, w * 0.35, length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0))); }
float hand(vec2 p){ float k = 0.0; for (int i = 0; i < 5; i++) { float a = -0.9 + 0.42 * float(i) + (i == 0 ? -0.35 : 0.0); vec2 d = vec2(sin(a), cos(a)), o = vec2(0.0, -0.15) + d * 0.10; float L = i == 0 ? 0.11 : 0.15; for (int j = 0; j < 3; j++) k = max(k, seg(p, o + d * (L * float(j) + 0.012), o + d * (L * float(j + 1) - 0.012), 0.022)); } return max(k, seg(p, vec2(-0.03, -0.42), vec2(-0.02, -0.18), 0.035) + seg(p, vec2(0.04, -0.42), vec2(0.03, -0.18), 0.030)); }
void fragment(){
	vec2 g = vec2(UV.x * 5.0, 1.0 - UV.y); float id = floor(g.x); vec2 p = vec2(fract(g.x), g.y) - 0.5; float bx = max(abs(p.x), abs(p.y)); float film = smoothstep(0.455, 0.445, bx); float b = 0.0;
	if (id == 1.0 || id == 3.0) b = hand(p * (id == 3.0 ? vec2(-1.0, 1.0) : vec2(1.0)));
	else if (id == 4.0) { vec2 q = p - vec2(0.0, 0.10); b = smoothstep(0.03, 0.0, abs(length(q * vec2(1.15, 1.0)) - 0.24)) * 0.8 + 0.35 * smoothstep(0.24, 0.22, length(q * vec2(1.15, 1.0))); b *= 1.0 - 0.9 * smoothstep(0.065, 0.05, length(vec2(abs(q.x) - 0.085, q.y + 0.03))); b = max(b, seg(p, vec2(-0.09, -0.16), vec2(0.09, -0.16), 0.05) * (0.6 + 0.4 * step(0.5, fract(p.x * 26.0)))); b = max(b, 0.7 * seg(p, vec2(0.0, -0.45), vec2(0.0, -0.2), 0.045)); }
	else { b = 0.75 * smoothstep(0.045, 0.02, abs(p.x)) * (0.55 + 0.45 * step(0.3, fract(p.y * 13.0))); for (int i = 0; i < 8; i++) { float y = 0.34 - 0.085 * float(i), w = 0.17 + 0.16 * sin(float(i) * 0.36 + 0.4); float e = length(vec2(p.x / w, (p.y - y + 0.05) / 0.10)); b = max(b, smoothstep(0.24, 0.05, abs(e - 1.0)) * 0.62 * step(p.y, y + 0.03)); }
		float it = smoothstep(0.02, 0.0, length((p - vec2(0.09, -0.02)) * vec2(1.3, 1.0)) - 0.085); it *= 1.0 - smoothstep(0.022, 0.014, length(vec2(abs(p.x - 0.09) - 0.032, p.y - 0.0))) - smoothstep(0.026, 0.018, length((p - vec2(0.09, -0.058)) * vec2(0.8, 1.5))); if (id == 2.0) b = max(b, it * wrong); }
	float fl = 0.94 + 0.06 * sin(TIME * 47.0 + id * 2.0) ; float off = id == 0.0 ? 0.25 : 1.0; vec3 c = mix(vec3(0.55, 0.72, 0.80), mix(vec3(0.012, 0.03, 0.045), vec3(0.62, 0.80, 0.88), b), film); c = mix(vec3(0.03), c, step(bx, 0.478)); ALBEDO = c * power * fl * off;
}
