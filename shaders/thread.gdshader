shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Fio de energia: miolo quase branco, halo macio e pulsos que correm até a ponta.
void fragment(){
	float y = UV.y * 2.0 - 1.0, x = UV.x; float pu = 0.55 + 0.45 * sin(x * 3.2 - TIME * 17.0) * sin(x * 1.1 - TIME * 6.0); float bead = pow(max(0.0, sin(x * 2.3 - TIME * 11.0)), 14.0);
	vec3 c = COLOR.rgb; float core = exp(-y * y * (70.0 - 40.0 * bead)), halo = exp(-y * y * 7.0) * smoothstep(1.0, 0.7, abs(y));
	ALBEDO = (mix(c, vec3(1.0), 0.55) * core * (0.9 + 1.3 * bead) + c * halo * (0.28 + 0.30 * pu + 0.5 * bead)) * COLOR.a; ALPHA = 1.0;
}
