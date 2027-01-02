// Buracos de bala: atravessam o corpo, abrem com borda em brasa e se fecham. Usa noise() de quem inclui.
uniform vec4 w_at[4];  // ponto e idade 0..1
uniform vec4 w_dir[4]; // direção do tiro e raio
uniform int w_n = 0;
uniform float jolt = 0.0; // o corpo perde o sinal por um instante
vec3 jerk(vec3 v, float time){ float b = floor(v.y * 15.0), k = fract(sin(b * 12.9898 + floor(time * 34.0) * 4.37) * 43758.5) - 0.5; return v + vec3(k, 0.0, k * 0.4) * step(0.16, abs(k)) * jolt * 0.34; }
vec2 wounds(vec3 p){ // x: furo, y: brasa
	vec2 o = vec2(0.0); if (w_n == 0) return o;
	float n = noise(p * 24.0) * 0.6 + noise(p * 61.0) * 0.4;
	for (int i = 0; i < w_n; i++) { float a = w_at[i].w; if (a >= 1.0) continue;
		vec3 q = p - w_at[i].xyz; float d = length(q - w_dir[i].xyz * dot(q, w_dir[i].xyz)); if (d > w_dir[i].w * 2.6) continue;
		float r = w_dir[i].w * smoothstep(0.0, 0.07, a) * (1.0 - smoothstep(0.35, 1.0, a)) * (0.45 + 1.1 * n); o.x = max(o.x, step(d, r)); float w = 0.012 + w_dir[i].w * 0.30; o.y = max(o.y, exp(-max(0.0, d - r) / w) * (1.0 - a) * smoothstep(w_dir[i].w * 2.6, w_dir[i].w * 1.6, d)); }
	return o; }
// Purificação: o fogo sobe dos pés à cabeça. x: já virou cinza, y: linha de brasa, z: carvão logo acima
uniform float pyre = 0.0;
uniform float tall = 2.2;
vec3 burnt(vec3 p){
	if (pyre <= 0.0) return vec3(0.0);
	float e = p.y / tall + (noise(p * 6.0) - 0.5) * 0.34 + (noise(p * 21.0) - 0.5) * 0.12 - (pyre * 1.42 - 0.20);
	return vec3(step(e, 0.0), exp(-max(e, 0.0) * 30.0), smoothstep(0.42, 0.0, e)); }
