shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Cortina de leito. INSTANCE_CUSTOM: x silhueta de alguém atrás, y semente, z luz por trás. `glass`: janela da galeria com a plateia.
uniform vec3 color : source_color = vec3(0.34, 0.46, 0.42);
uniform bool glass = false;
uniform float power = 1.0;
varying flat vec4 cu;
float h(float x){ return fract(sin(x * 91.7) * 4375.5); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); float q = i.x + i.y * 57.0; return mix(mix(h(q), h(q + 1.0), f.x), mix(h(q + 57.0), h(q + 58.0), f.x), f.y); }
void vertex(){ cu = INSTANCE_CUSTOM; if (!glass) { float k = UV.y * UV.y; VERTEX.z += sin(UV.x * 44.0 + cu.y * 9.0) * 0.045 * (0.5 + 0.5 * UV.y) + sin(TIME * 0.8 + UV.x * 3.0 + cu.y * 6.0) * 0.035 * k; } }
float man(vec2 p, float s){ float lean = (h(s) - 0.5) * 0.10; p.x -= lean * p.y; float d = length((p - vec2(0.02, 1.58)) * vec2(1.25, 1.0)) - 0.125; d = min(d, length(max(abs(p - vec2(0.0, 1.40)) - vec2(0.03, 0.06), 0.0)) - 0.03);
	float w = mix(0.20, 0.235, smoothstep(0.7, 1.3, p.y)) * smoothstep(1.50, 1.25, p.y); d = min(d, max(abs(p.x) - w, p.y - 1.46)); return d; }
void fragment(){
	if (glass) {
		vec2 p = vec2(UV.x * 16.0, (1.0 - UV.y) * 1.7); float id = floor(p.x / 0.78); float f = (fract(p.x / 0.78) - 0.5) * 0.78; float on = step(0.22, h(id + 2.0)); float bob = 0.03 * sin(TIME * 0.5 + id * 3.0); float d = man(vec2(f + 0.05 * (h(id) - 0.5), p.y + 0.35 + 0.16 * h(id + 5.0) + bob), id); float s = smoothstep(0.02, -0.02, d) * on;
		float dirt = vn(p * 3.0) * 0.5 + vn(p * 11.0) * 0.5; vec3 back = color * (0.35 + 0.9 * (1.0 - UV.y)) * (0.45 + 0.8 * dirt); float mull = smoothstep(0.035, 0.03, abs(fract(p.x / 3.2) - 0.5) * 0.0 + min(fract(p.x / 3.2), 1.0 - fract(p.x / 3.2)) * 3.2);
		vec3 c = mix(back, vec3(0.004), s * 0.96); float ey = smoothstep(0.016, 0.006, length(vec2(abs(f + 0.05 * (h(id) - 0.5) - 0.02) - 0.045, p.y + 0.35 + 0.16 * h(id + 5.0) + bob - 1.60))) * on; c += vec3(0.9, 1.0, 0.95) * ey * 0.8; ALBEDO = vec3(0.0); EMISSION = mix(c, vec3(0.01), mull) * power; }
	else {
		float fold = 0.5 + 0.5 * sin(UV.x * 44.0 + cu.y * 9.0); float dirt = vn(vec2(UV.x * 5.0 + cu.y * 20.0, UV.y * 6.0)); vec3 c = color * (0.35 + 0.65 * fold) * (0.6 + 0.6 * dirt); float st = smoothstep(0.60, 0.72, vn(vec2(UV.x * 7.0 + cu.y * 31.0, UV.y * 4.0)) * (0.5 + 0.7 * UV.y)); c = mix(c, vec3(0.10, 0.018, 0.014), st * 0.8 * step(0.5, h(cu.y * 7.0)));
		vec2 p = vec2((UV.x - 0.5) * 2.0, (1.0 - UV.y) * 1.95); float wob = (fold - 0.5) * 0.035; float s = smoothstep(0.06, -0.05, man(p + vec2(wob, 0.02), cu.y)) ;
		vec3 back = vec3(0.50, 0.62, 0.50) * cu.z * (0.45 + 0.55 * fold) * (0.5 + 0.7 * (1.0 - UV.y)); ALBEDO = c * (1.0 - 0.9 * s * cu.x); EMISSION = back * (1.0 - s * cu.x) * 0.55; }
	ROUGHNESS = 0.95;
}
