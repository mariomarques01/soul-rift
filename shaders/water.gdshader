shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_schlick_ggx;
// Água parada da cripta: escura, com ondas em volta de quem anda.
uniform vec3 deep : source_color = vec3(0.010, 0.030, 0.034);
uniform vec3 sheen : source_color = vec3(0.16, 0.27, 0.28);
uniform vec3 who = vec3(0.0);
uniform float stir = 0.0;
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float hgt(vec2 p){
	float d = distance(p, who.xz);
	return noise(p * 1.7 + TIME * 0.25) * 0.5 + noise(p * 4.1 - TIME * 0.4) * 0.22 + sin(d * 9.0 - TIME * 7.0) * exp(-d * 0.9) * stir * 0.5;
}
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float e = 0.05; float a = hgt(wp.xz);
	vec3 n = normalize(vec3(a - hgt(wp.xz + vec2(e, 0.0)), e * 4.0, a - hgt(wp.xz + vec2(0.0, e))));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, sheen, fr * 0.8 + 0.34 * smoothstep(0.42, 0.62, a)); ALPHA = mix(0.62, 0.95, fr); ROUGHNESS = 0.12; SPECULAR = 0.9;
}
