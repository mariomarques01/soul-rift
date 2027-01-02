// Comum às duas camadas da assombração: a que grava só profundidade e a que pinta. O recorte tem de ser idêntico.
uniform float alpha = 1.0;
uniform float dissolve = 0.0;
uniform float fade_h = 0.9;   // altura em que o corpo vira névoa
uniform float wind = 1.0;
varying vec3 lp;
varying float cloth;
varying float hair;
float h31(vec3 p){ p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
	mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
#include "res://shaders/wound.gdshaderinc"
vec3 sway(vec3 v, vec2 uv, float a, float time){
	float k = (a < 0.25 ? 1.0 : 0.0) * uv.y * uv.y * wind; vec3 q = v * 2.4; float t = time * 1.5;
	v = jerk(v, time); return v + vec3(sin(t + q.y * 1.7 + q.z), 0.4 * sin(t * 1.3 + q.x * 2.0 + q.z), cos(t * 0.9 + q.y * 1.4 + q.x)) * 0.040 * k; }
bool gone(vec2 uv){ // rasgos do pano e fios do cabelo
	if (cloth > 0.5) { float e = uv.x > 1.0 ? 0.0 : abs(uv.x - 0.5) * 2.0;
		float nn = noise(vec3(uv.x * 5.0, uv.y * 7.0, lp.x * 3.0 + lp.z * 2.0)) * 0.65 + noise(lp * vec3(30.0, 9.0, 30.0)) * 0.35;
		return nn < smoothstep(0.50, 1.0, uv.y) * 0.85 + e * e * 0.30 * uv.y; }
	if (hair > 0.5) { float c = uv.x * 9.0, id = floor(c), f = abs(fract(c) - 0.5) * 2.0, h = h31(vec3(id, 3.1, 7.7)), e = abs(fract(uv.x) - 0.5) * 2.0;
		return uv.y > 0.50 + 0.50 * h || uv.y < 0.16 * h31(vec3(id, 9.0, 1.3)) || f > mix(1.2, 0.60, uv.y) || e > 1.02 - 0.5 * uv.y * h; }
	return false; }
