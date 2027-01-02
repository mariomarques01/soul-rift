// Relevo sem textura: inclina a normal pela variação da altura (em metros) na tela.
float rh(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(rh(i),rh(i+vec2(1,0)),f.x),mix(rh(i+vec2(0,1)),rh(i+vec2(1,1)),f.x),f.y); }
vec3 relief(vec3 v, vec3 n, float ht){
	vec3 dx = dFdx(v), dy = dFdy(v); vec3 a = cross(dy, n), b = cross(n, dx); float det = dot(dx, a);
	vec3 g = sign(det) * (dFdx(ht) * a + dFdy(ht) * b); vec3 r = abs(det) * n - g * (1.0 - smoothstep(7.0, 20.0, -v.z));
	return dot(r, r) > 1e-18 ? normalize(r) : n;
}
float grey(vec3 c){ return dot(c, vec3(0.30, 0.59, 0.11)); }
