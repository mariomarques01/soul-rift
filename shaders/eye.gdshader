shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Olho do Observador: íris de filamentos, pupila em fenda, olhar que se move.
uniform vec3 iris : source_color = vec3(0.62, 0.2, 1.0);
uniform vec2 gaze = vec2(0.0);
uniform float heat = 0.0;
uniform float slit = 0.10;
uniform float power = 1.0;
varying vec3 lp;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){ lp = normalize(VERTEX); }
void fragment(){
	vec2 p = lp.xy - gaze * 0.28; float r = length(p); float a = atan(p.y, p.x); vec3 c0 = mix(iris, vec3(1.0, 0.07, 0.04), heat);
	float fib = noise(vec2(a * 14.0, r * 5.0 - TIME * 0.5)) * 0.6 + noise(vec2(a * 34.0, r * 9.0)) * 0.4;
	float ir = smoothstep(0.60, 0.50, r); vec3 c = c0 * (0.25 + 1.5 * pow(fib, 1.5)) * ir; c += mix(c0, vec3(1.0), 0.65) * smoothstep(0.34, 0.10, r) * (0.5 + 0.9 * fib); c += c0 * 1.4 * exp(-pow((r - 0.53) * 16.0, 2.0));
	float vein = smoothstep(0.10, 0.0, abs(noise(vec2(a * 7.0, r * 6.0)) - 0.5)); vec3 scl = mix(vec3(0.20, 0.12, 0.26), c0 * 0.9, 0.35 + 0.5 * vein) * smoothstep(1.05, 0.5, r); c = mix(scl, c, ir);
	float pup = smoothstep(0.0, 0.035, abs(p.x) - slit * sqrt(max(0.0, 1.0 - pow(p.y / 0.42, 2.0)))); c *= mix(0.02, 1.0, max(pup, step(0.42, abs(p.y))));
	c += vec3(1.0) * smoothstep(0.07, 0.03, length(p - vec2(-0.16, 0.20))) * 0.9; ALBEDO = c * power * 1.25;
}
