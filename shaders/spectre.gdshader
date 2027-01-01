shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Entidades esculpidas: recebem luz, têm borda de energia, tecido rasgado e barra que vira névoa.
uniform vec3 rim_col : source_color = vec3(0.6, 0.25, 1.0);
uniform float rim = 1.0;
uniform float gain = 1.0;
uniform float alpha = 1.0;
uniform float flash = 0.0;
uniform float weak = 0.0;
uniform float dissolve = 0.0;
uniform float heat = 0.0;
uniform float fade_h = 0.9;
uniform float wind = 1.0;
uniform float lace = 0.0;
uniform float rough = 0.62;
uniform float near_fade = 1.0;
varying vec3 lp;
varying float cloth;
float h31(vec3 p){ p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
	mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
void vertex(){
	cloth = 1.0 - COLOR.a; float k = cloth * UV.y * UV.y * wind;
	vec3 q = VERTEX * 2.4; float t = TIME * 1.7;
	VERTEX += vec3(sin(t + q.y * 1.7 + q.z), 0.5 * sin(t * 1.3 + q.x * 2.0 + q.z), cos(t * 0.9 + q.y * 1.4 + q.x)) * 0.085 * k;
	lp = VERTEX;
}
void fragment(){
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL; NORMAL = n;
	float ign = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (cloth > 0.5) { // rasgos nas bordas e na ponta
		float e = abs(UV.x - 0.5) * 2.0; e = UV.x > 1.0 ? 0.0 : e;
		float nn = noise(vec3(UV.x * 5.0, UV.y * 9.0, lp.x * 3.0 + lp.z * 2.0)) * 0.6 + noise(lp * 26.0) * 0.4;
		float cut = smoothstep(0.55, 1.0, UV.y) * 0.75 + e * e * 0.22 * UV.y + lace * 0.10 * UV.y;
		if (nn < cut) discard;
		if (lace > 0.5) { vec2 g = fract(UV * vec2(5.0, 22.0)) - 0.5; if (length(g) < 0.20 * step(0.35, UV.y) * step(0.45, noise(lp * 7.0))) discard; }
	}
	float mistf = smoothstep(0.0, fade_h, lp.y + 0.10 * sin(TIME + lp.x * 6.0)); 
	float nf = mix(1.0, smoothstep(0.9, 2.6, length(VERTEX)) * 0.9 + 0.1, near_fade); if (min(alpha * nf, mistf * 1.15) < ign) discard;
	float d = noise(lp * 7.0) * 0.7 + noise(lp * 19.0) * 0.3; if (d < dissolve) discard;
	float fr = pow(1.0 - abs(dot(n, VIEW)), mix(3.0, 4.5, cloth)) * mix(1.0, 0.55, cloth); vec3 rc = mix(rim_col, vec3(1.0, 0.10, 0.07), heat); rc = mix(rc, vec3(0.3, 1.0, 0.5), weak * (0.6 + 0.4 * sin(TIME * 9.0)));
	ALBEDO = COLOR.rgb * gain; ROUGHNESS = mix(rough, 0.9, cloth); SPECULAR = mix(0.4, 0.15, cloth);
	BACKLIGHT = COLOR.rgb * cloth * 0.5;
	vec3 em = rc * fr * rim * (0.55 + 0.45 * noise(lp * 5.0 - vec3(0.0, TIME * 1.4, 0.0))) + rc * rim * 0.5 * (1.0 - mistf) + rc * 0.10 * weak;
	em += rc * 3.0 * smoothstep(dissolve + 0.10, dissolve, d) * step(0.001, dissolve);
	EMISSION = em + vec3(1.0) * flash * 0.55;
}
