shader_type canvas_item;
// Travessia da fenda: a tela é sugada para o centro e vira um túnel.
uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear;
uniform float pull = 0.0;   // distorção do mundo
uniform float tunnel = 0.0; // 0 mundo, 1 só túnel
uniform vec3 color : source_color = vec3(0.64, 0.36, 1.0);
uniform float aspect = 2.1;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f); i.x = mod(i.x, 12.0); float j = mod(i.x + 1.0, 12.0);
	return mix(mix(h(i),h(vec2(j,i.y)),f.x),mix(h(i+vec2(0,1)),h(vec2(j,i.y+1.0)),f.x),f.y); }
void fragment(){
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0); float r = length(p), a = atan(p.y, p.x);
	float sp = pull * 2.6 * exp(-r * 2.2); mat2 m = mat2(vec2(cos(sp), sin(sp)), vec2(-sin(sp), cos(sp)));
	vec2 q = m * p; vec3 w = vec3(0.0);
	for (int i = 0; i < 5; i++) { float k = 1.0 - pull * (0.10 + 0.10 * float(i)); w += texture(scr, clamp(q * k / vec2(aspect, 1.0) + 0.5, 0.002, 0.998)).rgb; }
	w = w / 5.0 * (1.0 + pull * 0.5) + color * pull * 0.35 * exp(-pow((r - 0.55 + pull * 0.35) * 7.0, 2.0));
	float z = 0.32 / (r + 0.04), an = a / 6.28318 * 12.0;
	float n = noise(vec2(an + z * 0.9, z * 1.6 + TIME * 7.0)) * 0.6 + noise(vec2(mod(an * 2.0 - z * 0.7, 12.0), z * 4.0 + TIME * 13.0)) * 0.4;
	float streak = pow(noise(vec2(mod(an * 4.0, 12.0), z * 0.7 + TIME * 9.0)), 5.0) * 3.0;
	vec3 t = color * pow(n, 2.2) * 2.4 * smoothstep(0.0, 0.5, r) + mix(color, vec3(1.0), 0.6) * streak * smoothstep(0.05, 0.6, r) + mix(color, vec3(1.0), 0.75) * exp(-r * 11.0) * 1.5;
	COLOR = vec4(mix(w, t, smoothstep(0.0, 1.0, tunnel)), 1.0);
}
