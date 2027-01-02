shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Móveis do hospital: cor no vértice. COLOR.a: 1 esmalte que enferruja, .5 metal, 0 pano.
#include "relief.gdshaderinc"
varying vec3 op;
float n(vec3 p){ return noise(p.xy + p.z * vec2(1.73, 0.91)); }
void vertex(){ op = VERTEX; }
void fragment(){
	float n1 = n(op * 2.3), n3 = n(op * 13.0), n4 = n(op * 47.0); vec3 c = COLOR.rgb * (0.62 + 0.45 * n1 + 0.14 * n4); float ht = n4 * 0.0006, r = 0.5, m = 0.0;
	if (COLOR.a > 0.25) { float rust = smoothstep(0.57, 0.66, n1 * 0.36 + n3 * 0.30 + n4 * 0.20 + n(op * 130.0) * 0.14); c = mix(c, vec3(0.13, 0.055, 0.025) * (0.5 + n4), rust * 0.85); ht -= rust * 0.002; r = mix(COLOR.a > 0.75 ? 0.42 : 0.28, 0.92, rust); m = COLOR.a > 0.75 ? 0.0 : 0.45 * (1.0 - rust); }
	else { float weave = 0.5 + 0.5 * sin(op.x * 420.0) * sin(op.z * 420.0 + op.y * 420.0); c *= 0.9 + 0.12 * weave; float st = smoothstep(0.58, 0.80, n(op * 3.1 + 4.0) * 0.8 + n3 * 0.2); c = mix(c, c * vec3(0.50, 0.37, 0.26), st * 0.7); ht = n3 * 0.006 + n1 * 0.012; r = 0.95; }
	NORMAL = relief(VERTEX, NORMAL, ht); ALBEDO = c; ROUGHNESS = r; METALLIC = m; SPECULAR = 0.4;
}
