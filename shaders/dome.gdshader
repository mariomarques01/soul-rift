shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// Redoma sagrada: borda acesa, malha de luz e runas que sobem.
uniform vec3 color : source_color = vec3(1.0, 0.82, 0.45);
uniform float power = 1.0;
void fragment(){
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.4); vec2 g = vec2(UV.x * 28.0, UV.y * 18.0 - TIME * 0.5);
	vec2 c = abs(fract(g) - 0.5); float l = smoothstep(0.46, 0.5, max(c.x, c.y)); vec2 id = floor(g);
	float k = fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5); float lit = smoothstep(0.80, 1.0, sin(TIME * 2.0 + k * 40.0)) * step(0.55, k);
	float ru = lit * smoothstep(0.10, 0.02, abs(c.x - 0.22 * step(0.2, c.y))) * step(c.y, 0.36);
	ALBEDO = color * (f * 0.85 + l * 0.14 + ru * 0.6) * power; ALPHA = 1.0;
}
