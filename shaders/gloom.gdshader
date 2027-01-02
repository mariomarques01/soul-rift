shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// 0 luar no chão, 1 facho de luar, 2 teia de aranha
uniform int mode = 0;
uniform vec3 color : source_color = vec3(0.42, 0.55, 0.80);
uniform float k = 1.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float storm(){ float q = floor(TIME / 13.0), t = fract(TIME / 13.0) * 13.0 - 4.0 - 5.0 * h(vec2(q, 2.0)); return t > 0.0 && h(vec2(q, 9.0)) > 0.35 ? exp(-t * 2.2) * (1.0 - exp(-t * 30.0)) : 0.0; }
void fragment(){
	vec2 p = UV * 2.0 - 1.0; float v = 0.0;
	if (mode == 0) { float bl = 0.03 + 0.10 * UV.y; v = smoothstep(0.80, 0.80 - bl * 2.0, abs(p.x)) * smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.80, UV.y); v *= smoothstep(0.02, 0.02 + bl, abs(p.x)) * smoothstep(0.03, 0.03 + bl, abs(fract(UV.y * 4.0) - 0.5)); v *= (0.75 + 0.25 * noise(p * 4.0 + TIME * 0.3)) * (1.0 - 0.6 * UV.y) * (0.16 + 0.8 * storm()); }
	else if (mode == 1) { float s = noise(vec2(p.x * 7.0 + TIME * 0.05, UV.y * 0.6)) * 0.7 + 0.3 * noise(vec2(p.x * 19.0, TIME * 0.12)); v = s * smoothstep(1.0, 0.45, abs(p.x)) * smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.35, UV.y) * (0.085 + 0.35 * storm()); }
	else { vec2 q = UV; float r = length(q), a = atan(q.y, q.x) / 1.5708; float sp = a * 7.0 + 0.3 * sin(floor(a * 7.0) * 3.0); float ra = smoothstep(0.045, 0.0, abs(fract(sp) - 0.5) * r); float sg = 0.10 * abs(sin(fract(sp + 0.5) * 3.1416)); float ri = smoothstep(0.10, 0.0, abs(fract((r + sg) * 11.0 + 0.4 * noise(q * 5.0)) - 0.5)); float br = step(0.34, noise(q * 5.5 + 3.0)); v = (ra * 0.8 + ri * 0.55 * br) * smoothstep(1.0, 0.55, r) * 0.16 + 0.02 * noise(q * 8.0) * smoothstep(1.0, 0.1, r); }
	ALBEDO = color * v * k;
}
