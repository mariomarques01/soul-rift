shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Braços da cripta. INSTANCE_CUSTOM: x semente, y dobra do cotovelo, z garra fechada (0..1), w força da luz fria na raiz.
uniform vec3 rim_col : source_color = vec3(0.30, 0.85, 0.75);
uniform float rim = 0.55;
uniform vec3 joints = vec3(0.160, 0.422, 0.536); // cotovelo, punho e nós dos dedos ao longo de +Z
varying vec3 lp; varying float cloth; varying float sd; varying float root;
float h31(vec3 p){ p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y), mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
void hinge(inout vec3 p, inout vec3 n, float z0, float a, float w){ // dobra para a palma (-Y), com a junta arredondada
	float k = smoothstep(z0 - w, z0 + w, p.z) * a; float c = cos(k), s = sin(k); p.z -= z0; p.yz = vec2(c * p.y - s * p.z, s * p.y + c * p.z); n.yz = vec2(c * n.y - s * n.z, s * n.y + c * n.z); p.z += z0; }
void vertex(){
	vec4 cu = INSTANCE_CUSTOM; sd = cu.x; cloth = COLOR.a < 0.25 ? 1.0 : 0.0; lp = VERTEX; root = cu.w * smoothstep(0.16, -0.05, VERTEX.z); vec3 p = VERTEX, n = NORMAL; float t = TIME * (1.6 + 1.3 * sd) + sd * 40.0;
	float tw = step(0.93, fract(sd * 7.0 + TIME * 0.37)) * sin(TIME * 46.0); // espasmo
	float g = clamp(cu.z + 0.22 * sin(t * 1.3) + 0.15 * tw, 0.0, 1.0); float fg = 0.5 + 0.5 * sin(t * 1.9 + lp.x * 55.0); // cada dedo no seu tempo
	hinge(p, n, joints.z + 0.045, g * (0.55 + 0.45 * fg), 0.018); hinge(p, n, joints.z, g * (0.50 + 0.35 * fg) - 0.22 * (1.0 - g), 0.018);
	hinge(p, n, joints.y, -0.35 + 0.35 * sin(t * 0.8 + 1.0) + 0.45 * g + 0.10 * tw, 0.040); hinge(p, n, joints.x, cu.y + 0.16 * sin(t * 0.6) + 0.05 * tw, 0.060);
	p.x += 0.05 * sin(t * 0.7) * smoothstep(0.0, 0.6, lp.z); if (fract(sd * 13.0) > 0.5) { p.x = -p.x; n.x = -n.x; } // esquerdo ou direito
	if (cloth > 0.5) { vec3 dn = normalize((inverse(mat3(MODEL_MATRIX)) * vec3(0.0, -1.0, 0.0))); p += dn * 0.10 * UV.y * UV.y * (0.6 + 0.4 * sin(lp.x * 60.0 + lp.y * 40.0 + t * 0.6)); }
	VERTEX = p; NORMAL = n;
}
void fragment(){
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL); if (fract(sd * 13.0) > 0.5) n = -n; if (cloth > 0.5) { if (dot(n, VIEW) < 0.0) n = -n; float q = noise(vec3(lp.xy * 46.0, lp.z * 16.0 + sd * 9.0)) * 0.6 + noise(lp * 95.0) * 0.4; if (q < smoothstep(0.35, 1.0, UV.y) * 0.72) discard; }
	vec3 c = COLOR.rgb; vec3 sp = lp + sd * 3.0; float n1 = noise(sp * 21.0), n2 = noise(sp * 60.0), n3 = noise(sp * vec3(190.0, 190.0, 70.0)); float skin = 1.0 - cloth; float rg = 0.9;
	if (skin > 0.5) {
		float vein = smoothstep(0.055, 0.0, abs(noise(vec3(sp.xy * 34.0, sp.z * 11.0)) - 0.5)) * smoothstep(0.02, 0.12, lp.z); c = mix(c, c * vec3(0.36, 0.44, 0.58), vein * 0.65);
		c *= 0.62 + 0.55 * n1 + 0.16 * (n3 - 0.5); c = mix(c, c * vec3(0.62, 0.70, 0.52), smoothstep(0.45, 0.75, noise(sp * 9.0)) * 0.7); // livor
		float rot = smoothstep(0.66, 0.74, noise(sp * 13.0 + 5.0) * 0.72 + n2 * 0.28); c = mix(c, vec3(0.085, 0.020, 0.018) * (0.6 + n2), rot); // carne exposta
		c = mix(c, vec3(0.045, 0.036, 0.030), smoothstep(0.50, 0.72, n2 * 0.5 + n1 * 0.3 + 0.35 * smoothstep(0.30, 0.0, lp.z)) * 0.75); rg = mix(0.52, 0.24, rot); // terra
		n = normalize(n + (vec3(noise(sp * 150.0), noise(sp * 150.0 + 7.0), 0.5) - 0.5) * 0.35);
	} else c *= 0.7 + 0.6 * n2;
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.6); NORMAL = n; ALBEDO = c; ROUGHNESS = rg; SPECULAR = 0.45 * skin;
	if (skin > 0.5 && dot(n, VIEW) < -0.2) n = -n; EMISSION = rim_col * (fr * rim * 0.34 * (0.5 + 0.7 * n1) + root * 0.03) + c * 0.10;
}
