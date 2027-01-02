shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// Cortina de névoa em pé: o limite do cemitério, sem cerca nem parede à vista.
uniform vec3 color : source_color = vec3(0.10, 0.15, 0.19);
uniform float amount = 0.8;
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = vec2(wp.x + wp.z, wp.y);
	float n = noise(p * vec2(0.16, 0.34) + vec2(TIME * 0.10, -TIME * 0.05)) * 0.65 + noise(p * vec2(0.45, 0.8) - vec2(TIME * 0.16, TIME * 0.09)) * 0.35;
	float top = 1.0 - smoothstep(0.15, 1.0, 1.0 - UV.y + (n - 0.5) * 0.7);
	float side = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	float near = smoothstep(0.4, 3.0, -VERTEX.z);
	ALBEDO = color * (0.75 + 0.6 * n); ALPHA = clamp(amount * top * side * near * (0.45 + 0.9 * n), 0.0, 1.0);
}
