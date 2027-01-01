shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded, shadows_disabled;
// Corpo espectral: translúcido, borda acesa, barra que ondula e dissolve.
uniform vec3 color : source_color = vec3(0.35, 0.8, 1.0);
uniform vec3 deep : source_color = vec3(0.03, 0.08, 0.16);
uniform float alpha = 0.9;
uniform float wave = 1.0;
uniform float fade_h = 1.0;
uniform float flash = 0.0;
uniform float weak = 0.0;
uniform float dissolve = 0.0;
uniform float heat = 0.0;
varying vec3 lp;
float h31(vec3 p){ p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
	mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
void vertex(){
	lp = VERTEX;
	float k = clamp(1.0 - VERTEX.y / 1.5, 0.0, 1.0); k *= k * wave;
	VERTEX.x += sin(TIME * 2.7 + VERTEX.y * 3.5 + VERTEX.z * 2.0) * 0.16 * k;
	VERTEX.z += cos(TIME * 2.1 + VERTEX.y * 3.0 + VERTEX.x * 2.0) * 0.16 * k;
}
void fragment(){
	float n = noise(lp * 3.2 + vec3(0.0, -TIME * 0.9, 0.0));
	float fr = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
	vec3 c = mix(color, vec3(1.0, 0.16, 0.1), heat);
	c = mix(c, vec3(0.45, 1.0, 0.55), weak * (0.55 + 0.45 * sin(TIME * 9.0)));
	vec3 col = mix(deep + c * 0.10, c * 1.15, clamp(fr + n * 0.32 - 0.08, 0.0, 1.0));
	col = mix(col, vec3(1.0), flash);
	float a = alpha * clamp(lp.y / fade_h + 0.12 + n * 0.25, 0.0, 1.0) * (0.62 + 0.38 * fr);
	float d = noise(lp * 6.0);
	if (d < dissolve) discard;
	col += c * 2.0 * smoothstep(dissolve + 0.12, dissolve, d) * step(0.001, dissolve);
	ALBEDO = col; ALPHA = clamp(a, 0.0, 1.0);
}
