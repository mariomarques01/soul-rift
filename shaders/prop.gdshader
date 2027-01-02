shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Tira o ar de brinquedo dos móveis: cor lavada, veio de madeira, poeira, lascas e relevo.
#include "relief.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.4);
varying vec3 op; varying vec3 on; varying float wy;
void vertex(){ vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); op = VERTEX * s; on = NORMAL; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wy = w.y; op += 0.0; }
void fragment(){
	vec3 an = abs(on); vec2 u = an.y > max(an.x, an.z) ? op.xz : (an.x > an.z ? op.zy : op.xy); vec3 t = texture(tex, UV).rgb; float l = grey(t), mx = max(t.r, max(t.g, t.b)), mn = min(t.r, min(t.g, t.b)); float sat = (mx - mn) / max(mx, 0.01);
	float wd = smoothstep(0.18, 0.45, sat) * step(t.b, t.r * 0.85) * step(t.g, t.r * 1.02); float n1 = noise(u * 2.1), n3 = noise(u * 11.0), n4 = noise(u * 37.0);
	vec2 q = an.y > 0.7 ? u : u.yx; float g = 0.5 + 0.5 * sin(q.y * 52.0 + noise(vec2(q.x * 1.6, q.y * 9.0)) * 13.0); g = g * 0.5 + 0.5 * noise(vec2(q.x * 4.0, q.y * 85.0));
	vec3 c = mix(vec3(l), t, mix(0.45, 0.72, wd)); c *= tint; c = pow(c, vec3(1.12)) * 1.75; c *= mix(0.55 + 0.45 * n3 + 0.35 * n4, 0.72 + 0.42 * g, wd) * mix(vec3(1.0), vec3(1.12, 0.96, 0.74), wd) * (0.62 + 0.55 * n1);
	float chip = smoothstep(0.68, 0.76, n1 * 0.45 + n3 * 0.40 + n4 * 0.15); c = mix(c, mix(c * 0.45, c * 1.7 + 0.01, wd), chip * 0.7); float dust = smoothstep(0.55, 1.0, on.y) * (0.35 + 0.5 * n1); c = mix(c, vec3(0.075, 0.072, 0.070), dust * 0.30);
	c *= mix(0.45, 1.0, smoothstep(-0.02, 0.55, wy)); float ht = mix(n3 * 0.007 + n4 * 0.0025, g * 0.0011, wd) - chip * 0.0035;
	NORMAL = relief(VERTEX, NORMAL, ht); ALBEDO = c; ROUGHNESS = mix(0.86, 0.55, wd) + 0.12 * dust; SPECULAR = 0.35;
}
