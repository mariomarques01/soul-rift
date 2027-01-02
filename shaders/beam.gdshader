shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// Facho do foco cirúrgico: forte perto da lâmpada, some no chão e nas bordas.
uniform vec3 color : source_color = vec3(1.0, 0.93, 0.74);
uniform float power = 1.0;
varying vec3 op;
void vertex(){ op = VERTEX; }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 q = fract(sin(vec4(i.x + i.y * 57.0, i.x + 1.0 + i.y * 57.0, i.x + (i.y + 1.0) * 57.0, i.x + 1.0 + (i.y + 1.0) * 57.0)) * 4375.5); return mix(mix(q.x, q.y, f.x), mix(q.z, q.w, f.x), f.y); }
void fragment(){ float e = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7); float y = clamp(op.y, 0.0, 1.0); float du = 0.7 + 0.6 * n(vec2(atan(op.x, op.z) * 3.0 + TIME * 0.2, op.y * 5.0 + TIME * 0.35)); ALBEDO = color * e * (0.16 + 0.55 * y * y) * du * power; ALPHA = 1.0; }
