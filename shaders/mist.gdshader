shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform vec3 color : source_color = vec3(0.2, 0.3, 0.42);
uniform float amount = 0.3;
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float n = noise(wp.xz * 0.35 + TIME * 0.12) * 0.6 + noise(wp.xz * 0.9 - TIME * 0.17) * 0.4;
	vec2 e = abs(UV - 0.5) * 2.0;
	ALBEDO = color; ALPHA = amount * smoothstep(0.3, 0.8, n) * smoothstep(1.0, 0.7, max(e.x, e.y));
}
